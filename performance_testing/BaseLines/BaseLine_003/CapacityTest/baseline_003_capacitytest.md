# Capacity Test — Warelio Backend (2 Gunicorn Workers + Persistent Database Connections)

**Baseline:** 003  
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

The previous test (Baseline 002) used two Gunicorn workers with Django's default database connection behavior (`CONN_MAX_AGE=0`).

In this test (Baseline 003), persistent database connections were enabled using `CONN_MAX_AGE=60`. Connection health checks and PostgreSQL connection monitoring were also introduced.

The main purpose is to investigate the impact of the new database connection configuration under load and compare the results with Baseline 002.

The following metrics were evaluated:

- Request throughput (RPS)
- Response-time percentiles (P50, P95, P98, P99, and P99.9)
- Average and maximum response times
- Recorded failures
- Host CPU and RAM utilization
- Docker container CPU and memory utilization
- PostgreSQL connection count and connection states
- Endpoint-level response times

The test increases concurrency progressively rather than introducing a sudden traffic spike.

> **Important:** Reaching 250 Locust virtual users does not, by itself, establish that the application can sustainably serve 250 real users. Sustainable capacity requires predefined latency and error-rate objectives.

## 2. Test Environment

The test used the local development environment and Docker-based deployment.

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

The user count was increased manually through the Locust Web UI. Therefore, this test consisted of seven stages, each lasting approximately 15 minutes.

### 3.2. Database Configuration

The following settings were added to Django's PostgreSQL database configuration:

```python
'CONN_MAX_AGE': 60,
'OPTIONS': {
    'application_name': 'warelio-django',
},
'CONN_HEALTH_CHECKS': True,
```

| Setting | Value | Purpose |
|---|---|---|
| `CONN_MAX_AGE` | `60` | Enables persistent database connections with a maximum age of 60 seconds |
| `application_name` | `warelio-django` | Identifies Django connections in PostgreSQL monitoring |
| `CONN_HEALTH_CHECKS` | `True` | Enables connection health checks when reusing persistent connections |

The previous baseline used `CONN_MAX_AGE=0`, which is Django's default behavior and does not keep database connections persistent across requests.

The current test uses `CONN_MAX_AGE=60` to investigate whether reusing database connections can reduce the overhead of repeatedly establishing and closing database connections.

**Important notes:**

- `CONN_MAX_AGE` controls the maximum lifetime of persistent connections. It is not a connection pool.
- Django manages database connections per thread.
- `CONN_HEALTH_CHECKS=True` checks the health of a persistent connection when it is reused at the beginning of a request. It does not continuously monitor connections or check every SQL query.
- A connection is not necessarily closed exactly 60 seconds after becoming idle. Django checks its age during request lifecycle processing.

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
- P95 remained below one second through 200 users, then reached one second at 225 users.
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
| Median response time (P50) | 340 ms |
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

Baseline 002 was performed on December 8, 2026, using two Gunicorn workers and Django's default database connection behavior (`CONN_MAX_AGE=0`).

Baseline 003 was performed on December 18, 2026, using the same two-worker configuration but with persistent database connections and additional connection health checks.

Both tests used the same gradual concurrency strategy, starting at 100 users and increasing by 25 users every 15 minutes until reaching 250 users.

### 6.1. Configuration Comparison

| Configuration | Baseline 002 | Baseline 003 |
|---|---|---|
| Gunicorn workers | 2 | 2 |
| `CONN_MAX_AGE` | `0` | `60` |
| `CONN_HEALTH_CHECKS` | Default (`False`) | `True` |
| PostgreSQL `application_name` | Not explicitly configured | `warelio-django` |
| PostgreSQL connection monitoring | Not available | Enabled |
| Maximum tested users | 250 | 250 |
| User increment | 25 every 15 min | 25 every 15 min |
| Spawn rate | 1 user/sec | 1 user/sec |

The number of Gunicorn workers did not change between these two tests. The main database configuration change was enabling persistent connections, together with connection health checks and connection identification for monitoring.

### 6.2. Aggregate Performance Comparison

| Metric | Baseline 002 | Baseline 003 | Change |
|---|---:|---:|---:|
| Total requests | 236,101 | 321,369 | **+36.1%** |
| Aggregate RPS | 37.52 | 51.10 | **+36.2%** |
| Average response time | 1,685.82 ms | 419.00 ms | **75.1% lower** |
| Median (P50) | 1,700 ms | 340 ms | **80.0% lower** |
| P95 | 2,900 ms | 1,200 ms | **58.6% lower** |
| P98 | 3,200 ms | 1,500 ms | **53.1% lower** |
| P99 | 3,700 ms | 1,700 ms | **54.1% lower** |
| P99.9 | 4,700 ms | 2,300 ms | **51.1% lower** |
| Maximum response time | 5,759.50 ms | 3,128.85 ms | **45.7% lower** |
| Recorded failures | 0 | 0 | No change |

The results show improvements in both throughput and response-time metrics.

- Approximately 36% more requests were processed.
- Aggregate throughput increased by approximately 36%.
- Average response time decreased by approximately 75%.
- Median response time decreased by 80%.
- P95 and P99 both decreased by more than 50%.
- P99.9 also decreased by approximately 51%.

The improvement is not limited to average response time. The percentiles indicate that slower requests also became substantially faster.

### 6.3. Stage-by-Stage P95 and P99 Comparison

The two tests used the same user-count stages, allowing response-time percentiles to be compared at matching concurrency levels.

All response times below are in milliseconds.

| Users | P95 — Baseline 002 | P95 — Baseline 003 | P95 improvement | P99 — Baseline 002 | P99 — Baseline 003 | P99 improvement |
|---:|---:|---:|---:|---:|---:|---:|
| 100 | 1,600 | 710 | 55.6% | 2,100 | 1,100 | 47.6% |
| 125 | 1,600 | 670 | 58.1% | 2,200 | 990 | 55.0% |
| 150 | 1,900 | 730 | 61.6% | 2,400 | 1,000 | 58.3% |
| 175 | 2,800 | 800 | 71.4% | 3,400 | 1,100 | 67.6% |
| 200 | 2,800 | 940 | 66.4% | 3,500 | 1,300 | 62.9% |
| 225 | 2,800 | 1,000 | 64.3% | 3,600 | 1,400 | 61.1% |
| 250 | 2,900 | 1,200 | 58.6% | 3,700 | 1,700 | 54.1% |

The new configuration produced lower P95 and P99 values at every tested concurrency level.

One particularly interesting difference appears between 150 and 175 users:

- In Baseline 002, P95 increased from 1,900 ms to 2,800 ms.
- In Baseline 003, P95 increased only from 730 ms to 800 ms.

This suggests that the new configuration handled the increase in concurrency more effectively in that range.

At 250 users, P95 was approximately 58.6% lower and P99 approximately 54.1% lower than in Baseline 002.

### 6.4. Stage-by-Stage Request Count Comparison

The following values represent the number of requests completed during each 15-minute stage.

They were calculated by subtracting consecutive cumulative request counts. The first stage uses the initial cumulative count.

| Users | Requests — Baseline 002 | Requests — Baseline 003 | Increase |
|---:|---:|---:|---:|
| 100 | 21,942 | 25,653 | 16.9% |
| 125 | 29,431 | 34,625 | 17.6% |
| 150 | 31,548 | 41,050 | 30.1% |
| 175 | 30,717 | 47,619 | 55.0% |
| 200 | 35,622 | 48,364 | 35.8% |
| 225 | 41,626 | 57,265 | 37.6% |
| 250 | 42,908 | 65,666 | 53.0% |

Baseline 003 processed more requests in every stage.

### 6.5. Stage-by-Stage Current RPS Comparison

The following RPS values are the manually recorded snapshots at the end of each stage.

| Users | RPS — Baseline 002 | RPS — Baseline 003 | Increase |
|---:|---:|---:|---:|
| 100 | 29.4 | 32.3 | 9.9% |
| 125 | 31.1 | 39.0 | 25.4% |
| 150 | 32.4 | 45.3 | 39.8% |
| 175 | 35.7 | 55.5 | 55.5% |
| 200 | 37.1 | 53.3 | 43.7% |
| 225 | 48.1 | 64.1 | 33.3% |
| 250 | 58.5 | 72.8 | 24.4% |

The current RPS was higher in Baseline 003 at every recorded stage.

These values should not be confused with the aggregate RPS values in Section 6.2. Aggregate RPS is calculated over the full recorded run, while the stage values are individual snapshots.

### 6.6. Interpretation

The comparison shows a substantial improvement in the overall results after introducing the new database connection configuration.

The most important observations are:

1. Throughput increased by approximately 36%.
2. Average response time decreased by approximately 75%.
3. P95 and P99 improved at every matching concurrency level.
4. The number of completed requests increased in all seven stages.
5. The final CSV recorded zero failures in both tests.

These results are consistent with the hypothesis that persistent database connections reduced some of the overhead associated with repeatedly establishing database connections.

However, this is not a fully controlled A/B experiment:

- The tests were performed on different dates.
- `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` changed together.
- The tests may have experienced different background machine activity.
- The request mix may not have been identical in every stage.

Therefore, the results demonstrate a strong improvement between the two recorded test runs, but they do not prove that `CONN_MAX_AGE=60` alone caused the entire improvement.

## 7. Host Resource Utilization Comparison

Host CPU and RAM utilization were observed manually through Windows Task Manager.

| Metric | Baseline 002 | Baseline 003 |
|---|---:|---:|
| Maximum observed CPU | Approximately 75% | Approximately 62% |
| Observed RAM range | 45–61% | 50–59% |

### 7.1. Interpretation

- Maximum observed host CPU utilization decreased by approximately 13 percentage points.
- RAM utilization remained in a similar range.
- Baseline 003 processed more requests while showing a lower manually observed maximum host CPU value.

These measurements are approximate snapshots rather than continuously sampled statistics. They cannot establish an exact difference in average host CPU or RAM utilization over the entire test.

## 8. Docker Container Resource Utilization

The resource-monitoring log was sampled during the test periods.

### 8.1. Resource Comparison

| Container | Metric | Baseline 002 | Baseline 003 | Change |
|---|---|---:|---:|---:|
| Django | Average CPU | 166.9% | 156.94% | 6.0% lower |
| Django | Maximum CPU | 193.6% | 196.52% | 1.5% higher |
| Django | Average memory | 152.5 MiB | 198.99 MiB | 30.5% higher |
| Django | Maximum memory | 163.9 MiB | 207.60 MiB | 26.7% higher |
| PubSub | Average CPU | 29.0% | 29.40% | 1.4% higher |
| PubSub | Maximum CPU | 182.4% | 198.62% | 8.9% higher |
| PubSub | Average memory | 124.6 MiB | 156.17 MiB | 25.3% higher |
| PubSub | Maximum memory | 176.5 MiB | 208.20 MiB | 18.0% higher |
| PostgreSQL | Average CPU | 29.4% | 7.23% | 75.4% lower |
| PostgreSQL | Maximum CPU | 76.9% | 53.58% | 30.3% lower |
| PostgreSQL | Average memory | 26.2 MiB | 55.45 MiB | 111.6% higher |
| PostgreSQL | Maximum memory | 31.0 MiB | 60.65 MiB | 95.6% higher |
| Nginx | Average CPU | 2.2% | 2.88% | 30.9% higher |
| Nginx | Maximum CPU | 4.8% | 6.53% | 36.0% higher |
| Nginx | Average memory | 12.2 MiB | 16.54 MiB | 35.6% higher |
| Nginx | Maximum memory | 14.1 MiB | 18.64 MiB | 32.2% higher |
| Locust | Average CPU | 10.4% | 12.28% | 18.1% higher |
| Locust | Maximum CPU | 51.2% | 27.35% | 46.6% lower |
| Locust | Average memory | 87.1 MiB | 100.56 MiB | 15.5% higher |
| Locust | Maximum memory | 101.0 MiB | 120.10 MiB | 18.9% higher |

Docker CPU percentages are reported relative to CPU cores. A value above 100% means the container used more than one CPU core during that sample; it does not mean host CPU utilization exceeded 100%.

### 8.2. Django Backend

The Django container had the highest average CPU utilization in both tests.

- Average CPU decreased from 166.9% to 156.94%.
- Maximum CPU increased slightly from 193.6% to 196.52%.
- Average memory increased from 152.5 MiB to 198.99 MiB.

Despite processing approximately 36% more requests, the backend's average CPU utilization was slightly lower in Baseline 003.

This is an encouraging observation, although the increase in memory usage should also be considered.

The backend remains the highest-priority component to profile because it is the largest average CPU consumer among the monitored containers.

### 8.3. PubSub

Average CPU utilization remained almost unchanged:

- Baseline 002: 29.0%.
- Baseline 003: 29.40%.

Average memory increased from 124.6 MiB to 156.17 MiB.

The maximum CPU sample also increased. PubSub should remain in the monitoring scope, particularly to investigate whether message consumption competes with backend request processing under higher concurrency.

### 8.4. PostgreSQL

PostgreSQL showed the most significant CPU change:

- Average CPU decreased from 29.4% to 7.23%.
- Maximum CPU decreased from 76.9% to 53.58%.
- Average memory increased from 26.2 MiB to 55.45 MiB.

The reduction in database CPU utilization, despite higher request throughput, is an interesting observation.

One possible explanation is that persistent connections reduced the overhead of repeatedly establishing and closing database connections.

The higher memory usage may also be consistent with maintaining open connections for reuse.

However, these observations do not prove that persistent connections caused the changes. Query execution, workload differences, and other environmental factors may also affect database resource utilization.

### 8.5. Nginx

Nginx remained a relatively low-resource consumer in both tests.

Its CPU and memory measurements increased slightly in Baseline 003, but the absolute resource usage remained low.

The collected samples do not suggest that Nginx is the primary resource bottleneck.

### 8.6. Locust

Average Locust CPU increased slightly, while maximum CPU decreased from 51.2% to 27.35%.

Average memory increased from 87.1 MiB to 100.56 MiB.

The sampled values do not show sustained CPU saturation in the Locust container. However, the load generator should still be monitored in future tests to ensure it can generate the intended workload reliably.

### 8.7. Resource Comparison Interpretation

The main observations are:

- Django average CPU decreased slightly despite higher throughput.
- PostgreSQL average CPU decreased substantially.
- PostgreSQL and Django memory utilization increased.
- PubSub average CPU remained almost unchanged.
- Nginx continued to consume relatively few resources.
- Locust's maximum observed CPU utilization decreased.

The PostgreSQL CPU reduction is particularly worth investigating in relation to persistent connection reuse.

These figures are based on periodic monitoring samples and should be treated as observations rather than proof of a direct causal relationship with the database connection configuration.

## 9. PostgreSQL Connection Analysis

A separate monitoring script periodically queried PostgreSQL connection information during Baseline 003.

The `application_name` setting made it possible to distinguish Django connections from the monitoring script's own database connection.

### 9.1. Monitoring Overview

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

### 9.2. Concurrent Django Connections

The number of Django connections observed in each monitoring snapshot was:

| Django connections | Number of snapshots |
|---:|---:|
| 0 | 15 |
| 1 | 240 |
| 2 | 1,104 |

The maximum observed number of simultaneous Django connections was **2**.

Most snapshots contained two Django connections. This is consistent with persistent connection reuse under the current two-worker configuration, although the connection count alone does not prove a strict one-connection-per-worker relationship.

Django connections are managed per thread. Therefore, the number of connections can also depend on the number of threads handling requests.

### 9.3. Connection States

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

### 9.4. Connection Monitoring Interpretation

The monitoring results show that:

- Django connections were visible under the `warelio-django` application name.
- Most snapshots contained two Django connections.
- The maximum observed concurrent Django connection count was two.
- Connections were observed in both `active` and `idle` states.
- The connection count remained low during the tested workload.

This behavior is compatible with persistent connection reuse under the current configuration.

However, periodic monitoring cannot capture every short-lived connection. Connections created and closed between two sampling intervals may not appear in the collected snapshots.

The monitoring results therefore describe the observed connection behavior, not an exact count of every connection opened during the test.

Baseline 002 did not have the same PostgreSQL connection-monitoring data, so a direct numerical comparison of connection counts between the two baselines is not available.

## 10. Endpoint-Level Results

The final Baseline 003 CSV contains 57 endpoint rows, with 321,369 requests and zero recorded failures across those rows.

### 10.1. Endpoints to Watch — Baseline 003

| Endpoint | Requests | Average | P95 | P99 |
|---|---:|---:|---:|---:|
| `POST /auth/jwt/create/` | 8,146 | 961 ms | 1,700 ms | 2,300 ms |
| `POST /auth/jwt/refresh/` | 27,354 | 398 ms | 1,200 ms | 1,700 ms |
| `GET /categoryvs/` | 7,305 | 430 ms | 1,200 ms | 1,700 ms |
| `GET /inventoryvs/warehouse/[id]` | 24,041 | 402 ms | 1,200 ms | 1,600 ms |
| `GET /inventoryvs/[id]` | 12,152 | 406 ms | 1,200 ms | 1,700 ms |

The authentication token creation endpoint is the clearest outlier in average response time.

Its average response time is approximately 961 ms, which is considerably higher than the other listed endpoints.

### 10.2. Shared Endpoint Comparison

The authentication token creation endpoint is available in both baseline reports.

| Metric | Baseline 002 | Baseline 003 | Change |
|---|---:|---:|---:|
| Requests | 11,635 | 8,146 | 30.0% lower |
| Average response time | 2,159 ms | 961 ms | 55.5% lower |
| P95 | 3,400 ms | 1,700 ms | 50.0% lower |
| P99 | 4,400 ms | 2,300 ms | 47.7% lower |

The endpoint's average response time decreased by approximately 55.5%, while P95 and P99 decreased by approximately 50% and 47.7%, respectively.

However, the number of requests to this endpoint decreased by approximately 30%. Its share of total requests also changed from approximately 4.9% to 2.5%.

Therefore, the request mix may not have been identical between the two tests. A controlled endpoint comparison should use the same task weights and request distribution.

### 10.3. Endpoint Interpretation and Follow-up

The first endpoint to investigate is:

1. **`POST /auth/jwt/create/`:** Inspect password hashing/authentication work, database access, and any repeated work performed during token creation. Compare it with token refresh.

Other endpoints can be investigated based on their query count, filtering, serialization, and database access patterns.

These are investigation priorities based on measured response times, not confirmed root causes.

A complete endpoint-by-endpoint comparison requires the raw CSV files from both baselines. The shared authentication endpoint comparison above is based on the available recorded statistics; it should not be generalized to all endpoints.

## 11. Main Findings

1. Baseline 003 used the same two-worker Gunicorn configuration as Baseline 002.
2. The main database connection change was enabling persistent connections through `CONN_MAX_AGE=60`, together with connection health checks.
3. Total recorded requests increased by approximately 36.1%.
4. Aggregate throughput increased by approximately 36.2%.
5. Average response time decreased by approximately 75.1%.
6. Median response time decreased by approximately 80%.
7. P95, P99, and P99.9 decreased by approximately 58.6%, 54.1%, and 51.1%, respectively.
8. P95 and P99 were lower at every matching user-count stage.
9. More requests were completed in every 15-minute stage.
10. Both final Locust CSV files recorded zero failures.
11. Django average CPU utilization decreased slightly despite higher throughput.
12. PostgreSQL average CPU utilization decreased substantially, while its memory usage increased.
13. The maximum observed number of simultaneous Django connections was two.
14. `POST /auth/jwt/create/` remained the clearest endpoint-level latency outlier, although its latency improved considerably.
15. The results are encouraging, but a controlled repeat is needed to confirm that the improvement is reproducible.

## 12. Limitations

- The tests were performed on a local development environment using Windows, WSL2, and Docker, not production infrastructure.
- Host CPU and RAM percentages were manually observed in Windows Task Manager and are approximate.
- Docker resource statistics are periodic samples, not continuous profiling.
- PostgreSQL connection statistics are periodic snapshots; short-lived connections between samples may be missed.
- User levels were changed manually through the Locust Web UI.
- The stage request counts and failure counts are cumulative snapshots.
- Additional requests may have completed while results were downloaded and the environment was being stopped.
- The final CSV aggregate RPS is an average across the recorded run, while manually recorded stage RPS values are current snapshots.
- Although both baselines used two Gunicorn workers, the tests were performed on different dates. Background activity and other environmental differences may affect results.
- `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` were changed together in Baseline 003, so their individual effects cannot be isolated.
- The request distribution may have differed between the two tests.
- The new CSV reports zero Locust failures, but this does not independently prove the absence of functional, data-integrity, or untested errors.
- The number of unique PostgreSQL PIDs observed over the entire test period must not be interpreted as the number of simultaneous connections.
- The test does not establish a definitive sustainable capacity or production user limit.
- Resource utilization differences do not independently establish the cause of the observed performance improvement.

## 13. Test Artifacts

| Artifact | Description |
|---|---|
| Locust CSV export | Endpoint-level and aggregate request statistics |
| Resource monitor log | Periodic WSL and Docker container resource measurements |
| PostgreSQL connections CSV | Periodic PostgreSQL connection snapshots |
| Locust test script | Virtual-user tasks and request behavior |
| Database connection monitor script | Periodic PostgreSQL connection monitoring |
| Manual stage records | User levels, cumulative counters, current RPS, and Task Manager observations |

## 14. Conclusion

Baseline 003 repeated the previous two-worker capacity test with persistent database connections enabled through `CONN_MAX_AGE=60` and connection health checks enabled.

Under the tested workload, the application processed approximately 321,369 requests, with an aggregate throughput of 51.10 RPS, an average response time of 419 ms, P95 of 1.2 seconds, P99 of 1.7 seconds, and zero recorded failures.

Compared with Baseline 002, which used two Gunicorn workers and `CONN_MAX_AGE=0`, the new test showed:

- Approximately 36% higher aggregate throughput.
- Approximately 75% lower average response time.
- Approximately 59% lower P95.
- Approximately 54% lower P99.
- Lower P95 and P99 at every matching concurrency stage.

The PostgreSQL resource measurements also showed a substantial reduction in average CPU utilization, from approximately 29.4% to 7.23%, while average memory usage increased from approximately 26.2 MiB to 55.45 MiB.

PostgreSQL connection monitoring showed a maximum of two simultaneous Django connections during the sampled period. Most snapshots contained two Django connections, which is consistent with connection reuse under the current configuration.

Overall, Baseline 003 shows a substantial improvement in the recorded performance metrics. The results are consistent with the hypothesis that persistent database connections reduced some of the overhead associated with repeatedly establishing database connections.

However, since `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` changed together and the tests were performed at different times, further controlled testing is needed before attributing the entire improvement to persistent connections.

### Next Steps

1. Repeat the Baseline 002 configuration (`CONN_MAX_AGE=0`) under the same workload to check reproducibility.
2. Repeat the current configuration (`CONN_MAX_AGE=60`) under the same conditions.
3. Keep `CONN_HEALTH_CHECKS`, Gunicorn workers, Locust task weights, user levels, and test duration consistent when comparing the two configurations.
4. Consider testing `CONN_MAX_AGE=120` after validating the previous two configurations.
5. If necessary, isolate the effect of `CONN_HEALTH_CHECKS` by changing only that setting in a separate test.
6. Continue monitoring PostgreSQL connections and container resource utilization.
7. Investigate the authentication token creation endpoint as the clearest latency outlier.
8. Compare all endpoint-level metrics using the raw CSV exports from both tests.

The current results are encouraging, but repeated controlled tests are required before making a final decision about database connection management.