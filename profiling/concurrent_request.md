## Django Persistent Database Connections and Concurrency

### 1. Connection per Thread

In our concurrency test, we sent 10 simultaneous requests to Django using a `ThreadPoolExecutor` with `max_workers=10`.

The results showed that:

- Each request was handled by a separate Django request thread.
- Each thread created its own PostgreSQL connection.
- As a result, 10 simultaneous requests created 10 independent database connections.
- After the requests finished, all 10 connections remained open in PostgreSQL with `state = 'idle'`.

This demonstrates that Django database connections are thread-local in this setup. Connections are not automatically shared between different request threads.

### 2. What Does `CONN_MAX_AGE=60` Actually Mean?

Django's `CONN_MAX_AGE` controls the lifetime of persistent database connections.

Setting:

```python
'CONN_MAX_AGE': 60,
```

means that Django can reuse a database connection for subsequent requests handled by the same thread, as long as the connection has not exceeded its configured maximum age.

However, `CONN_MAX_AGE` does not work as a background timer. It does not automatically close a connection exactly 60 seconds after it becomes idle.

Django checks the connection's age during the request lifecycle. Therefore:

- A connection can remain open and idle for longer than 60 seconds if no subsequent request triggers Django's connection lifecycle checks.
- When the same thread handles another request, Django can detect that the connection has expired and close it.
- If the request needs database access, a new connection can then be established.

Our experiment confirmed this behavior: even after waiting longer than 60 seconds without sending new requests, the 10 connections were still visible in PostgreSQL as idle connections.

### 3. Persistent Connections vs. Connection Pooling

An important distinction is that Django's persistent connections are not the same as a database connection pool.

| Feature | Django Persistent Connections | Connection Pool |
|---|---|---|
| Main purpose | Reuse connections across requests | Manage and reuse a limited number of connections |
| Connection ownership | Normally associated with a thread | Managed by the pool |
| Maximum connection limit | Does not define one | Usually configurable |
| Connection lifetime | Controlled by `CONN_MAX_AGE` | Controlled by pool configuration |
| Waiting for an available connection | No pool-level waiting mechanism | Can happen when all pool connections are occupied |

Therefore, setting `CONN_MAX_AGE=60` does not create a pool with 60 seconds of idle connections, nor does it limit the total number of database connections.

Django's persistent connections can reduce the overhead of repeatedly establishing database connections, but they do not control the total number of connections opened by the application.

### 4. What Happens When Concurrent Requests Increase?

Suppose we have 10 request threads and each thread has its own database connection.

If the application receives more concurrent requests, the outcome depends on the web server's concurrency configuration.

Django does not automatically distribute those requests across the existing 10 connections. In a threaded server, additional request threads may establish their own connections when they need database access.

Consequently, increasing the number of concurrent threads can increase the number of PostgreSQL connections.

This is important because PostgreSQL has a configured maximum number of connections:

```sql
SHOW max_connections;
```

If the application opens too many connections, it can eventually reach the database connection limit. At that point, new connection attempts may fail.

### 5. How Can Gunicorn Affect Connection Usage?

Gunicorn's worker configuration determines how many requests can be processed concurrently.

For example:

```bash
gunicorn config.wsgi:application --workers 4 --threads 5
```

With 4 workers and 5 threads per worker, the application can potentially process up to 20 requests concurrently, assuming the selected worker configuration and application behavior allow it.

In a threaded Gunicorn setup, each thread can have its own database connection. Therefore, the application could potentially use approximately:

```text
workers × threads = 4 × 5 = 20 connections
```

This is an estimate of potential application connection usage, not a guaranteed number of permanently open connections.

Actual connection usage depends on whether threads have accessed the database, connection lifecycle, worker behavior, and other application processes.

It is also important to account for other database clients, such as pgAdmin, background workers, and other application instances.

### 6. Is `CONN_MAX_AGE` the Cause of 504 Errors in Spike Tests?

Not necessarily. We cannot conclude that `CONN_MAX_AGE` is the direct cause of the 504 errors.

A 504 Gateway Timeout means that a gateway or proxy did not receive a response from its upstream server within the configured timeout period.

Possible causes include:

- All Gunicorn workers or threads are busy processing requests.
- Incoming requests are waiting for available workers or threads.
- PostgreSQL is approaching its maximum connection limit.
- Database queries are taking too long or waiting for locks.
- CPU or memory resources are exhausted.
- Nginx or another proxy reaches its upstream timeout.

Persistent connections can contribute to high database connection usage, especially when many threads and workers are involved. However, they do not automatically cause requests to wait for 60 seconds.

To identify the actual cause of the 504 errors, we need to monitor Gunicorn, Nginx, and PostgreSQL during the spike test.

### Conclusion

Django's `CONN_MAX_AGE` enables persistent database connections, allowing each thread to reuse its connection across multiple requests. It does not implement connection pooling or impose a maximum number of database connections.

Since connections are normally thread-local, increasing the number of concurrent request threads can increase the number of PostgreSQL connections.

Furthermore, `CONN_MAX_AGE` does not automatically close idle connections after the configured duration. Django checks connection expiration during the request lifecycle.

Therefore, when configuring a production-like environment, we should consider the combined effect of:

- Gunicorn worker count and worker class.
- Number of threads per worker.
- Django's persistent connection settings.
- PostgreSQL's `max_connections`.
- Connections used by other application processes and database clients.

If connection usage becomes difficult to manage, a dedicated connection pooler such as PgBouncer can be considered. Unlike Django's persistent connections, a pooler can manage a limited number of PostgreSQL server connections and allow application clients to share them.

Before changing these settings or introducing a connection pooler, we should measure actual connection usage and investigate the source of the 504 errors.