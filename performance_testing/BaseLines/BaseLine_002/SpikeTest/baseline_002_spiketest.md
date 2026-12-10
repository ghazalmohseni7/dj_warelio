# Spike Test — Warelio Backend (BL002: 2 Gunicorn Workers)

**Test Date:** December 10, 2026  
**Test Period:** 12:00 – 12:12  
**Test Duration:** Approximately 12 minutes  
**Maximum Concurrent Users:** 300  
**Test Tool:** Locust 2.47.0  
**Backend Configuration:** Gunicorn with 2 workers

---

## 1. Overview

This document describes the spike test performed against the Warelio backend after configuring Gunicorn to use two workers.

The purpose was to observe the application's behavior when concurrency increases sharply, remains high, and is then reduced. The results are also intended to be compared with the previous spike test (BL001), which used Gunicorn's default configuration without an explicit worker count.

The test focused on:

- Response-time changes during sudden increases in concurrency.
- Request throughput (Requests Per Second).
- Failure behavior under high concurrency.
- Application behavior after the load was reduced.
- Host CPU and memory utilization.
- CPU and memory utilization of individual Docker containers.
- The application's recovery behavior.
- Endpoints that should be investigated through profiling.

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

Both the backend application and Locust were running inside WSL2 and connected through a shared Docker network.

The backend was run with two Gunicorn workers. The exact command used for this run should be retained with the test artifacts; the intended worker configuration is equivalent to:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

### 2.4. Background Applications

The following applications were open during the test:

- Two PyCharm instances
- Google Chrome with four tabs

These applications were running alongside the test and should be considered when interpreting host-level resource utilization.

## 3. Test Configuration

### 3.1. Spike Test Strategy

The test consisted of five consecutive stages. The user count was increased sharply from 30 to 300, maintained at 300, and then reduced to 30 to observe recovery.

| Stage | Description | Target Users | Spawn Rate (users/sec) | Duration |
|---|---|---:|---:|---:|
| 1 | Baseline | 30 | 5 | 2 min |
| 2 | Initial Spike | 300 | 30 | 1 min |
| 3 | Sustained Spike | 300 | 30 | 3 min |
| 4 | Load Reduction | 30 | 50 | 1 min |
| 5 | Recovery Observation | 30 | 5 | 5 min |

The test was controlled manually through the Locust Web UI. User count and spawn rate were changed at each stage.

### 3.2. Monitoring

Host CPU and RAM utilization were observed through Windows Task Manager. A separate resource-monitoring log recorded WSL system memory, CPU load, VM statistics, and Docker container CPU and memory usage.

Locust request and failure statistics were exported to CSV after the test.

**Monitoring window:** The resource log spans approximately 11:57:36–12:12:46. It therefore includes startup/idle samples before the stated test start and samples around the end of the run. Container averages below are averages of the available samples in that log, not stage-isolated averages.

## 4. Stage Results

The following values are the manually recorded Locust snapshots.

**Important:** Request Count and Failure Count are cumulative snapshots, not independent per-stage counts. They must not be added together or interpreted as the number of requests/failures generated only in that stage.

| Stage | Time | Users | Requests (Cumulative) | Failures (Cumulative) | P95 | P99 | Current RPS | Current Failure Rate |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 1 | 12:00–12:02 | 30 | 1,339 | 0 | 1,500 ms | 4,800 ms | 8.3 | 0% |
| 2 | 12:02–12:03 | 300 | 1,905 | 55 | 34,000 ms | 58,000 ms | 9.8 | 0.34% |
| 3 | 12:03–12:06 | 300 | 4,619 | 128 | 52,000 ms | 60,000 ms | 29.3 | 0.4% |
| 4 | 12:06–12:07 | 30 | 7,303 | 198 | 35,000 ms | 60,000 ms | 10.6 | 0.8% |
| 5 | 12:07–12:12 | 30 | 10,580 | 418 | 24,000 ms | 60,000 ms | 10.1 | 0.6% |

The manually recorded “current failure rate” is reproduced as observed in the Locust UI. It is not the same metric as the final cumulative failure ratio calculated from the exported CSV.

### 4.1. Stage Observations

**Stage 1 — Baseline**

At 30 concurrent users, no failures were recorded. P95 was 1.5 seconds and P99 was 4.8 seconds.

**Stage 2 — Initial Spike**

The target concurrency was increased to 300 users at a spawn rate of 30 users per second. P95 increased to 34 seconds and P99 to 58 seconds. The cumulative failure count reached 55.

**Stage 3 — Sustained Spike**

The application remained at 300 target users for another three minutes. The cumulative request count reached 4,619 and cumulative failures reached 128. P95 increased to 52 seconds and P99 reached 60 seconds. Current RPS was 29.3.

**Stage 4 — Load Reduction**

The target user count was reduced from 300 to 30. Despite the reduction, cumulative failures increased to 198. P95 was still 35 seconds and P99 remained at 60 seconds.

**Stage 5 — Recovery Observation**

The application remained at 30 target users for five minutes. At the final manual snapshot, cumulative requests reached 10,580 and failures reached 418. P95 improved to 24 seconds, but P99 remained at 60 seconds.

The decrease in P95 suggests some improvement in the response-time distribution during the recovery period. However, the P99 remaining at 60 seconds indicates that a tail of requests continued to experience very long delays. Since these are cumulative snapshots, they do not isolate the response-time distribution of Stage 5 alone.

## 5. Final Locust Results

The final Locust CSV export is used as the authoritative source for the overall request statistics.

The export was collected while the test environment was being stopped. The final CSV totals are therefore slightly higher than the last manually recorded snapshot.

### 5.1. Aggregated Statistics

| Metric | Final Result |
|---|---:|
| Total Requests | 10,701 |
| Total Failures | 428 |
| Failure Rate | 4.00% |
| Requests Per Second | 13.07 |
| Failures Per Second | 0.523 |
| Median Response Time | 1,000 ms |
| Average Response Time | 5,384.12 ms |
| Minimum Response Time | 2.98 ms |
| Maximum Response Time | 60,066.36 ms |
| P95 | 23,000 ms |
| P98 | 53,000 ms |
| P99 | 60,000 ms |

### 5.2. Response-Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 1,000 ms |
| P66 | 6,500 ms |
| P75 | 6,800 ms |
| P80 | 6,900 ms |
| P90 | 7,400 ms |
| P95 | 23,000 ms |
| P98 | 53,000 ms |
| P99 | 60,000 ms |

The median is substantially lower than the average, P95, and P99. This indicates a skewed response-time distribution: many requests completed relatively quickly, while a smaller but important portion experienced long delays.

The P99 reaching 60 seconds suggests that the slowest portion of requests continued to reach the observed timeout range.

### 5.3. Snapshot and CSV Difference

| Metric | Last Manual Snapshot (Stage 5) | Final CSV | Difference |
|---|---:|---:|---:|
| Requests | 10,580 | 10,701 | +121 |
| Failures | 418 | 428 | +10 |

This difference is expected. Additional requests were processed between recording the final manual snapshot, exporting the CSV, and stopping the containers.

The final CSV is used for overall statistics. The manually recorded values remain useful for understanding how the test evolved across stages.

## 6. Failure Analysis

The failure export contains 52 failure rows, representing 428 total occurrences.

### 6.1. Failure Types

| Failure Type | Occurrences | Share of All Failures |
|---|---:|---:|
| HTTP 400 — JWT refresh request missing refresh token | 336 | 78.50% |
| HTTP 504 — Gateway Timeout | 92 | 21.50% |
| **Total** | **428** | **100%** |

The request statistics CSV reports 339 failures for `/auth/jwt/refresh/`. The failure export clarifies that 336 of those are HTTP 400 responses caused by a blank `refresh` field; the remaining three are included among the HTTP 504 occurrences.

### 6.2. JWT Refresh — HTTP 400

The most frequent failure was reported for:

```text
POST /auth/jwt/refresh/
```

Error:

```text
refresh jwt failed with status code 400
{'refresh': ['This field may not be blank.']}
```

There were 336 occurrences of this error. The request reached the application without a non-empty refresh token.

This should not be treated as evidence of a backend capacity failure. It points first to the Locust task flow or token handling: inspect how refresh tokens are obtained, stored, passed to the refresh endpoint, and handled when a request fails. The reason for the missing value still needs to be confirmed in the test code.

### 6.3. HTTP 504 Gateway Timeout

The remaining 92 failure occurrences were HTTP 504 responses returned by Nginx.

A 504 indicates that Nginx did not receive a timely response from its upstream. It identifies a timeout at the gateway boundary, but does not by itself identify whether the delay originated in Django request processing, worker availability, database waits, or another dependency.

These 92 failures are the more direct load-related failures in this export and deserve investigation separately from the JWT refresh test-data issue.

### 6.4. Failure Interpretation

The final overall failure ratio is 4.00%, but it combines two materially different categories:

- 336 HTTP 400 failures caused by an empty refresh-token field.
- 92 HTTP 504 gateway timeouts.

Therefore, the 4.00% overall failure ratio should not be interpreted as a 4.00% rate of capacity-related server failures. Excluding the 336 refresh-token 400s, the 504 count is 92 out of 10,701 total requests (approximately 0.86%). This is a useful diagnostic ratio, not a replacement for the official overall Locust failure rate.

## 7. Endpoint-Level Performance and Profiling Priorities

The endpoint statistics below come from the request CSV. Percentiles are endpoint-specific and can be affected by the full test window, including the spike and recovery phases.

### 7.1. Endpoints with the Most Recorded Failures

| Endpoint | Requests | Failures | Notes |
|---|---:|---:|---|
| `POST /auth/jwt/refresh/` | 628 | 339 | 336 HTTP 400 blank-token failures; remaining failures include timeouts |
| `GET /inventoryvs/warehouse/[id]` | 853 | 11 | Highest non-authentication endpoint failure count |
| `POST /auth/jwt/create/` | 917 | 9 | Also has the worst average and tail latency |
| `GET /stockentryvs/[id]` | 355 | 4 | Includes gateway timeouts |
| `GET /stockentryvs/` | 325 | 4 | Includes gateway timeouts |
| `GET /productvs/` | 233 | 4 | Elevated tail latency and gateway timeouts |
| `POST /suppliervs/create/invalid` | 147 | 4 | High P95 for a validation-path request |

### 7.2. Endpoints with the Worst Latency

| Endpoint | Requests | Failures | Average | P95 | P99 |
|---|---:|---:|---:|---:|---:|
| `POST /auth/jwt/create/` | 917 | 9 | 14,640 ms | 60,000 ms | 60,000 ms |
| `GET /stock_requstvs/[id]` | 58 | 2 | 7,388 ms | 48,000 ms | 60,000 ms |
| `DELETE /projectvs/delete` | 64 | 3 | 7,433 ms | 39,000 ms | 60,000 ms |
| `DELETE /warehouevs/delete` | 75 | 2 | 6,103 ms | 36,000 ms | 60,000 ms |
| `POST /suppliervs/create/invalid` | 147 | 4 | 6,149 ms | 28,000 ms | 60,000 ms |
| `DELETE /categoryvs/delete` | 86 | 1 | 5,674 ms | 27,000 ms | 60,000 ms |
| `POST /stock_requstvs/{id}/complete/invalid` | 94 | 2 | 7,793 ms | 26,000 ms | 60,000 ms |
| `GET /stock_requstvs/` | 46 | 1 | 7,489 ms | 26,000 ms | 60,000 ms |
| `POST /productvs/create/invalid` | 143 | 3 | 5,859 ms | 26,000 ms | 60,000 ms |
| `POST /suppliervs/create` | 149 | 3 | 5,547 ms | 25,000 ms | 60,000 ms |

### 7.3. Recommended Profiling Order

The following is a practical investigation order based on the combination of request volume, failures, average response time, and tail latency. It is not a claim that the endpoint itself is the root cause.

1. **`/auth/jwt/create/`** — Highest request volume among the worst-latency endpoints, 9 failures, average response time around 14.64 seconds, and P95/P99 at 60 seconds. Profile password verification, authentication backend work, database access, and any per-request queries.
2. **`/inventoryvs/warehouse/[id]`** — 853 requests and 11 failures. It has meaningful traffic and the highest failure count among non-authentication endpoints. Inspect query count, joins, serialization, and warehouse/inventory access patterns.
3. **`/stock_requstvs/[id]` and `/stock_requstvs/`** — Very high average and tail latency despite lower request volume. Inspect related-object loading, serializer behavior, and query patterns.
4. **Delete operations (`/projectvs/delete`, `/warehouevs/delete`, `/categoryvs/delete`)** — High P95 values and failures. Inspect cascades, signals, related-row deletion, transaction duration, and lock waits.
5. **Create and invalid-validation paths (`/suppliervs/create`, `/suppliervs/create/invalid`, `/productvs/create/invalid`, `/stock_requstvs/{id}/complete/invalid`)** — Several have P95 values between 25 and 28 seconds. Check whether validation paths perform unnecessary database work and whether test tasks create contention.
6. **`/productvs/`, `/stockentryvs/`, and `/stockentryvs/[id]`** — Repeated timeout occurrences and elevated response times justify profiling their query and serialization paths.

The JWT refresh 400 issue should be fixed in the Locust test flow separately. Do not spend application profiling effort treating a blank refresh-token payload as a server performance bottleneck.

### 7.4. Profiling Checklist

For each prioritized endpoint:

- Measure view execution time separately from total Nginx response time.
- Record SQL query count and cumulative query duration per request.
- Identify slow queries and missing indexes.
- Check for N+1 queries and unnecessary related-object loading.
- Inspect serializer and validation costs.
- Check transaction duration, lock waits, and database connection acquisition.
- Compare the same endpoint at low concurrency and during the spike.
- Where possible, correlate slow requests with Gunicorn worker activity and database metrics.

## 8. Host Resource Utilization

CPU and RAM values in this section were observed manually through Windows Task Manager.

| Stage | Users | Host CPU | Host RAM |
|---|---:|---:|---:|
| 1 | 30 | 19–46% | 60–61% |
| 2 | 300 | 35–66% | 60–61% |
| 3 | 300 | 38–64% | 60–62% |
| 4 | 30 | 19–54% | 60–62% |
| 5 | 30 | 16–40% | 60–62% |

Host CPU utilization increased during the 300-user stages but did not remain pinned at 100%. Host RAM stayed within a narrow observed range of 60–62%.

The WSL resource monitor reported:

- Linux memory total: approximately 5.7 GiB.
- Used memory in recorded samples: approximately 566 MiB to 1.1 GiB.
- Available memory remained approximately 2.8–3.9 GiB.
- Swap usage remained at 0.
- The recorded load average peaked at approximately 3.0.

These WSL figures describe the Linux environment and should not be confused with total physical RAM on the Windows host.

## 9. Docker Container Resource Utilization

The following statistics were calculated from the available Docker samples in the resource log.

| Container | Samples | Average CPU | Maximum CPU | Average Memory | Maximum Memory |
|---|---:|---:|---:|---:|---:|
| `dj-warelio` | 155 | 109.25% | 197.54% | 183.91 MiB | 187.20 MiB |
| `warelio-pubsub` | 157 | 26.80% | 159.74% | 157.87 MiB | 209.50 MiB |
| `warelio-db` | 156 | 16.18% | 56.15% | 49.38 MiB | 53.02 MiB |
| `nginx-dj-warelio` | 153 | 0.91% | 2.02% | 17.03 MiB | 19.78 MiB |
| `warelio-locust` | 151 | 4.22% | 29.14% | 84.84 MiB | 91.33 MiB |

**Note:** Docker CPU percentages are reported relative to CPU cores. Values above 100% can occur when a container uses more than one CPU core. These averages cover the resource-log sampling window, which includes some time before the test began; they are not pure per-stage measurements.

### 9.1. Backend Container — `dj-warelio`

The backend container had the highest average CPU utilization, approximately 109.25%, and peaked at approximately 197.54%.

Its maximum observed memory usage was approximately 187.20 MiB.

This is consistent with the backend doing substantially more CPU work than the other containers during the test. The peak above 100% indicates that the container used more than one CPU core at that sample. This is compatible with a multi-worker backend, but does not alone prove that both workers were continuously busy or that CPU was the only bottleneck.

The backend is the primary target for endpoint-level profiling and worker/concurrency investigation.

### 9.2. PubSub Container — `warelio-pubsub`

The PubSub container averaged approximately 26.80% CPU, with a peak of 159.74%. Maximum observed memory was approximately 209.50 MiB.

Its average CPU was lower than the previous no-explicit-worker test's recorded average, while its peak still indicates occasional bursts of activity. Investigate queue depth, consumer throughput, and message processing during the spike before concluding that PubSub is or is not a bottleneck.

### 9.3. PostgreSQL Container — `warelio-db`

PostgreSQL averaged approximately 16.18% CPU and peaked at 56.15%. Maximum observed memory was approximately 53.02 MiB.

These samples do not show sustained CPU saturation. However, low container CPU does not rule out slow SQL, lock waits, connection-pool waits, or query latency. Database profiling remains necessary for the slow endpoints.

### 9.4. Nginx Container — `nginx-dj-warelio`

Nginx CPU usage remained low: approximately 0.91% average and 2.02% maximum. Maximum observed memory was approximately 19.78 MiB.

The HTTP 504 responses are returned at the Nginx gateway boundary, but low Nginx CPU does not mean that the upstream application responded quickly. Nginx may be waiting for the backend.

### 9.5. Locust Container — `warelio-locust`

Locust averaged approximately 4.22% CPU and peaked at 29.14%. Maximum observed memory was approximately 91.33 MiB.

Based on these samples, the Locust container does not appear to be the dominant CPU consumer in this run.

## 10. Performance Analysis

### 10.1. Two Workers Improved the Overall Results, but Did Not Eliminate Tail Latency

The final CSV recorded 13.07 RPS, compared with 8.54 RPS in BL001. P95 decreased from 60 seconds to 23 seconds, and average response time decreased from approximately 11.0 seconds to 5.38 seconds.

These are substantial improvements. However, P99 remained at 60 seconds, and 92 HTTP 504 occurrences were still recorded.

### 10.2. Failures Have Two Different Causes

Most recorded failures were HTTP 400 responses from the JWT refresh task because the refresh field was blank. These are likely test-flow/token-handling failures and should be corrected in Locust.

The other 92 failures were HTTP 504 responses. These indicate requests that did not receive a timely upstream response and remain relevant to backend capacity and latency investigation.

### 10.3. Backend CPU Became the Main Visible Resource Consumer

The backend container averaged more than one CPU core's worth of utilization and peaked near two cores. PostgreSQL and Nginx did not show comparable CPU utilization.

This points to backend request processing as the first area to profile. It does not prove that the database is free of latency problems, because database waits and inefficient queries may occur without high database CPU.

### 10.4. Recovery Was Partial in the Snapshots

After reducing the target user count to 30, P95 improved from 52 seconds at the end of Stage 3 to 35 seconds at Stage 4 and 24 seconds at Stage 5. P99 remained at 60 seconds throughout those later snapshots.

This suggests partial improvement in the cumulative response-time distribution, but not a complete recovery of the slowest requests within the observed window. Since the values are cumulative, a separate interval-based measurement is needed to quantify recovery time accurately.

### 10.5. Memory Was Not an Obvious Limitation

Host RAM stayed around 60–62%, WSL reported several GiB available, and no swap use was observed. Container memory usage also remained comparatively modest.

Based on the available measurements, memory exhaustion is not the leading explanation for the observed timeouts.

## 11. Recommended Next Steps

1. **Fix the Locust JWT refresh flow.** Ensure the refresh token is populated and passed correctly. Re-run the test and verify that the 336 HTTP 400 errors disappear.
2. **Profile `/auth/jwt/create/`.** Its average response time and P95/P99 are the worst in the request export.
3. **Profile `/inventoryvs/warehouse/[id]`.** It has the highest failure count among non-authentication endpoints and significant request volume.
4. **Profile stock-request detail/list and delete endpoints.** Their average and tail latencies are high.
5. **Inspect SQL behavior.** Capture query count, cumulative query duration, slow queries, locks, and connection waits for the prioritized endpoints.
6. **Inspect Gunicorn worker behavior.** Confirm the actual process count and observe worker utilization, request handling, and worker timeouts during the spike.
7. **Inspect RabbitMQ/PubSub.** Capture queue depth, publish/consume rates, and processing delays during the same time window.
8. **Collect interval-based statistics.** Export Locust stats every 30 seconds or use stage-specific CSV snapshots so that the spike and recovery phases can be analyzed independently.
9. **Repeat the test after each meaningful change.** Keep user count, spawn rate, test duration, test data, and environment as consistent as possible.

## 12. Limitations

1. The test was performed in a local development environment using WSL2 and Docker, not on production infrastructure.
2. Two PyCharm instances and four Chrome tabs were open during the test.
3. The test was controlled manually through the Locust Web UI.
4. The manually recorded stage request and failure counts are cumulative snapshots, not per-stage totals.
5. The final CSV was exported shortly after the final manual snapshot; it contains 121 additional requests and 10 additional failures.
6. The failure export contains 336 JWT refresh HTTP 400 occurrences caused by a blank refresh field. These should be distinguished from load-related HTTP 504 errors.
7. The failure export records 92 HTTP 504 occurrences, but the available measurements do not identify their exact root cause.
8. Host CPU and RAM values were manually observed in Task Manager and are approximate ranges.
9. Docker resource averages cover the resource log's full sampling window, including startup/idle samples before the stated test start.
10. Resource monitoring provides periodic snapshots and does not independently identify the cause of application latency.
11. The test does not establish a definitive maximum user capacity or production capacity for the application.
12. The recovery observations are based on cumulative Locust statistics and cannot establish an exact recovery time.

## 13. Test Artifacts

| Artifact | Description |
|---|---|
| Locust Requests CSV | Per-endpoint request counts, failures, response times, and percentiles |
| Locust Failures CSV | Failure messages, endpoint names, occurrence counts, and timestamps |
| Resource Monitor Log | WSL system and Docker container resource samples |
| Locust Test Script | Workload definition and virtual user behavior; retain with this test run |
| `baseline_spiketest.md` | Previous spike test documentation (BL001) |

## 14. Conclusion

The BL002 spike test evaluated Warelio with two Gunicorn workers under the same five-stage workload used in the previous test.

The final Locust export recorded:

- **Total requests:** 10,701
- **Total failures:** 428
- **Overall failure rate:** 4.00%
- **Average throughput:** 13.07 RPS
- **Average response time:** 5.38 seconds
- **Median response time:** 1 second
- **P95 response time:** 23 seconds
- **P99 response time:** 60 seconds

Compared with BL001, throughput and most response-time metrics improved substantially. However, the P99 remained at 60 seconds and HTTP 504 errors were still present.

The total failure count also includes 336 JWT refresh HTTP 400 errors caused by an empty refresh-token field. This Locust flow issue should be corrected before interpreting the overall failure ratio as a measure of backend reliability under load.

The backend container was the largest CPU consumer in the resource samples. Endpoint profiling should begin with JWT creation, inventory-by-warehouse retrieval, stock-request endpoints, and slow delete/create paths.

Two Gunicorn workers improved the observed results, but this test does not establish that two workers are optimal or that the application has reached a sustainable capacity. Further controlled tests and endpoint profiling are required.
