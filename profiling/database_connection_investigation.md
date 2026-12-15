# Database Connection Investigation

## 1. Overview

This document investigates Django's database connection lifecycle and evaluates whether database connections are reused across consecutive HTTP requests.

During endpoint profiling, database connection establishment appeared as a recurring performance overhead in several endpoints.

The purpose of this investigation is to understand the current connection behavior, evaluate persistent database connections, and determine whether connection reuse can reduce request processing overhead.

## 2. Investigation Goals

- Understand Django's current database connection management behavior.
- Determine whether database connections are reused across consecutive requests.
- Investigate the impact of `CONN_MAX_AGE` on connection reuse.
- Measure the performance impact of persistent database connections.
- Identify whether connection establishment is a significant optimization target.

## 3. Test Environment

| Component | Configuration |
|---|---|
| Framework | Django |
| Database | PostgreSQL |
| Database Driver | psycopg2 |
| Environment | Local Development |
| Connection Management | Django Database Connections |

## 4. Connection Reuse Test

A temporary diagnostic endpoint was created to inspect the PostgreSQL connection used by each HTTP request.

The endpoint executes:

```sql
SELECT pg_backend_pid();
```

This query returns the process ID of the PostgreSQL backend serving the current database connection.

By sending consecutive requests and comparing the returned backend PIDs, connection reuse can be investigated.

### 4.1. Test Results with Default Configuration

The current database configuration does not explicitly define `CONN_MAX_AGE`.

Therefore, Django uses its default value:

```python
CONN_MAX_AGE = 0
```

Three consecutive GET requests were sent to the diagnostic endpoint.

| Request | PostgreSQL Backend PID | CONN_MAX_AGE |
|---|---:|---:|
| 1 | 14424 | 0 |
| 2 | 3964 | 0 |
| 3 | 8664 | 0 |

### 4.2. Observations

Each request returned a different PostgreSQL backend PID.

This indicates that the requests used different PostgreSQL backend sessions rather than reusing the same database session.

The result is consistent with Django's default connection management behavior when `CONN_MAX_AGE` is set to `0`.

### 4.3. Preliminary Conclusion

The current configuration does not enable persistent database connections.

Since connection establishment appeared as a recurring cost in several endpoint profiling reports, connection reuse is worth investigating further.

However, these results alone do not establish how much persistent connections will improve endpoint response times.

## 5. Next Steps

The next experiment will enable persistent database connections by temporarily setting:

```python
'CONN_MAX_AGE': 60,
```

After restarting the Django server, the same connection reuse test will be repeated.

The investigation will then compare:

- PostgreSQL backend PIDs across consecutive requests.
- Connection establishment behavior.
- Endpoint profiling results before and after enabling persistent connections.

The final decision will be based on measured results rather than connection reuse alone.

**Note:** The diagnostic endpoint is temporary and intended only for development and performance investigation. It should not remain publicly accessible in the application.