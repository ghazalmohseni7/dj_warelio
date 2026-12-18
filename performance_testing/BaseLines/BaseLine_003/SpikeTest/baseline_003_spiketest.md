# Spike Test — Warelio Backend (BL003: Persistent Database Connections)

**Test Date:** December 18, 2026  
**Test Period:** Approximately 19:10 – 19:22  
**Test Duration:** Approximately 12 minutes  
**Maximum Concurrent Users:** 300  
**Test Tool:** Locust 2.47.0  
**Backend Configuration:** Gunicorn with 2 workers  
**Database Connection Configuration:** `CONN_MAX_AGE=60`

---

## 1. Overview

This document describes the third spike test performed against the Warelio backend.

The test used the same two-worker Gunicorn configuration as BL002, with additional Django database connection settings:

- Persistent database connections using `CONN_MAX_AGE=60`.
- Database connection health checks using `CONN_HEALTH_CHECKS=True`.
- A custom PostgreSQL `application_name` to identify Django connections during database monitoring.

A separate monitoring script periodically queried PostgreSQL to observe the number and state of database connections.

The purpose of this test was to evaluate the effect of persistent database connections on application performance and database connection behavior.

The test focused on:

- Response-time changes during sudden increases in concurrency.
- Request throughput (Requests Per Second).
- Failure behavior under high concurrency.
- Application behavior after the load was reduced.
- Host and Docker container resource utilization.
- PostgreSQL connection count and connection states.
- Whether the observed connection behavior indicates a need for a separate connection pool.
- Performance comparison with BL002.

## 2. Test Environment

The same local development environment and Docker-based deployment used for the previous performance tests were used.

### 2.1. Host Machine

| Component | Specification |
|---|---|
| Operating System | Windows 10 Enterprise |
| CPU | Intel Core i7-6700HQ @ 2.60GHz |
| Physical Cores | 4 |
| Logical Processors | 8 |
| Installed RAM | Approximately 12 GB |

### 2.2. Development and Runtime Environment

The environment was based on the configuration documented in BL002.

| Component | Version / Configuration |
|---|---|
| WSL | WSL2 |
| Linux Distribution | Ubuntu 24.04.3 |
| Python (Backend) | 3.10.22 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
| Gunicorn Workers | 2 |
| PostgreSQL | 14.25 |
| RabbitMQ | 3.12.14 |
| Nginx | 1.31.10 |
| Locust | 2.47.0 |
| Python (Locust) | 3.11.18 |

### 2.3. Application Architecture

The application was deployed using Docker containers with the following request flow:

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
Django Application
  |
  +------ PostgreSQL
  |
  +------ RabbitMQ / PubSub
```

The backend application, PostgreSQL, and Locust were running inside the Docker-based WSL2 environment and connected through the Docker network.

### 2.4. Gunicorn Configuration

The backend was run with two Gunicorn workers:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

## 3. Database Connection Configuration

### 3.1. Django Database Settings

The following settings were added or changed for this test:

```python
'CONN_MAX_AGE': 60,

'OPTIONS': {
    'application_name': 'warelio-django',
},

'CONN_HEALTH_CHECKS': True,
```

The previous configuration used:

```python
'CONN_MAX_AGE': 0
```

The purpose of the new configuration was to reuse database connections instead of closing and reopening them after every request.

### 3.2. Purpose of Each Setting

| Setting | Value | Purpose |
|---|---|---|
| `CONN_MAX_AGE` | `60` | Keeps database connections persistent for up to 60 seconds. |
| `CONN_HEALTH_CHECKS` | `True` | Checks a persistent connection before reusing it when appropriate. |
| `application_name` | `warelio-django` | Identifies Django connections in PostgreSQL monitoring tools. |

**Important:** `CONN_MAX_AGE` does not configure a connection pool. It controls the lifetime of persistent database connections managed by Django.

### 3.3. PostgreSQL Connection Monitoring

A separate monitoring script periodically queried PostgreSQL connection information.

The monitoring query collected:

- `pid`
- `application_name`
- `state`
- `wait_event_type`
- `wait_event`
- `backend_start`
- `state_change`
- `query_start`
- `query`

The monitoring script itself connected to PostgreSQL using the application name:

```text
pg_connection_monitor
```

This made it possible to distinguish monitoring connections from Django application connections.

## 4. Test Configuration

### 4.1. Spike Test Strategy

The test consisted of five consecutive stages. The target user count was increased from 30 to 300, maintained at a high level, and then reduced to 30.

| Stage | Description | Target Users | Spawn Rate (users/sec) |
|---|---|---:|---:|
| 1 | Baseline | 30 | 5 |
| 2 | Initial Spike | 300 | 30 |
| 3 | Sustained Spike | 300 | 30 |
| 4 | Load Reduction | 30 | 50 |
| 5 | Recovery Observation | 30 | 5 |

The test was controlled manually through the Locust Web UI.

### 4.2. Monitoring

The following monitoring sources were used:

- Locust request statistics exported to CSV.
- PostgreSQL connection monitoring exported to CSV.
- A resource-monitoring log containing WSL system memory, CPU load, VM statistics, and Docker container CPU and memory usage.
- Manual observations of CPU and RAM utilization during the test.

The resource-monitoring log started before the test and continued until approximately 19:21:39. Therefore, its statistics include samples from the test stages but do not cover the entire monitoring period equally.

## 5. Stage Results

The following values are the manually recorded Locust snapshots.

**Important:** Request Count and Failure Count are cumulative snapshots, not independent per-stage counts. They must not be added together or interpreted as the number of requests generated only in that stage.

| Stage | Time | Users | Requests (Cumulative) | Failures (Cumulative) | P95 | P99 | Current RPS | Current Failure Rate |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 1 | 19:10–19:12 | 30 | 1,078 | 0 | 2,900 ms | 5,500 ms | Not recorded | 0% |
| 2 | 19:12–19:13 | 300 | 1,995 | 0 | 7,100 ms | 8,100 ms | 14 | 0% |
| 3 | 19:13–19:19:16* | 300 | 10,679 | 0 | 7,700 ms | 45,000 ms | 57.9 | 0% |
| 4 | 19:16–19:17 | 30 | 12,213 | 0 | 6,700 ms | 45,000 ms | 5.7 | 0% |
| 5 | 19:17–19:22 | 30 | 14,804 | 0 | 5,500 ms | 43,000 ms | 10 | 0% |

*The manually recorded time range for Stage 3 overlaps with Stage 4. The exact stage boundary should be verified if more precise stage-level analysis is required. The recorded values are retained as observed rather than corrected by assumption.*

### 5.1. Stage Observations

**Stage 1 — Baseline**

At 30 concurrent users, no failures were recorded. P95 was 2.9 seconds and P99 was 5.5 seconds.

**Stage 2 — Initial Spike**

The target concurrency was increased to 300 users. P95 increased to 7.1 seconds and P99 to 8.1 seconds. No failures were recorded.

**Stage 3 — Sustained Spike**

The application remained at 300 target users. The cumulative request count reached 10,679, with no recorded failures.

P95 was 7.7 seconds, while P99 increased to 45 seconds. This indicates that although the majority of requests completed within a considerably shorter time, a small portion experienced much longer delays.

**Stage 4 — Load Reduction**

The target user count was reduced to 30. The cumulative request count reached 12,213. No failures were recorded.

P95 decreased to 6.7 seconds, while P99 remained at 45 seconds.

**Stage 5 — Recovery Observation**

The application remained at 30 target users. The cumulative request count reached 14,804.

P95 improved to 5.5 seconds, and P99 decreased slightly to 43 seconds. No failures were recorded.

These are cumulative Locust snapshots. They provide an indication of how the overall response-time distribution changed during the test, but they do not represent isolated response-time distributions for each stage.

### 5.2. Manual CPU and RAM Observations

The following values were manually recorded during the stages:

| Stage | Users | CPU | RAM |
|---|---:|---:|---:|
| 1 | 30 | 18–49% | 60% |
| 2 | 300 | 52–66% | 60–61% |
| 3 | 300 | 48–61% | 61% |
| 4 | 30 | 19–61% | 60–61% |
| 5 | 30 | 18–37% | 62–63% |

These are approximate manual observations and should not be confused with the individual Docker container statistics in Section 9.

## 6. Final Locust Results

The final Locust CSV export is used as the authoritative source for the overall request statistics.

The export was collected while the test environment was being stopped. The final CSV totals are therefore slightly higher than the last manually recorded snapshot.

### 6.1. Aggregated Statistics

| Metric | Final Result |
|---|---:|
| Total Requests | 14,953 |
| Total Failures | 0 |
| Failure Rate | 0% |
| Requests Per Second | 20.12 |
| Failures Per Second | 0 |
| Median Response Time | 2,300 ms |
| Average Response Time | 2,839.93 ms |
| Minimum Response Time | 3.27 ms |
| Maximum Response Time | 49,454.09 ms |
| P95 | 5,400 ms |
| P98 | 26,000 ms |
| P99 | 43,000 ms |
| P99.9 | 49,000 ms |

### 6.2. Response-Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 2,300 ms |
| P66 | 2,600 ms |
| P75 | 2,800 ms |
| P80 | 2,900 ms |
| P90 | 3,400 ms |
| P95 | 5,400 ms |
| P98 | 26,000 ms |
| P99 | 43,000 ms |
| P99.9 | 49,000 ms |

The median response time was 2.3 seconds, while the average was approximately 2.84 seconds.

The difference between P95 and P99 is significant. Although 95% of requests completed within 5.4 seconds, the slowest 1% reached approximately 43 seconds.

This indicates that the application handled most requests considerably faster than in BL002, but long-tail latency still exists.

### 6.3. Snapshot and CSV Difference

| Metric | Last Manual Snapshot (Stage 5) | Final CSV | Difference |
|---|---:|---:|---:|
| Requests | 14,804 | 14,953 | +149 |
| Failures | 0 | 0 | 0 |

The difference is expected. Additional requests were processed between recording the final manual snapshot, exporting the CSV, and stopping the containers.

The final CSV is used for overall statistics. The manually recorded values remain useful for understanding how the test evolved across stages.

## 7. Endpoint-Level Performance and Profiling Priorities

The endpoint statistics below come from the final Locust request CSV.

All 57 endpoint rows reported zero failures.

### 7.1. Endpoints with the Highest Request Counts

| Endpoint | Requests | Average Response Time | P95 | P99 |
|---|---:|---:|---:|---:|
| `GET /inventoryvs/warehouse/[id]` | 1,185 | 2,285 ms | 3,700 ms | 26,000 ms |
| `POST /auth/jwt/refresh/` | 1,000 | 2,612 ms | 4,300 ms | 42,000 ms |
| `POST /auth/jwt/create/` | 980 | 6,758 ms | 37,000 ms | 47,000 ms |
| `GET /inventoryvs/[id]` | 590 | 2,692 ms | 4,000 ms | 45,000 ms |
| `GET /stockentryvs/[id]` | 487 | 2,610 ms | 3,900 ms | 43,000 ms |
| `GET /stockentryvs/` | 424 | 2,457 ms | 4,200 ms | 30,000 ms |
| `POST /stockentryvs/create/invalid` | 352 | 3,088 ms | 4,400 ms | 47,000 ms |

### 7.2. Endpoints with the Worst Latency

| Endpoint | Requests | Average | P95 | P99 |
|---|---:|---:|---:|---:|
| `POST /auth/jwt/create/` | 980 | 6,758 ms | 37,000 ms | 47,000 ms |
| `POST /stock_requstvs_item/create/invalid` | 65 | 4,793 ms | 43,000 ms | 45,000 ms |
| `GET /stock_requstvs_item/[id]` | 97 | 3,376 ms | 12,000 ms | 43,000 ms |
| `DELETE /productvs/delete` | 103 | 3,355 ms | 7,500 ms | 47,000 ms |
| `POST /warehouevs/create/invalid` | 200 | 3,212 ms | 6,400 ms | 48,000 ms |
| `PATCH /projectvs/update` | 214 | 3,178 ms | 5,700 ms | 47,000 ms |
| `DELETE /suppliervs/delete` | 97 | 3,141 ms | 7,300 ms | 43,000 ms |

Some endpoints have relatively low request counts. Their percentile values should therefore be interpreted carefully.

### 7.3. Recommended Profiling Order

Based on request volume, average response time, and tail latency, the following endpoints deserve further investigation:

1. **`POST /auth/jwt/create/`** — 980 requests, average response time of approximately 6.76 seconds, P95 of 37 seconds, and P99 of 47 seconds. Authentication and password verification should be investigated first.

2. **`GET /inventoryvs/warehouse/[id]`** — The endpoint has the highest request count (1,185). Its average response time is relatively low, but its P99 reaches 26 seconds. Inspect query count, joins, serialization, and related-object loading.

3. **`GET /inventoryvs/[id]` and stock-entry endpoints** — These endpoints have significant request counts and high tail latency. Inspect SQL queries and serializer behavior.

4. **`POST /stock_requstvs_item/create/invalid`** — Its P95 reaches 43 seconds, but the request count is only 65. Investigate validation and database work, while keeping the limited sample size in mind.

5. **Delete and update operations** — Several operations have P99 values above 40 seconds. Inspect cascades, signals, transaction duration, and database locks.

### 7.4. Profiling Checklist

For each prioritized endpoint:

- Measure view execution time separately from total Nginx response time.
- Record SQL query count and cumulative query duration per request.
- Identify slow queries and missing indexes.
- Check for N+1 queries and unnecessary related-object loading.
- Inspect serializer and validation costs.
- Check transaction duration and lock waits.
- Observe database connection acquisition and reuse.
- Compare the same endpoint at low concurrency and during the spike.
- Correlate slow requests with Gunicorn worker activity and database metrics.

## 8. Host and WSL Resource Utilization

The resource-monitoring log contains periodic WSL system and Docker container samples.

For the period approximately 19:10–19:21, the WSL environment reported:

| Metric | Observation |
|---|---:|
| Linux Memory Total | Approximately 5.7 GiB |
| Used Memory | Approximately 1.1–1.2 GiB |
| Available Memory | Approximately 4.5–4.6 GiB |
| Swap Usage | 0 |
| Average 1-minute Load Average | Approximately 2.01 |
| Maximum 1-minute Load Average | Approximately 3.07 |

Memory usage remained relatively stable, and no swap usage was observed.

The WSL memory figures describe the Linux environment and should not be confused with total physical RAM on the Windows host.

## 9. Docker Container Resource Utilization

The following statistics were calculated from the resource-monitoring samples between approximately 19:10 and 19:21.

These are averages of periodic samples, not continuous measurements.

| Container | Samples | Average CPU | Maximum CPU | Average Memory | Maximum Memory |
|---|---:|---:|---:|---:|---:|
| `dj-warelio` | 122 | 111.38% | 196.43% | 182.63 MiB | 185.30 MiB |
| `warelio-pubsub` | 122 | 36.43% | 171.50% | 156.99 MiB | 211.30 MiB |
| `warelio-db` | 122 | 11.25% | 36.72% | 53.94 MiB | 58.40 MiB |
| `nginx-dj-warelio` | 122 | 1.35% | 3.71% | 17.22 MiB | 19.53 MiB |
| `warelio-locust` | 122 | 5.86% | 15.51% | 86.92 MiB | 92.31 MiB |

**Note:** Docker CPU percentages are reported relative to CPU cores. Values above 100% can occur when a container uses more than one CPU core.

### 9.1. Backend Container — `dj-warelio`

The backend container had the highest average CPU utilization, approximately 111.38%, and peaked at approximately 196.43%.

Its maximum observed memory usage was approximately 185.30 MiB.

This indicates that the backend was the largest CPU consumer during the test.

The peak near 200% indicates that the container used nearly two CPU cores at that sample. This is compatible with the two-worker configuration, but does not prove that both workers were continuously busy.

The backend is the primary target for endpoint-level profiling and application-level optimization.

### 9.2. PubSub Container — `warelio-pubsub`

The PubSub container averaged approximately 36.43% CPU, with a peak of 171.50%.

Maximum observed memory was approximately 211.30 MiB.

The peak indicates occasional bursts of CPU activity. Queue depth, consumer throughput, and message-processing delays should be investigated if PubSub becomes relevant to the slow request paths.

### 9.3. PostgreSQL Container — `warelio-db`

PostgreSQL averaged approximately 11.25% CPU and peaked at 36.72%.

Maximum observed memory was approximately 58.40 MiB.

These samples do not show sustained PostgreSQL CPU saturation.

However, low database CPU utilization does not rule out slow SQL queries, lock waits, or other database-related delays. Connection monitoring provides additional information about database connection behavior.

### 9.4. Nginx Container — `nginx-dj-warelio`

Nginx CPU usage remained low, with approximately 1.35% average and 3.71% maximum CPU utilization.

Maximum observed memory was approximately 19.53 MiB.

There is no indication that Nginx was a major CPU or memory consumer during this test.

### 9.5. Locust Container — `warelio-locust`

Locust averaged approximately 5.86% CPU and peaked at 15.51%.

Maximum observed memory was approximately 92.31 MiB.

Based on these samples, the Locust container does not appear to be the dominant CPU consumer in this run.

## 10. PostgreSQL Connection Analysis

### 10.1. Monitoring Overview

The PostgreSQL connection-monitoring CSV contains:

- 2,079 total monitoring rows.
- 1,386 rows associated with `warelio-django`.
- 693 rows associated with `pg_connection_monitor`.
- 28 distinct Django PostgreSQL backend PIDs.

The monitoring period covered approximately 19:08–19:21.

The `application_name` setting worked as expected: Django connections were identifiable through the value:

```text
warelio-django
```

The monitoring script was also identifiable through:

```text
pg_connection_monitor
```

### 10.2. Number of Django Connections

The number of simultaneous Django connections observed at each monitoring sample was:

| Metric | Result |
|---|---:|
| Monitoring Samples | 762 |
| Samples with 1 Django Connection | 138 |
| Samples with 2 Django Connections | 624 |
| Maximum Simultaneous Django Connections | 2 |
| Average Connections per Sample | 1.82 |
| Distinct Django Backend PIDs | 28 |

No monitoring sample contained more than two simultaneous Django connections.

This is consistent with the current configuration of two synchronous Gunicorn workers, where each worker ordinarily uses its own database connection.

The number of distinct PIDs does not mean that 28 connections were open simultaneously. It means that different PostgreSQL backend processes were observed over the entire monitoring period.

### 10.3. Connection States

The observed Django connection states were:

| State | Recorded Rows |
|---|---:|
| `idle` | 1,373 |
| `active` | 13 |

Most observations showed the Django connections in the `idle` state.

The idle connections were generally associated with:

```text
wait_event_type = Client
wait_event = ClientRead
```

This means PostgreSQL was waiting for the client to send another command.

Only a small number of observations showed Django connections as active.

The monitoring data did not show a sustained period in which multiple Django connections were simultaneously executing queries.

### 10.4. Interpretation of Connection Count

The observed maximum of two simultaneous Django connections is important.

With two synchronous Gunicorn workers and no additional Gunicorn threads configured, each worker normally handles one request at a time and uses its own database connection.

Therefore, the expected number of concurrently used Django database connections is approximately:

```text
2 Gunicorn workers
    |
    +------ Worker 1 -> Database Connection 1
    |
    +------ Worker 2 -> Database Connection 2
```

The monitoring results are consistent with this behavior.

This does not mean that `CONN_MAX_AGE=60` created a connection pool. Django is reusing persistent connections associated with its workers; it is not managing a shared pool of connections from which arbitrary requests acquire and release connections.

### 10.5. Does the Application Need a Separate Connection Pool?

Based on this test, there is no clear evidence that a separate connection pool is currently required.

The reasons are:

- No more than two simultaneous Django connections were observed.
- The connection count remained within the expected range for two synchronous workers.
- Most observed connections were idle rather than actively executing queries.
- PostgreSQL CPU utilization remained relatively low.
- No sustained database CPU saturation was observed.

A connection pooler such as PgBouncer could become useful in a different deployment configuration, particularly if the number of application workers or threads increases significantly, or if many application processes create more database connections than PostgreSQL should handle directly.

However, the current measurements do not justify adding another component solely for this two-worker setup.

### 10.6. Is `CONN_MAX_AGE=60` a Suitable Value?

For the current test configuration, `CONN_MAX_AGE=60` is a reasonable starting point.

The purpose of this setting is to reuse database connections across requests and avoid repeatedly establishing new connections.

The results show:

- Two simultaneous Django connections at most.
- No observed connection count growth beyond the expected worker count.
- No obvious database CPU saturation.
- Better overall application performance compared with BL002.

However, this test changed multiple database-related settings together:

- `CONN_MAX_AGE` changed from `0` to `60`.
- `CONN_HEALTH_CHECKS` was enabled.
- `application_name` was added for monitoring.

Therefore, the performance improvement cannot be attributed exclusively to `CONN_MAX_AGE=60`.

To evaluate the individual effect of persistent connections, a controlled comparison should change only one setting at a time while keeping the workload and environment consistent.

For now, retaining `CONN_MAX_AGE=60` for the next test is reasonable. There is not enough evidence to increase it or decrease it.

### 10.7. Role of `CONN_HEALTH_CHECKS`

`CONN_HEALTH_CHECKS=True` helps Django detect unusable persistent connections before reusing them.

This is useful because persistent connections may become invalid if PostgreSQL or the network closes them.

It does not create a connection pool and does not increase the number of available connections.

Its effect should be evaluated separately if the goal is to measure its performance overhead.

## 11. Performance Comparison with BL002

BL002 used two Gunicorn workers without the persistent connection configuration introduced in this test.

BL003 retained the two-worker configuration and introduced:

```python
'CONN_MAX_AGE': 60,
'CONN_HEALTH_CHECKS': True,
'OPTIONS': {
    'application_name': 'warelio-django',
},
```

### 11.1. Aggregated Performance Comparison

| Metric | BL002 | BL003 | Change |
|---|---:|---:|---:|
| Total Requests | 10,701 | 14,953 | +39.73% |
| Total Failures | 428 | 0 | Decreased |
| Failure Rate | 4.00% | 0% | Decreased |
| Requests Per Second | 13.07 | 20.12 | +53.93% |
| Average Response Time | 5,384 ms | 2,840 ms | -47.25% |
| Median Response Time | 1,000 ms | 2,300 ms | Increased |
| P95 | 23,000 ms | 5,400 ms | -76.52% |
| P99 | 60,000 ms | 43,000 ms | -28.33% |

### 11.2. Throughput Improvement

The average throughput increased from 13.07 RPS in BL002 to 20.12 RPS in BL003.

This represents an increase of approximately 53.93%.

The final request count also increased by approximately 39.73%.

These results indicate that more requests were processed during the BL003 test window.

### 11.3. Response-Time Improvement

The average response time decreased from approximately 5.38 seconds to 2.84 seconds.

P95 decreased from 23 seconds to 5.4 seconds.

P99 decreased from 60 seconds to 43 seconds.

The improvement in P95 is particularly significant. However, the P99 value shows that long-tail latency has not been eliminated.

The median response time increased from 1 second to 2.3 seconds. Therefore, not every response-time metric improved. The overall distribution changed, and the average and higher percentiles should be considered together rather than relying on a single metric.

### 11.4. Failure Comparison

BL002 recorded 428 failures, corresponding to an overall failure rate of approximately 4%.

The BL002 failure export identified two different categories:

- 336 HTTP 400 errors caused by an empty JWT refresh-token field.
- 92 HTTP 504 Gateway Timeout errors.

BL003 recorded zero failures in the final Locust CSV.

This is an improvement in the observed test result. However, because BL002 included a Locust refresh-token issue, the entire reduction in failure count cannot be interpreted as a direct improvement in backend capacity.

### 11.5. Resource Utilization Comparison

In BL003, the backend container was the largest CPU consumer, averaging approximately 111.38% and peaking at 196.43%.

PostgreSQL averaged approximately 11.25% CPU and peaked at 36.72%.

This suggests that backend request processing was the main visible CPU consumer during this test.

The database did not show sustained CPU saturation. Nevertheless, query latency, lock waits, and connection behavior should still be investigated when profiling slow endpoints.

### 11.6. Overall Comparison

The BL003 results are substantially better than BL002 in throughput, average response time, P95, P99, and observed failure count.

However, this comparison does not isolate the effect of each database setting. It shows that the configuration used in BL003 performed better under the recorded workload, not that persistent connections alone caused the entire improvement.

A controlled test changing one database setting at a time would be needed to establish the individual contribution of each setting.

## 12. Recommended Next Steps

1. **Keep `CONN_MAX_AGE=60` for the next controlled test.** The current results do not indicate a need to change this value.

2. **Do not introduce PgBouncer yet.** The observed maximum of two simultaneous Django connections does not show a connection-count problem in the current two-worker configuration.

3. **Profile `/auth/jwt/create/`.** It has the highest average response time among the high-volume endpoints and a P95 of 37 seconds.

4. **Profile `/inventoryvs/warehouse/[id]`.** It has the highest request count and a P99 of 26 seconds.

5. **Investigate stock-request item and stock-entry endpoints.** Their tail latency is high and deserves further examination.

6. **Capture SQL query count and execution time.** Determine whether slow requests are caused by database queries, serialization, validation, or application-level processing.

7. **Monitor Gunicorn workers.** Observe worker utilization and request handling during the spike.

8. **Continue PostgreSQL connection monitoring.** Keep collecting connection count, state, wait events, and backend PID information during future tests.

9. **Run controlled configuration comparisons.** To measure the effect of persistent connections, keep the same workload and compare `CONN_MAX_AGE=0` against `CONN_MAX_AGE=60` without changing other settings.

10. **Collect interval-based Locust statistics.** Export statistics periodically or use stage-specific snapshots to distinguish spike behavior from recovery behavior.

11. **Repeat the test after each meaningful optimization.** Keep user count, spawn rate, test duration, test data, and environment as consistent as possible.

## 13. Limitations

1. The test was performed in a local development environment using WSL2 and Docker, not on production infrastructure.

2. The test was controlled manually through the Locust Web UI.

3. Manually recorded request and failure counts are cumulative snapshots, not per-stage totals.

4. The manually recorded Stage 3 time range overlaps with Stage 4. Exact stage boundaries should be verified before performing more precise stage-level comparisons.

5. The final CSV was exported after the last manual snapshot and contains 149 additional requests.

6. The final Locust CSV provides overall statistics, but cumulative percentiles do not isolate the response-time distribution of individual stages.

7. The resource-monitoring log contains periodic samples and does not provide continuous measurements.

8. The resource-monitoring window does not cover the entire test period equally.

9. The PostgreSQL monitoring script also creates its own connection. Its `pg_connection_monitor` application name must be excluded when calculating Django application connection counts.

10. PostgreSQL connection samples show the connection state at the sampling time. They do not capture every short-lived transition between samples.

11. The connection-monitoring results show the number of observed connections but do not independently prove the absence of every possible database wait.

12. The test does not establish a definitive maximum user capacity or production capacity for the application.

13. Multiple database-related settings were changed together. Therefore, the performance improvement cannot be attributed exclusively to `CONN_MAX_AGE`.

14. The test does not establish that `CONN_MAX_AGE=60` is the optimal value for every deployment configuration.

## 14. Test Artifacts

| Artifact | Description |
|---|---|
| Locust Requests CSV | Per-endpoint request counts, failures, response times, and percentiles |
| PostgreSQL Connections CSV | PostgreSQL connection states, application names, backend PIDs, and query information |
| Resource Monitor Log | WSL system and Docker container resource samples |
| Locust Test Script | Workload definition and virtual user behavior; retain with this test run |
| `baseline_002_spiketest.md` | Previous spike test documentation (BL002) |

## 15. Conclusion

The BL003 spike test evaluated the Warelio backend with two Gunicorn workers and persistent PostgreSQL connections.

The final Locust export recorded:

- **Total requests:** 14,953
- **Total failures:** 0
- **Average throughput:** 20.12 RPS
- **Average response time:** 2.84 seconds
- **Median response time:** 2.3 seconds
- **P95 response time:** 5.4 seconds
- **P99 response time:** 43 seconds

Compared with BL002, throughput increased by approximately 53.93%, average response time decreased by approximately 47.25%, and P95 decreased by approximately 76.52%.

The final CSV also recorded zero failures, although the BL002 failure count included JWT refresh-token test-flow errors in addition to gateway timeouts.

PostgreSQL monitoring showed a maximum of two simultaneous Django connections, consistent with the current two-worker configuration. Most observed connections were idle, and PostgreSQL did not show sustained CPU saturation.

Based on the available measurements, there is no clear need to introduce a separate connection pool for the current configuration. Keeping `CONN_MAX_AGE=60` is a reasonable choice for the next test, but further controlled testing is needed to determine its individual performance impact and whether another value would be better.

The backend container remained the largest CPU consumer, and long-tail latency was still present. Further investigation should focus on authentication, inventory retrieval, stock-entry, and stock-request endpoints.

Overall, BL003 produced substantially better results than BL002. However, additional controlled tests and endpoint profiling are required before drawing conclusions about optimal database settings or sustainable application capacity.