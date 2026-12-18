# Capacity Test — Warelio Backend (2 Gunicorn Workers + Persistent Database Connections)

**Test date:** December 18, 2026  
**Test period:** 21:40–23:25  
**Duration:** Approximately 1 hour and 45 minutes  
**Test tool:** Locust  
**Maximum tested concurrency:** 250 virtual users  
**Gunicorn configuration:** 2 workers  
**Database connection configuration:** `CONN_MAX_AGE=60`

---

## 1. Overview

This capacity test repeats the previous two-worker capacity test with additional Django database connection settings.

The previous baseline (Baseline 002) used two Gunicorn workers with Django's default database connection behavior (`CONN_MAX_AGE=0`). In this test (Baseline 003), persistent database connections were enabled using `CONN_MAX_AGE=60`.

The main purpose is to evaluate the behavior of persistent database connections under load and compare the results with the previous baseline.

The following Django database settings were added:

```python
'CONN_MAX_AGE': 60,
'OPTIONS': {
    'application_name': 'warelio-django',
},
'CONN_HEALTH_CHECKS': True,
```

A PostgreSQL connection-monitoring script was also introduced to periodically collect database connection information during the test.

The following metrics were observed:

- Request throughput (RPS)
- Response-time percentiles (P95 and P99)
- Recorded failures
- Host CPU and RAM utilization
- Docker container CPU and memory utilization
- PostgreSQL connection count and connection states
- Endpoint-level response times

The test increases concurrency progressively rather than introducing a sudden traffic spike.

> **Important:** Reaching 250 Locust virtual users does not, by itself, establish that the application can sustainably serve 250 real users. Sustainable capacity requires predefined latency and error-rate objectives.

## 2. Test Environment

The test used the same local development environment and Docker-based deployment as the previous capacity test.

| Component | Configuration |
|---|---|
| Operating System | Windows 10 Enterprise |
| CPU | Intel Core i7-6700HQ @ 2.60 GHz |
| Physical cores / logical processors | 4 / 8 |
| Installed RAM | Approximately 12 GB |
| Runtime environment | WSL2 + Docker |
| Backend server | Gunicorn |
| Gunicorn workers | **2** |
| Application | Django / Warelio |
| Database | PostgreSQL |
| Reverse proxy | Nginx |
| Load generator | Locust |

The request path was:

```text
Locust
  |
  v
Nginx
  |
  v
Gunicorn (2 workers)
  |
  v
Django
  |
  +------ PostgreSQL
  |
  +------ RabbitMQ / PubSub
```

The backend, database, and load generator ran inside WSL2 using Docker.

## 3. Test Configuration

### 3.1. Capacity Test Strategy

The test began at 100 concurrent users. Another 25 users were added manually every 15 minutes until the test reached 250 users.

The spawn rate remained **1 user/second** throughout the test.

| Stage | Time | Target users | Spawn rate | Duration |
|---|---|---:|---:|---:|
| Level 1 | 21:40–21:55 | 100 | 1 user/sec | 15 min |
| Level 2 | 21:55–22:10 | 125 | 1 user/sec | 15 min |
| Level 3 | 22:10–22:25 | 150 | 1 user/sec | 15 min |
| Level 4 | 22:25–22:40 | 175 | 1 user/sec | 15 min |
| Level 5 | 22:40–22:55 | 200 | 1 user/sec | 15 min |
| Level 6 | 22:55–23:10 | 225 | 1 user/sec | 15 min |
| Level 7 | 23:10–23:25 | 250 | 1 user/sec | 15 min |

The user count was increased manually through the Locust Web UI. Therefore, this test consisted of **seven stages**, each lasting approximately 15 minutes.

### 3.2. Database Configuration

The following settings were added to Django's PostgreSQL database configuration:

| Setting | Value | Purpose |
|---|---|---|
| `CONN_MAX_AGE` | `60` | Enables persistent database connections with a maximum age of 60 seconds |
| `application_name` | `warelio-django` | Identifies Django connections in PostgreSQL monitoring |
| `CONN_HEALTH_CHECKS` | `True` | Enables connection health checks when reusing persistent connections |

The previous baseline used `CONN_MAX_AGE=0`, which is Django's default behavior and does not keep database connections persistent across requests.

The current test uses `CONN_MAX_AGE=60` to investigate whether reusing database connections can improve performance by reducing repeated connection establishment.

**Note:** `CONN_MAX_AGE` is not a connection pool. It controls the maximum lifetime of persistent connections managed by Django. It does not create a shared pool with a fixed number of connections.

### 3.3. Monitoring

Three sources were used to collect test information:

1. **Locust:** Request count, failures, RPS, response times, and endpoint-level statistics.
2. **Docker resource monitor:** Periodic CPU and memory measurements for the containers.
3. **PostgreSQL connection monitor:** Periodic snapshots of PostgreSQL connections, including PID, application name, connection state, and other connection attributes.

Host CPU and RAM utilization were also observed manually through Windows Task Manager. These figures are approximate observations, not continuously sampled measurements.

## 4. Manually Recorded Stage Results

The following values are snapshots recorded at the end of each stage.

**Request Count and Failure Count are cumulative Locust counters.** They are not per-stage request totals and must not be added together.

| Users | Time | Cumulative requests | Failures | P95 | P99 | Current RPS | Host CPU | Host RAM |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 100 | 21:40–21:55 | 25,653 | 0 | 710 ms | 1,100 ms | 32.3 | 23–52% | 56–58% |
| 125 | 21:55–22:10 | 60,278 | 0 | 670 ms | 990 ms | 39.0 | 28–42% | 50–56% |
| 150 | 22:10–22:25 | 101,328 | 0 | 730 ms | 1,000 ms | 45.3 | 26–48% | 51–59% |
| 175 | 22:25–22:40 | 148,947 | 0 | 800 ms | 1,100 ms | 55.5 | 27–62% | 57% |
| 200 | 22:40–22:55 | 197,311 | 0 | 940 ms | 1,300 ms | 53.3 | 41–61% | 55–58% |
| 225 | 22:55–23:10 | 254,576 | 0 | 1,000 ms | 1,400 ms | 64.1 | 38–51% | 52–55% |
| 250 | 23:10–23:25 | 320,242 | 0 | 1,200 ms | 1,700 ms | 72.8 | 35–52% | 52–55% |

### 4.1. Stage Observations

- No failures were shown in the manually recorded snapshots.
- P95 remained below one second through 200 users, then increased to 1 second at 225 users.
- P99 increased gradually as concurrency increased, reaching 1.7 seconds at 250 users.
- The current RPS generally increased throughout the test and reached 72.8 at the final snapshot.
- Host CPU utilization fluctuated, reaching a manually observed maximum of approximately 62%.
- Host RAM utilization remained approximately between 50% and 59%.

The RPS in this table is the **current value shown at each snapshot**, not the average RPS for the entire test.

## 5. Final Locust CSV Results

The final CSV contains the aggregated statistics for all recorded requests.

| Metric | Final result |
|---|---:|
| Total requests | 321,369 |
| Recorded failures | 0 |
| Recorded failure rate | 0% |
| Average RPS over the recorded run | 51.10 |
| Median response time | 340 ms |
| Average response time | 419.00 ms |
| P95 | 1,200 ms |
| P98 | 1,500 ms |
| P99 | 1,700 ms |
| P99.9 | 2,300 ms |
| Maximum response time | 3,128.85 ms |

### 5.1. Final CSV Versus Last Manual Snapshot

The last manual snapshot showed 320,242 requests and 0 failures. The final CSV contains 321,369 requests and 0 failures.

That is **1,127 additional requests** after the last manual snapshot.

This is expected because requests could continue to complete while the results were being downloaded and the test environment was being stopped.

For whole-test aggregate metrics, use the final CSV. Use the manual snapshots to understand how the test evolved from one concurrency level to another.

### 5.2. Current RPS Versus Aggregate RPS

The final manual snapshot showed 72.8 current RPS at 250 users, while the final CSV reports 51.10 RPS.

These values describe different things:

- **72.8 current RPS:** The value visible at the final manual snapshot.
- **51.10 aggregate RPS:** The average throughput over the full recorded test period.

They are not contradictory and should not be compared as if they were the same measurement.

## 6. Comparison With Baseline 002

Baseline 002 used the same two-worker Gunicorn configuration but relied on Django's default database connection behavior (`CONN_MAX_AGE=0`).

Baseline 003 introduced persistent database connections using `CONN_MAX_AGE=60`, along with connection health checks and PostgreSQL connection monitoring.

### 6.1. Aggregate Comparison

| Metric | Baseline 002 (`CONN_MAX_AGE=0`) | Baseline 003 (`CONN_MAX_AGE=60`) | Change |
|---|---:|---:|---:|
| Gunicorn workers | 2 | 2 | No change |
| Total requests | 236,101 | 321,369 | **+36.1%** |
| Aggregate RPS | 37.52 | 51.10 | **+36.2%** |
| Average response time | 1,685.82 ms | 419.00 ms | **~75.1% lower** |
| P95 | 2,900 ms | 1,200 ms | **~58.6% lower** |
| P99 | 3,700 ms | 1,700 ms | **~54.1% lower** |
| Recorded failures | 0 | 0 | No change |

### 6.2. Interpretation

Both tests used the same Gunicorn configuration with two workers. The main database configuration change in Baseline 003 was enabling persistent connections through `CONN_MAX_AGE=60`, together with `CONN_HEALTH_CHECKS=True`.

The current test shows a substantial improvement in the aggregate results:

- Approximately 36% more requests were recorded.
- Aggregate throughput increased by approximately 36%.
- Average response time decreased by approximately 75%.
- P95 decreased from 2.9 seconds to 1.2 seconds.
- P99 decreased from 3.7 seconds to 1.7 seconds.
- Both tests recorded zero failures.

These results indicate a strong performance improvement after introducing the new database connection settings.

However, the comparison is not a fully controlled A/B experiment. `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` changed together, and the tests were performed at different times. Therefore, the improvement cannot be attributed exclusively to `CONN_MAX_AGE=60`.

A repeated test with the same configuration and workload would help establish how reproducible these results are.

## 7. Docker Container Resource Utilization

The resource-monitoring log was sampled during the test period. The following summary uses samples from approximately 21:40 to 23:25.

| Container | Average CPU | Maximum CPU | Average memory | Maximum memory |
|---|---:|---:|---:|---:|
| `dj-warelio` | 156.94% | 196.52% | 198.99 MiB | 207.60 MiB |
| `warelio-pubsub` | 29.40% | 198.62% | 156.17 MiB | 208.20 MiB |
| `warelio-db` | 7.23% | 53.58% | 55.45 MiB | 60.65 MiB |
| `nginx-dj-warelio` | 2.88% | 6.53% | 16.54 MiB | 18.64 MiB |
| `warelio-locust` | 12.28% | 27.35% | 100.56 MiB | 120.10 MiB |

Docker CPU percentages are reported relative to CPU cores. A value above 100% means the container used more than one CPU core during that sample; it does not mean host CPU utilization exceeded 100%.

### 7.1. Django Backend

The `dj-warelio` container had the highest average CPU utilization:

- Average CPU: approximately 156.94%.
- Maximum CPU: approximately 196.52%.
- Average memory: approximately 198.99 MiB.
- Maximum memory: approximately 207.60 MiB.

The backend used roughly 1.57 CPU cores on average across the monitored samples, with peaks close to two cores.

The backend remains the highest-priority component to profile because it has the highest average CPU utilization among the monitored containers.

### 7.2. PubSub

The PubSub container averaged approximately 29.40% CPU and reached occasional peaks close to 200%.

Its average memory usage was approximately 156.17 MiB.

The occasional CPU peaks make PubSub worth monitoring in future tests, especially to understand whether message consumption competes with backend request processing under high load.

### 7.3. PostgreSQL

The database container averaged approximately 7.23% CPU and reached a maximum observed sample of approximately 53.58%.

Its average memory usage was approximately 55.45 MiB.

Compared with Baseline 002, PostgreSQL's average CPU utilization was lower, while its average memory usage was higher.

These observations alone do not establish that persistent connections caused the changes. Database workload, query execution, and other environmental differences can also affect resource utilization.

### 7.4. Nginx

Nginx remained a low-resource consumer, with average CPU around 2.88% and average memory around 16.54 MiB.

The collected samples do not suggest that Nginx is the primary resource bottleneck.

### 7.5. Locust

The Locust container averaged approximately 12.28% CPU and reached a maximum sample of approximately 27.35%.

Its average memory usage was approximately 100.56 MiB.

The sampled values do not show sustained CPU saturation in the Locust container. However, the load generator should still be monitored in future tests to ensure it can generate the intended workload reliably.

### 7.6. Resource Comparison With Baseline 002

| Container | Metric | Baseline 002 | Baseline 003 |
|---|---|---:|---:|
| Django | Average CPU | 166.9% | 156.94% |
| Django | Average memory | 152.5 MiB | 198.99 MiB |
| PubSub | Average CPU | 29.0% | 29.40% |
| PubSub | Average memory | 124.6 MiB | 156.17 MiB |
| PostgreSQL | Average CPU | 29.4% | 7.23% |
| PostgreSQL | Average memory | 26.2 MiB | 55.45 MiB |
| Nginx | Average CPU | 2.2% | 2.88% |
| Nginx | Average memory | 12.2 MiB | 16.54 MiB |
| Locust | Average CPU | 10.4% | 12.28% |
| Locust | Average memory | 87.1 MiB | 100.56 MiB |

These figures are approximate and come from periodic monitoring samples. Differences should be treated as observations rather than proof of a direct causal relationship with the database connection configuration.

## 8. PostgreSQL Connection Analysis

A separate monitoring script periodically queried PostgreSQL connection information during the capacity test.

The `application_name` setting made it possible to distinguish Django connections from the monitoring script's own database connection.

### 8.1. Monitoring Overview

| Metric | Result |
|---|---:|
| Total monitoring records | 3,677 |
| Django connection records | 2,448 |
| Monitoring script connection records | 1,229 |
| Unique sampling timestamps | 1,359 |
| Unique Django backend PIDs observed | 212 |
| Maximum simultaneous Django connections observed | **2** |

The 212 unique Django PIDs represent distinct backend processes observed throughout the monitoring period. They do **not** represent 212 simultaneous connections.

A PostgreSQL PID identifies a server-side backend process. Connections may be created and closed over the course of the test, so the number of unique PIDs over time is different from the number of concurrent connections at a given moment.

### 8.2. Concurrent Django Connections

The number of Django connections observed in each monitoring snapshot was:

| Django connections | Number of snapshots |
|---:|---:|
| 0 | 15 |
| 1 | 240 |
| 2 | 1,104 |

The maximum observed number of simultaneous Django connections was **2**.

Most snapshots contained two Django connections. This is consistent with persistent connection reuse under the current two-worker configuration, although the connection count alone does not prove a strict one-connection-per-worker relationship.

Django connections are managed per thread. Therefore, the number of connections can also depend on the number of threads handling requests.

### 8.3. Connection States

The recorded Django connection states were:

| State | Recorded observations |
|---|---:|
| `idle` | 2,405 |
| `active` | 1,270 |
| `idle in transaction` | 2 |

These values represent connection-state observations across the monitoring samples, not the number of unique connections.

- **`active`:** PostgreSQL was executing a query for that connection at the time of the snapshot.
- **`idle`:** The connection was open but was not currently executing a query.
- **`idle in transaction`:** The connection was inside a transaction but was not currently executing a query.

Only two `idle in transaction` observations were recorded. This is not sufficient evidence to conclude that a persistent transaction leak exists.

### 8.4. Connection Monitoring Interpretation

The monitoring results show that:

- Django connections were visible under the `warelio-django` application name.
- Most snapshots contained two Django connections.
- The maximum observed concurrent Django connection count was two.
- Connections were observed in both `active` and `idle` states.
- The connection count remained low during the tested workload.

This behavior is compatible with persistent connection reuse under the current configuration.

However, periodic monitoring cannot capture every short-lived connection. Connections created and closed between two sampling intervals may not appear in the collected snapshots.

The monitoring results therefore describe the observed connection behavior, not an exact count of every connection opened during the test.

## 9. Endpoint-Level Results

The final CSV contains 57 endpoint rows, with 321,369 requests and zero recorded failures across those rows.

### 9.1. Endpoints to Watch

The following endpoints are worth investigating based on their response times.

| Endpoint | Requests | Average | P95 | P99 |
|---|---:|---:|---:|---:|
| `POST /auth/jwt/create/` | 8,146 | 961 ms | 1,700 ms | 2,300 ms |
| `POST /auth/jwt/refresh/` | 27,354 | 398 ms | 1,200 ms | 1,700 ms |
| `GET /categoryvs/` | 7,305 | 430 ms | 1,200 ms | 1,700 ms |
| `GET /inventoryvs/warehouse/[id]` | 24,041 | 402 ms | 1,200 ms | 1,600 ms |
| `GET /inventoryvs/[id]` | 12,152 | 406 ms | 1,200 ms | 1,700 ms |

The authentication token creation endpoint is the clearest outlier in average response time.

Its average response time is approximately 961 ms, which is considerably higher than the other listed endpoints.

### 9.2. Endpoint Interpretation and Follow-up

The first endpoint to investigate is:

1. **`POST /auth/jwt/create/`:** Inspect password hashing/authentication work, database access, and any repeated work performed during token creation. Compare it with token refresh.

Other endpoints can be investigated based on their query count, filtering, serialization, and database access patterns.

These are investigation priorities based on measured response times, not confirmed root causes.

The current endpoint statistics should not be interpreted as proof that persistent connections improved every individual endpoint. A previous endpoint-level CSV is needed for a direct endpoint-by-endpoint comparison.

## 10. Main Findings

1. Baseline 003 used the same two-worker Gunicorn configuration as Baseline 002.
2. The main database connection change was enabling persistent connections through `CONN_MAX_AGE=60`.
3. Aggregate throughput increased from 37.52 RPS to approximately 51.10 RPS.
4. Average response time decreased from approximately 1,686 ms to 419 ms.
5. P95 improved from 2.9 seconds to 1.2 seconds, and P99 improved from 3.7 seconds to 1.7 seconds.
6. The final Locust CSV recorded zero failures.
7. The maximum observed number of simultaneous Django connections was two.
8. Most PostgreSQL monitoring snapshots contained two Django connections.
9. The backend container remained the highest average CPU consumer among the monitored containers.
10. `POST /auth/jwt/create/` was the clearest endpoint-level latency outlier.
11. The results are encouraging, but a repeated controlled test is needed to confirm that the performance improvement is reproducible.

## 11. Limitations

- The test was performed on a local development environment using Windows, WSL2, and Docker, not production infrastructure.
- Host CPU and RAM percentages were manually observed in Windows Task Manager and are approximate.
- Docker resource statistics are periodic samples, not continuous profiling.
- PostgreSQL connection statistics are periodic snapshots; short-lived connections between samples may be missed.
- User levels were changed manually through the Locust Web UI.
- The stage request counts and failure counts are cumulative snapshots.
- Additional requests may have completed while results were downloaded and the environment was being stopped.
- The final CSV aggregate RPS is an average across the recorded run, while the manually recorded stage RPS values are current snapshots.
- Although both baselines used two Gunicorn workers, the tests were performed at different times. Background activity and other environmental differences may affect results.
- `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` were changed together in Baseline 003, so their individual effects cannot be isolated.
- The number of unique PostgreSQL PIDs observed over the entire test period must not be interpreted as the number of simultaneous connections.
- The new CSV reports zero Locust failures, but this does not independently prove the absence of functional, data-integrity, or untested errors.
- The test does not establish a definitive sustainable capacity or production user limit.

## 12. Test Artifacts

| Artifact | Description |
|---|---|
| Locust CSV export | Endpoint-level and aggregate request statistics |
| Resource monitor log | Periodic WSL and Docker container resource measurements |
| PostgreSQL connections CSV | Periodic PostgreSQL connection snapshots |
| Locust test script | Virtual-user tasks and request behavior |
| Database connection monitor script | Periodic PostgreSQL connection monitoring |
| Manual stage records | User levels, cumulative counters, current RPS, and Task Manager observations |

## 13. Conclusion

Baseline 003 repeated the previous two-worker capacity test with persistent database connections enabled through `CONN_MAX_AGE=60` and connection health checks enabled.

Under the tested workload, the application processed approximately 321,369 requests, with an aggregate throughput of 51.10 RPS, an average response time of 419 ms, P95 of 1.2 seconds, P99 of 1.7 seconds, and zero recorded failures.

Compared with Baseline 002, which used two Gunicorn workers and `CONN_MAX_AGE=0`, aggregate throughput increased by approximately 36%, while average response time decreased by approximately 75%.

PostgreSQL monitoring showed a maximum of two simultaneous Django connections during the sampled period. Most snapshots contained two Django connections, which is consistent with connection reuse under the current configuration.

Based on the observed connection count and the current workload, there is no immediate evidence that introducing a separate database connection pool is necessary.

The results suggest that the new database connection configuration is promising. However, since `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` were changed together, and the tests were performed at different times, further controlled testing is needed before attributing the entire improvement to persistent connections.

The next steps are:

1. Repeat the Baseline 002 configuration (`CONN_MAX_AGE=0`) under the same workload to check reproducibility.
2. Repeat the current configuration (`CONN_MAX_AGE=60`) under the same conditions.
3. Consider testing `CONN_MAX_AGE=120` if the results justify it.
4. If necessary, isolate the effect of `CONN_HEALTH_CHECKS` by changing only that setting in a separate test.
5. Continue monitoring PostgreSQL connections and container resource utilization.
6. Investigate the authentication token creation endpoint as the clearest latency outlier.

The current results are encouraging, but repeated controlled tests are required before making a final decision about database connection management.