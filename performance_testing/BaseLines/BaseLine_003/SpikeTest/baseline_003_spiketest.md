# Spike Test — Warelio Backend (BL003: Persistent Database Connections)

**Test ID:** BL003  
**Test Date:** December 18, 2026  
**Test Period:** Approximately 19:10–19:22  
**Test Duration:** Approximately 12 minutes  
**Maximum Concurrent Users:** 300  
**Test Tool:** Locust 2.47.0  
**Backend Configuration:** Gunicorn with 2 workers  
**Database:** PostgreSQL 14.25

---

## 1. Overview

This document describes the third spike test performed against the Warelio backend.

The main purpose of this test was to evaluate the application's behavior under a sudden increase in concurrency after modifying Django's database connection configuration.

The previous spike test (BL002) used two Gunicorn workers with `CONN_MAX_AGE=0`.

For BL003, the Gunicorn worker count remained unchanged, while Django's database connection settings were modified:

- `CONN_MAX_AGE` was increased from `0` to `60`.
- `CONN_HEALTH_CHECKS` was enabled.
- PostgreSQL `application_name` was configured to identify Django connections.

The test focused on:

- Response-time changes during sudden increases in concurrency.
- Request throughput (Requests Per Second).
- Failure behavior under high concurrency.
- Application behavior after the load was reduced.
- Host and Docker container resource utilization.
- PostgreSQL connection behavior.
- Endpoint-level performance and profiling priorities.
- Comparison with the previous spike test (BL002).

**Important:** Since multiple database-related settings changed together, the results cannot be attributed exclusively to `CONN_MAX_AGE`.

---

## 2. Test Environment

The test was performed in the local development environment using WSL2 and Docker.

### 2.1. Host Machine

| Component | Specification |
|---|---|
| Operating System | Windows 10 Enterprise |
| CPU | Intel Core i7-6700HQ @ 2.60 GHz |
| Physical Cores | 4 |
| Logical Processors | 8 |
| Installed RAM | Approximately 12 GB |
| Storage | Samsung SSD 860 EVO M.2 1TB + 2TB HDD |
| GPU | NVIDIA GTX 960M |

### 2.2. Development and Runtime Environment

| Component | Version / Configuration |
|---|---|
| WSL | WSL2 |
| Linux Distribution | Ubuntu 24.04.3 |
| Python (Backend) | 3.10.22 |
| Python (Locust) | 3.11.18 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
| Gunicorn Workers | 2 |
| PostgreSQL | 14.25 |
| RabbitMQ | 3.12.14 |
| Nginx | 1.31.10 |
| Locust | 2.47.0 |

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

Both the backend application and Locust were running inside WSL2 and connected through a shared Docker network.

### 2.4. Background Applications

The test was performed on the same local machine used for the previous performance tests.

Other applications running on the host may have shared CPU and memory resources with the test environment.

Therefore, the results should be interpreted as measurements from a local development environment, not an isolated production-like environment.

---

## 3. Application Configuration

### 3.1. Gunicorn Configuration

The backend was configured with two Gunicorn workers.

The command was equivalent to:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

The worker count was kept unchanged compared with BL002.

### 3.2. Django Database Configuration

The following database configuration was used in BL003:

```python
'CONN_MAX_AGE': 60,
'OPTIONS': {
    'application_name': 'warelio-django',
},
'CONN_HEALTH_CHECKS': True,
```

#### CONN_MAX_AGE

`CONN_MAX_AGE=60` allows Django to reuse database connections rather than closing them immediately after each request.

The maximum age of a persistent connection is 60 seconds.

This setting was changed from `CONN_MAX_AGE=0`, which was used in BL002.

#### CONN_HEALTH_CHECKS

`CONN_HEALTH_CHECKS=True` enables Django to check the usability of persistent connections before reusing them in relevant cases.

It does not create a connection pool and does not increase the number of available database connections.

#### application_name

The PostgreSQL application name was configured as:

```text
warelio-django
```

This made it possible to distinguish Django connections from the monitoring script's own database connections in `pg_stat_activity`.

It was particularly useful for observing the number and state of Django database connections during the test.

---

## 4. Test Configuration

### 4.1. Spike Test Strategy

The test consisted of five consecutive stages.

The target concurrency was increased from 30 to 300 users, maintained at 300, and then reduced to 30 users to observe the application's behavior during load reduction and recovery.

| Stage | Description | Target Users | Spawn Rate (users/sec) | Duration |
|---|---|---:|---:|---:|
| 1 | Baseline | 30 | 5 | 2 min |
| 2 | Initial Spike | 300 | 30 | 1 min |
| 3 | Sustained Spike | 300 | 30 | Approximately 3 min |
| 4 | Load Reduction | 30 | 50 | Approximately 1 min |
| 5 | Recovery Observation | 30 | 5 | Approximately 5 min |

The test was controlled manually through the Locust Web UI.

User count and spawn rate were changed at each stage.

### 4.2. Monitoring

The following monitoring methods were used:

- Locust CSV exports for request statistics and endpoint-level performance.
- PostgreSQL connection monitoring through `pg_stat_activity`.
- Docker resource monitoring for container CPU and memory utilization.
- WSL system monitoring for memory, swap, and load average.

The monitoring scripts recorded periodic samples during the test.

The monitoring windows may include samples from before or after the exact active test period. Therefore, resource averages should not be interpreted as stage-specific measurements.

---

## 5. Stage Results

The following values are the manually recorded Locust snapshots.

**Important:** Request counts and failure counts are cumulative snapshots, not independent per-stage totals.

| Stage | Time | Users | Requests (Cumulative) | Failures (Cumulative) | P95 | P99 | Current RPS |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | 19:10–19:12 | 30 | 1,078 | 0 | 2,900 ms | 5,500 ms | — |
| 2 | 19:12–19:13 | 300 | 1,995 | 0 | 7,100 ms | 8,100 ms | 14 |
| 3 | 19:13–19:19* | 300 | 10,679 | 0 | 7,700 ms | 45,000 ms | 57.9 |
| 4 | 19:16–19:17* | 30 | 12,213 | 0 | 6,700 ms | 45,000 ms | 5.7 |
| 5 | 19:17–19:22 | 30 | 14,804 | 0 | 5,500 ms | 43,000 ms | 10 |

*The manually recorded time ranges for Stage 3 and Stage 4 overlap. The original snapshots are retained here rather than silently correcting their timestamps.*

### 5.1. Stage Observations

**Stage 1 — Baseline**

At 30 concurrent users:

- No failures were recorded.
- P95 was approximately 2.9 seconds.
- P99 was approximately 5.5 seconds.

**Stage 2 — Initial Spike**

The target concurrency was increased to 300 users.

- No failures were recorded.
- P95 increased to approximately 7.1 seconds.
- P99 increased to approximately 8.1 seconds.
- The observed RPS was approximately 14.

**Stage 3 — Sustained Spike**

The application remained under the 300-user target concurrency.

- Cumulative requests reached 10,679.
- No failures were recorded.
- P95 reached approximately 7.7 seconds.
- P99 increased to approximately 45 seconds.
- The recorded RPS was approximately 57.9.

The P95 remained considerably lower than the P95 observed during the corresponding sustained-load phase in BL002.

However, the P99 increase indicates that some requests still experienced substantial delays.

**Stage 4 — Load Reduction**

The target concurrency was reduced to 30 users.

- Cumulative requests reached 12,213.
- No failures were recorded.
- P95 was approximately 6.7 seconds.
- P99 remained at approximately 45 seconds.

**Stage 5 — Recovery Observation**

The application remained at 30 users.

- Cumulative requests reached 14,804.
- No failures were recorded.
- P95 decreased to approximately 5.5 seconds.
- P99 decreased slightly to approximately 43 seconds.

The lower P95 suggests improvement in the cumulative response-time distribution after load reduction.

However, P99 remained high. The cumulative snapshots do not establish the exact recovery time or the response-time distribution of Stage 5 alone.

---

## 6. Final Locust Results

The final Locust CSV export is used as the authoritative source for the overall request statistics.

The final export may differ slightly from the last manually recorded snapshot because requests continued to be processed around the time the test was stopped and the CSV files were collected.

### 6.1. Aggregated Statistics

| Metric | Final Result |
|---|---:|
| Total Requests | 14,953 |
| Total Failures | 0 |
| Failure Rate | 0% |
| Requests Per Second | 20.12 |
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
| P95 | 5,400 ms |
| P98 | 26,000 ms |
| P99 | 43,000 ms |
| P99.9 | 49,000 ms |

The difference between the median and the higher percentiles indicates a skewed response-time distribution.

Most requests completed considerably faster than the slowest requests, but a smaller portion experienced long delays.

Although the test recorded no failures, the high P99 and P99.9 values show that tail latency remains an important area for investigation.

### 6.3. Snapshot and CSV Difference

| Metric | Last Manual Snapshot (Stage 5) | Final CSV | Difference |
|---|---:|---:|---:|
| Requests | 14,804 | 14,953 | +149 |
| Failures | 0 | 0 | 0 |

The final CSV is used for overall statistics, while the manually recorded snapshots provide an approximate view of how the test evolved across stages.

---

## 7. Failure Analysis

The final Locust export recorded no failures.

| Failure Type | Occurrences |
|---|---:|
| HTTP 400 | 0 |
| HTTP 504 | 0 |
| Other Recorded Failures | 0 |
| **Total** | **0** |

Unlike BL002, no empty JWT refresh-token errors or Nginx gateway timeout errors were recorded.

This is an important improvement in the observed behavior under the tested workload.

However, the absence of failures does not mean that all requests completed within an acceptable response-time target.

The high tail latency indicates that some requests still experienced substantial delays.

Therefore, both failure rate and response-time percentiles should be considered when evaluating the test.

---

## 8. Endpoint-Level Performance

The endpoint statistics below were extracted from the final Locust requests CSV.

### 8.1. Endpoints with High Request Volume

| Endpoint | Requests | Average | P95 | P99 |
|---|---:|---:|---:|---:|
| `GET /inventoryvs/warehouse/[id]` | 1,185 | 2,285 ms | 3,700 ms | 26,000 ms |
| `POST /auth/jwt/refresh/` | 1,000 | 2,612 ms | 4,300 ms | 42,000 ms |
| `POST /auth/jwt/create/` | 980 | 6,758 ms | 37,000 ms | 47,000 ms |
| `GET /inventoryvs/[id]` | 590 | 2,692 ms | 4,000 ms | 45,000 ms |
| `GET /stockentryvs/[id]` | 487 | 2,610 ms | 3,900 ms | 43,000 ms |
| `GET /stockentryvs/` | 424 | 2,457 ms | 4,200 ms | 30,000 ms |
| `POST /stockentryvs/create/invalid` | 352 | 3,088 ms | 4,400 ms | 47,000 ms |

### 8.2. Endpoints with High Response Times

| Endpoint | Requests | Average | P95 | P99 |
|---|---:|---:|---:|---:|
| `POST /auth/jwt/create/` | 980 | 6,758 ms | 37,000 ms | 47,000 ms |
| `POST /stock_requstvs_item/create/invalid` | 65 | 4,793 ms | 43,000 ms | 45,000 ms |
| `GET /stock_requstvs_item/[id]` | 97 | 3,376 ms | 12,000 ms | 43,000 ms |
| `DELETE /productvs/delete` | 103 | 3,355 ms | 7,500 ms | 47,000 ms |
| `POST /warehouevs/create/invalid` | 200 | 3,212 ms | 6,400 ms | 48,000 ms |
| `PATCH /projectvs/update` | 214 | 3,178 ms | 5,700 ms | 47,000 ms |
| `DELETE /suppliervs/delete` | 97 | 3,141 ms | 7,300 ms | 43,000 ms |

### 8.3. Endpoint Analysis

**JWT Creation**

`POST /auth/jwt/create/` remains one of the most important endpoints to investigate.

It processed 980 requests, with an average response time of approximately 6.76 seconds and a P95 of 37 seconds.

Password verification, authentication backend operations, database access, and per-request queries should be investigated.

**Inventory Endpoints**

`GET /inventoryvs/warehouse/[id]` processed 1,185 requests.

Its average response time was approximately 2.29 seconds, but its P99 reached 26 seconds.

The high request volume makes this endpoint a useful candidate for profiling.

Inspect:

- SQL query count.
- Query execution time.
- Related-object loading.
- Serializer behavior.
- Index usage.

**Stock Entry Endpoints**

Both stock-entry list and detail endpoints showed elevated tail latency.

Their average response times were relatively close, but their P99 values were considerably higher.

Query behavior, serialization, and related-object access should be examined.

**Invalid-Validation Endpoints**

Several invalid-validation endpoints showed high P95 and P99 values.

Validation paths should be investigated to determine whether they perform unnecessary database queries or other expensive operations.

**Delete and Update Operations**

Product deletion, supplier deletion, and project update also showed high tail latency.

Potential areas to investigate include:

- Related-row operations.
- Cascading deletes.
- Signals.
- Transaction duration.
- Lock waits.
- Database query efficiency.

### 8.4. Recommended Profiling Order

Based on request volume and response-time distribution, the following endpoints should be prioritized:

1. `POST /auth/jwt/create/`
2. `GET /inventoryvs/warehouse/[id]`
3. `GET /inventoryvs/[id]`
4. `GET /stockentryvs/[id]`
5. `GET /stockentryvs/`
6. Stock request item detail and invalid-validation endpoints.
7. Product and supplier delete operations.
8. Project update.

This order is an investigation priority, not a claim that the endpoint itself is the root cause of the observed latency.

### 8.5. Profiling Checklist

For each prioritized endpoint:

- Measure view execution time separately from total Nginx response time.
- Record SQL query count per request.
- Record cumulative SQL query duration.
- Identify slow queries and missing indexes.
- Check for N+1 queries.
- Inspect serializer and validation costs.
- Check transaction duration and lock waits.
- Observe database connection acquisition and reuse.
- Compare behavior at low concurrency and during the spike.

---

## 9. WSL System Resource Utilization

The resource-monitoring log recorded the following WSL system-level observations.

| Metric | Observed Value |
|---|---:|
| WSL Memory Total | Approximately 5.7 GiB |
| Used Memory | Approximately 1.1–1.2 GiB |
| Available Memory | Approximately 4.5–4.6 GiB |
| Swap Usage | 0 |
| Average 1-minute Load Average | Approximately 2.01 |
| Maximum 1-minute Load Average | Approximately 3.07 |

Memory usage remained relatively low, and no swap usage was observed.

The recorded load average increased during the test but did not indicate a clear system-wide memory limitation.

These figures describe the WSL environment, not the total physical RAM usage of the Windows host.

---

## 10. Docker Container Resource Utilization

The following statistics were calculated from the Docker resource-monitoring log.

The monitoring log contained 122 samples for each container.

### 10.1. CPU and Memory Statistics

| Container | Samples | Average CPU | Maximum CPU | Average Memory | Maximum Memory |
|---|---:|---:|---:|---:|---:|
| `dj-warelio` | 122 | 111.38% | 196.43% | 182.63 MiB | 185.30 MiB |
| `warelio-pubsub` | 122 | 36.43% | 171.50% | 156.99 MiB | 211.30 MiB |
| `warelio-db` | 122 | 11.25% | 36.72% | 53.94 MiB | 58.40 MiB |
| `nginx-dj-warelio` | 122 | 1.35% | 3.71% | 17.22 MiB | 19.53 MiB |
| `warelio-locust` | 122 | 5.86% | 15.51% | 86.92 MiB | 92.31 MiB |

**Note:** Docker CPU percentages are reported relative to CPU cores. Values above 100% indicate that a container used more than one CPU core at the corresponding sample.

The averages cover the resource-monitoring window and are not isolated measurements for individual test stages.

### 10.2. Backend Container — `dj-warelio`

The backend container had the highest average CPU utilization:

- Average CPU: 111.38%
- Maximum CPU: 196.43%
- Average memory: 182.63 MiB
- Maximum memory: 185.30 MiB

The peak CPU value indicates that the container used more than one CPU core at that sample.

The backend remained the largest average CPU consumer among the monitored containers.

This makes backend request processing and endpoint-level profiling important areas for further investigation.

However, CPU utilization alone does not establish the root cause of the high response times.

### 10.3. PubSub Container — `warelio-pubsub`

The PubSub container showed:

- Average CPU: 36.43%
- Maximum CPU: 171.50%
- Average memory: 156.99 MiB
- Maximum memory: 211.30 MiB

Average CPU utilization was higher than in BL002.

The maximum CPU value also indicates occasional bursts of activity.

Further investigation should include:

- RabbitMQ queue depth.
- Message publish rate.
- Message consumption rate.
- Consumer processing time.
- Message backlog during high concurrency.

The available CPU and memory samples alone do not establish whether PubSub contributed to request latency.

### 10.4. PostgreSQL Container — `warelio-db`

PostgreSQL showed:

- Average CPU: 11.25%
- Maximum CPU: 36.72%
- Average memory: 53.94 MiB
- Maximum memory: 58.40 MiB

The recorded CPU utilization was lower than the backend container's utilization.

These measurements do not show sustained PostgreSQL CPU saturation.

However, low CPU utilization does not rule out:

- Slow SQL queries.
- Lock waits.
- Connection acquisition delays.
- Inefficient query plans.
- Database I/O latency.

Database-level profiling remains necessary.

### 10.5. Nginx Container — `nginx-dj-warelio`

Nginx showed very low CPU utilization:

- Average CPU: 1.35%
- Maximum CPU: 3.71%
- Average memory: 17.22 MiB
- Maximum memory: 19.53 MiB

The resource samples do not suggest that Nginx CPU utilization was a major limitation.

### 10.6. Locust Container — `warelio-locust`

Locust showed:

- Average CPU: 5.86%
- Maximum CPU: 15.51%
- Average memory: 86.92 MiB
- Maximum memory: 92.31 MiB

Based on these samples, the Locust container was not the dominant CPU consumer during this run.

---

## 11. PostgreSQL Connection Analysis

One of the main goals of BL003 was to observe Django's database connections after enabling persistent connections.

The `application_name` setting made it possible to identify Django connections separately from monitoring connections.

### 11.1. Monitoring Data Summary

The PostgreSQL monitoring CSV contained:

| Metric | Result |
|---|---:|
| Total Monitoring Rows | 2,079 |
| Django Connection Rows | 1,386 |
| Monitoring Connection Rows | 693 |
| Distinct Monitoring Samples | 762 |
| Maximum Simultaneous Django Connections | 2 |
| Average Simultaneous Django Connections | 1.82 |
| Distinct Django Backend PIDs During the Test | 28 |

The monitoring period covered approximately 19:08–19:21.

The 28 distinct Django backend PIDs represent connections observed over the entire monitoring period, not 28 simultaneous connections.

### 11.2. Simultaneous Django Connections

The recorded simultaneous connection counts were:

| Number of Django Connections | Number of Samples |
|---|---:|
| 1 | 138 |
| 2 | 624 |
| **Total** | **762** |

The maximum observed number of simultaneous Django connections was two.

This is consistent with the two synchronous Gunicorn workers used in the test.

It is important to distinguish between:

- The total number of distinct connections created over the entire test.
- The number of connections open simultaneously at a particular moment.

The 28 distinct backend PIDs do not mean that 28 Django connections were open at the same time.

### 11.3. Connection States

The recorded Django connection states were:

| State | Rows |
|---|---:|
| Idle | 1,373 |
| Active | 13 |

Most observed Django connections were idle.

The majority of idle rows had:

```text
wait_event_type = Client
wait_event = ClientRead
```

This indicates that PostgreSQL was waiting for the client to send another command on those connections.

### 11.4. Interpretation

The connection-monitoring results show that:

- Django used no more than two simultaneous connections in the recorded samples.
- The observed maximum is consistent with two synchronous Gunicorn workers.
- Persistent connections were being retained and reused.
- The distinct PID count over the whole monitoring period should not be confused with simultaneous connection count.

The periodic monitoring approach cannot capture every short-lived connection transition between samples.

### 11.5. Is PgBouncer Necessary?

Based on the observed connection count, there is no immediate evidence that PgBouncer is required for the current two-worker configuration.

Persistent connections and a connection pool are different concepts.

`CONN_MAX_AGE=60` allows Django to reuse connections associated with its database access. It does not create a shared connection pool.

If the application later uses more workers, threads, or processes, the number of simultaneous database connections may increase.

At that point, connection limits and the possible use of a pooler should be evaluated again.

### 11.6. Connection Configuration Recommendation

For the next experiment, retaining:

```python
'CONN_MAX_AGE': 60,
'CONN_HEALTH_CHECKS': True,
```

is reasonable.

However, the current measurements do not prove that 60 seconds is the optimal connection lifetime.

A controlled test with one configuration change at a time would provide stronger evidence.

---

## 12. Performance Analysis

### 12.1. Throughput and Response Time

BL003 recorded:

- 14,953 total requests.
- 20.12 requests per second.
- 0 recorded failures.
- 2,839.93 ms average response time.
- 5,400 ms P95 response time.
- 43,000 ms P99 response time.

The results show that the application processed more requests per second than in BL002 while recording substantially lower average and tail response times.

However, the high P99 indicates that a subset of requests continued to experience significant delays.

### 12.2. Failure Rate

No Locust failures were recorded.

In particular, no HTTP 504 gateway timeout responses were observed.

This is a positive result compared with BL002, but it does not mean that the application has no performance bottlenecks.

High response times can occur without producing failed requests.

### 12.3. Backend CPU Utilization

The backend container averaged 111.38% CPU utilization and reached a maximum of 196.43%.

This indicates that the backend was the largest CPU consumer in the recorded samples.

However, the measurements do not establish whether CPU execution, database waiting, worker availability, or another dependency was responsible for each slow request.

### 12.4. PostgreSQL CPU Utilization

PostgreSQL averaged 11.25% CPU and reached a maximum of 36.72%.

There was no evidence of sustained database CPU saturation.

Nevertheless, database CPU utilization alone cannot rule out inefficient queries, locks, or connection-related delays.

### 12.5. Tail Latency Remains an Issue

Although P95 decreased considerably compared with BL002, P99 remained at 43 seconds.

This suggests that the slowest portion of requests still needs investigation.

Endpoint-level profiling should focus on the authentication endpoint, stock request item endpoints, and other paths with unusually high P95 and P99 values.

### 12.6. Memory Utilization

WSL memory usage remained relatively low, no swap usage was observed, and Docker container memory consumption remained stable.

Based on the available measurements, memory exhaustion does not appear to be the leading limitation in this test.

---

## 13. Comparison with BL002 (Previous Spike Test)

This section compares BL003 with the previous spike test, BL002.

Both tests used:

- Two Gunicorn workers.
- A maximum target concurrency of 300 users.
- The same five-stage spike-test strategy.
- Approximately 12 minutes of testing.

The main configuration differences were related to Django's database connection handling.

### 13.1. Test Configuration Comparison

| Configuration | BL002 | BL003 |
|---|---|---|
| Gunicorn Workers | 2 | 2 |
| Maximum Concurrent Users | 300 | 300 |
| Test Stages | 5 | 5 |
| Test Duration | ~12 minutes | ~12 minutes |
| `CONN_MAX_AGE` | 0 | 60 |
| `CONN_HEALTH_CHECKS` | Not enabled | True |
| `application_name` | Not configured | `warelio-django` |

The worker count remained unchanged.

BL003 introduced persistent database connections, enabled connection health checks, and configured a PostgreSQL application name.

Since multiple settings changed together, the results cannot isolate the effect of any single setting.

### 13.2. Overall Locust Results

| Metric | BL002 | BL003 | Change |
|---|---:|---:|---:|
| Total Requests | 10,701 | 14,953 | +39.73% |
| Total Failures | 428 | 0 | 100% reduction |
| Failure Rate | 4.00% | 0% | Improved |
| Requests Per Second | 13.07 | 20.12 | +53.93% |
| Median Response Time | 1,000 ms | 2,300 ms | 130% higher |
| Average Response Time | 5,384.12 ms | 2,839.93 ms | 47.25% lower |
| Minimum Response Time | 2.98 ms | 3.27 ms | Slightly higher |
| Maximum Response Time | 60,066.36 ms | 49,454.09 ms | 17.67% lower |
| P95 | 23,000 ms | 5,400 ms | 76.52% lower |
| P98 | 53,000 ms | 26,000 ms | 50.94% lower |
| P99 | 60,000 ms | 43,000 ms | 28.33% lower |

#### Performance Interpretation

BL003 showed substantial improvements in several important performance indicators.

- Throughput increased by approximately 53.93%.
- The total number of recorded requests increased by approximately 39.73%.
- Average response time decreased by approximately 47.25%.
- P95 decreased by approximately 76.52%.
- P98 decreased by approximately 50.94%.
- P99 decreased by approximately 28.33%.

However, median response time increased from 1,000 ms to 2,300 ms.

This means that the improvement was not uniform across the entire response-time distribution.

The overall results indicate improved throughput and tail latency, but not that every request became faster.

### 13.3. Failure Comparison

BL002 recorded 428 failures:

| Failure Type | Occurrences |
|---|---:|
| HTTP 400 — Empty JWT refresh token | 336 |
| HTTP 504 — Gateway Timeout | 92 |
| Total | 428 |

BL003 recorded zero failures.

The 336 HTTP 400 failures in BL002 were associated with an empty refresh-token field in the Locust JWT refresh flow.

These should not be interpreted as backend capacity failures.

The remaining 92 HTTP 504 responses were returned by Nginx when an upstream response was not received in time.

BL003 recorded no HTTP 400 or HTTP 504 failures.

This is a significant improvement in the observed behavior under the tested workload.

However, the available measurements do not establish the exact reason why the 504 responses disappeared.

### 13.4. Stage-Level Comparison

Both tests used the same five-stage strategy.

The following table compares the manually recorded cumulative Locust snapshots.

| Stage | BL002 P95 | BL002 P99 | BL003 P95 | BL003 P99 |
|---|---:|---:|---:|---:|
| 1 — Baseline | 1,500 ms | 4,800 ms | 2,900 ms | 5,500 ms |
| 2 — Initial Spike | 34,000 ms | 58,000 ms | 7,100 ms | 8,100 ms |
| 3 — Sustained Spike | 52,000 ms | 60,000 ms | 7,700 ms | 45,000 ms |
| 4 — Load Reduction | 35,000 ms | 60,000 ms | 6,700 ms | 45,000 ms |
| 5 — Recovery | 24,000 ms | 60,000 ms | 5,500 ms | 43,000 ms |

These values are cumulative snapshots, not independent statistics for each stage.

The comparison suggests that:

- BL003 had slightly higher latency during the initial 30-user baseline.
- During the initial spike, BL003 showed substantially lower P95 and P99 values.
- During sustained load, BL003 maintained a much lower P95.
- After reducing concurrency, BL003 continued to show lower P95 values.
- P99 remained elevated in the later BL003 snapshots, although it was lower than the 60-second values observed in BL002.

The manually recorded BL003 Stage 3 and Stage 4 time ranges overlap. Therefore, these snapshots should be treated as approximate observations.

The cumulative snapshots also cannot establish an exact recovery time.

### 13.5. Docker Resource Utilization Comparison

#### CPU

| Container | BL002 Avg CPU | BL003 Avg CPU | BL002 Max CPU | BL003 Max CPU |
|---|---:|---:|---:|---:|
| `dj-warelio` | 109.25% | 111.38% | 197.54% | 196.43% |
| `warelio-pubsub` | 26.80% | 36.43% | 159.74% | 171.50% |
| `warelio-db` | 16.18% | 11.25% | 56.15% | 36.72% |
| `nginx-dj-warelio` | 0.91% | 1.35% | 2.02% | 3.71% |
| `warelio-locust` | 4.22% | 5.86% | 29.14% | 15.51% |

#### Memory

| Container | BL002 Avg Memory | BL003 Avg Memory | BL002 Max Memory | BL003 Max Memory |
|---|---:|---:|---:|---:|
| `dj-warelio` | 183.91 MiB | 182.63 MiB | 187.20 MiB | 185.30 MiB |
| `warelio-pubsub` | 157.87 MiB | 156.99 MiB | 209.50 MiB | 211.30 MiB |
| `warelio-db` | 49.38 MiB | 53.94 MiB | 53.02 MiB | 58.40 MiB |
| `nginx-dj-warelio` | 17.03 MiB | 17.22 MiB | 19.78 MiB | 19.53 MiB |
| `warelio-locust` | 84.84 MiB | 86.92 MiB | 91.33 MiB | 92.31 MiB |

**Note:** CPU averages cover the resource-monitoring windows and are not strictly stage-isolated measurements.

#### Resource Interpretation

**Backend**

Average CPU utilization remained nearly unchanged:

- BL002: 109.25%
- BL003: 111.38%

Despite processing more requests and achieving higher throughput, backend average CPU utilization was similar in both runs.

This is an interesting observation, but it does not establish a definitive improvement in CPU efficiency because the tests were not performed under perfectly identical environmental conditions.

**PostgreSQL**

PostgreSQL showed lower average and maximum CPU utilization in BL003:

- Average CPU decreased from 16.18% to 11.25%.
- Maximum CPU decreased from 56.15% to 36.72%.

These measurements do not indicate sustained database CPU saturation in either test.

However, low CPU utilization does not rule out slow queries, lock contention, or connection-related waiting.

**PubSub**

Average CPU utilization increased from 26.80% to 36.43%.

Queue depth, message processing rate, and consumer delays should be monitored in future tests.

**Memory**

Memory consumption remained relatively stable across most containers.

The measurements do not suggest that memory exhaustion was the primary limitation in either run.

### 13.6. PostgreSQL Connection Comparison

BL002 used:

```python
'CONN_MAX_AGE': 0
```

BL003 used:

```python
'CONN_MAX_AGE': 60,
'CONN_HEALTH_CHECKS': True,
'OPTIONS': {
    'application_name': 'warelio-django',
},
```

PostgreSQL connection monitoring was introduced in BL003 using the configured application name.

The monitoring results showed:

- A maximum of two simultaneous Django connections.
- An average of approximately 1.82 simultaneous Django connections.
- 28 distinct Django backend PIDs over the entire monitoring period.
- Most observed Django connection rows were idle.

The maximum of two simultaneous connections is consistent with the two synchronous Gunicorn workers used in the test.

The distinct PID count should not be interpreted as simultaneous connection count.

There is no immediate evidence that PgBouncer is required for the current two-worker configuration.

However, these results do not prove that `CONN_MAX_AGE=60` is optimal.

### 13.7. Endpoint Comparison

Both tests identified JWT creation, inventory retrieval, stock request operations, and other database-backed endpoints as important profiling targets.

In BL002, notable endpoints included:

- `POST /auth/jwt/create/`
- `GET /inventoryvs/warehouse/[id]`
- Stock request detail and list endpoints.
- Project, warehouse, and category delete operations.
- Create and invalid-validation paths.

In BL003, high latency remained visible in:

- `POST /auth/jwt/create/`
- Stock request item detail and invalid-validation endpoints.
- Product and supplier delete operations.
- Project update.
- Inventory and stock-entry retrieval.

The endpoint statistics should be compared directly only when request behavior, endpoint definitions, test data, and measurement conditions are sufficiently consistent.

The most useful next step is to profile these endpoints individually rather than assume that the database connection configuration is the only factor affecting their performance.

### 13.8. Overall Comparison Conclusion

BL003 demonstrated a substantial improvement over BL002 under the tested spike workload.

The main observed improvements were:

- Approximately 53.93% higher throughput.
- Approximately 47.25% lower average response time.
- Approximately 76.52% lower P95 latency.
- Approximately 50.94% lower P98 latency.
- Approximately 28.33% lower P99 latency.
- No recorded Locust failures, including no HTTP 504 responses.

The median response time increased, and P99 remained relatively high.

The resource measurements showed similar backend CPU utilization, lower PostgreSQL CPU utilization, and relatively stable memory consumption.

The PostgreSQL connection monitoring showed no more than two simultaneous Django connections in the recorded samples, consistent with the two-worker synchronous Gunicorn configuration.

The results are encouraging, but they do not prove that `CONN_MAX_AGE=60` alone caused the improvement.

BL003 changed multiple Django database settings, and both tests were executed on a shared local machine rather than an isolated production-like environment.

A controlled follow-up experiment should isolate the database connection settings while keeping the workload, test data, worker count, and environment as consistent as possible.

---

## 14. Recommended Next Steps

Based on the results of BL003, the following steps are recommended.

1. **Keep the current database configuration for the next controlled run.** Retain `CONN_MAX_AGE=60` and `CONN_HEALTH_CHECKS=True` as the current experimental configuration.

2. **Isolate configuration changes.** Run separate tests to understand the individual impact of persistent connections and health checks.

3. **Profile JWT creation.** Investigate password verification, authentication backend work, and database queries.

4. **Profile inventory endpoints.** Focus on query count, query duration, related-object loading, and serialization.

5. **Investigate stock request item endpoints.** Their P95 and P99 values indicate significant tail latency.

6. **Inspect SQL behavior.** Capture slow queries, query plans, locks, and connection acquisition time.

7. **Monitor Gunicorn workers.** Observe worker utilization, request handling, and worker availability during the spike.

8. **Monitor RabbitMQ/PubSub.** Capture queue depth, publish/consume rates, and message processing delays.

9. **Collect interval-based Locust statistics.** Export request statistics every 30 seconds or use stage-specific measurements to analyze spike and recovery behavior more accurately.

10. **Repeat the test under controlled conditions.** Keep user count, spawn rate, test duration, test data, worker count, and environment consistent.

11. **Revisit connection pooling if concurrency architecture changes.** If the application adds more workers or threads, reassess simultaneous database connections and database connection limits.

---

## 15. Limitations

1. The test was performed in a local development environment using WSL2 and Docker, not on production infrastructure.

2. The backend and Locust shared the same physical host and available system resources.

3. The test was controlled manually through the Locust Web UI.

4. Manually recorded stage request and failure counts are cumulative snapshots, not per-stage totals.

5. The manually recorded BL003 Stage 3 and Stage 4 time ranges overlap.

6. The final Locust CSV contains 149 more requests than the last manually recorded snapshot.

7. The resource-monitoring log includes periodic samples and does not isolate every test stage.

8. Docker CPU percentages are relative to CPU cores. Values above 100% indicate use of more than one core.

9. PostgreSQL connection monitoring was periodic and may not capture short-lived changes between samples.

10. The 28 distinct Django backend PIDs represent connections observed over the entire monitoring period, not simultaneous connections.

11. The tests changed multiple Django database settings together. Therefore, the observed improvements cannot be attributed exclusively to `CONN_MAX_AGE`.

12. Endpoint-level response times do not independently identify the root cause of slow requests.

13. The test does not establish a definitive maximum user capacity or production capacity for the application.

14. The cumulative recovery snapshots cannot establish an exact recovery time.

---

## 16. Test Artifacts

The following artifacts should be retained with this test run.

| Artifact | Description |
|---|---|
| Locust Requests CSV | Per-endpoint request counts, failures, response times, and percentiles |
| PostgreSQL Connections CSV | Periodic PostgreSQL connection snapshots |
| Resource Monitor Log | WSL system and Docker container resource samples |
| Locust Test Script | Workload definition and virtual user behavior |
| `baseline_002_spiketest.md` | Previous spike test documentation (BL002) |

### 16.1. Artifact Files

**Locust Requests CSV**

```text
Locust_2026-12-18-15h38_locustfile.py_http___nginx-dj-warelio_requests.csv
```

**PostgreSQL Connections CSV**

```text
postgres_connections_20261218_190822.csv
```

**Resource Monitor Log**

```text
resource_monitor_20261218_190609.log
```

---

## 17. Final Conclusion

The BL003 spike test evaluated the Warelio backend with two Gunicorn workers and modified Django database connection settings.

The final Locust export recorded:

- **Total requests:** 14,953
- **Total failures:** 0
- **Failure rate:** 0%
- **Average throughput:** 20.12 RPS
- **Average response time:** 2.84 seconds
- **Median response time:** 2.3 seconds
- **P95 response time:** 5.4 seconds
- **P99 response time:** 43 seconds

Compared with BL002, throughput increased considerably, average response time decreased, and the upper response-time percentiles improved.

No HTTP 504 gateway timeouts were recorded in BL003.

PostgreSQL connection monitoring showed a maximum of two simultaneous Django connections in the recorded samples, consistent with the two synchronous Gunicorn workers.

The backend remained the largest CPU consumer, while PostgreSQL showed relatively low CPU utilization. Memory usage remained stable across the monitored containers.

Despite these improvements, high tail latency remains an important issue, particularly for JWT creation, stock request item operations, and several other database-backed endpoints.

The results also do not establish that `CONN_MAX_AGE=60` alone caused the improvement, because multiple Django database settings changed together.

**Overall, BL003 represents a significant improvement in observed spike-test behavior, particularly in throughput, P95 latency, and the absence of gateway timeouts. Further controlled experiments and endpoint profiling are required before drawing conclusions about the individual configuration changes or sustainable application capacity.**