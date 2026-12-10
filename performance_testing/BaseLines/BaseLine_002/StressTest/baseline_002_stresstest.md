# Stress Test Baseline — Warelio Backend (BL002)

**Baseline ID:** BL002  
**Test Date:** December 9, 2026  
**Test Period:** 19:30–22:10  
**Approximate Duration:** 2 hours and 40 minutes  
**Maximum Concurrent Users:** 500  
**Gunicorn Configuration:** 2 workers  
**Test Tool:** Locust 2.47.0

---

## 1. Overview

This document records the second stress-test baseline for the Warelio backend.

The test gradually increased the number of concurrent virtual users from 150 to 500 across eight consecutive 20-minute stages. Compared with BL001 (December 5, 2026), this run used two Gunicorn workers instead of the default Gunicorn worker configuration used in the previous baseline.

The objectives were to:

- Observe response-time behavior as concurrency increases.
- Measure request throughput (Requests Per Second).
- Observe application failures under increasing load.
- Monitor host CPU and memory utilization.
- Monitor CPU and memory utilization of individual Docker containers.
- Establish a comparable baseline for future performance optimization.

This is a local development-environment stress test. The results should not be interpreted as production capacity.

## 2. Test Environment

### 2.1. Host Machine

The host machine was the same development machine documented in BL001.

| Component | Specification |
|---|---|
| Operating System | Windows 10 Enterprise |
| CPU | Intel Core i7-6700HQ @ 2.60 GHz |
| Physical Cores | 4 |
| Logical Processors | 8 |
| Installed RAM | Approximately 12 GB |

### 2.2. Development and Runtime Environment

The runtime environment was based on the environment documented in BL001. The main configuration change for this run was the Gunicorn worker count.

| Component | Version / Configuration |
|---|---|
| WSL | WSL2 |
| Linux Distribution | Ubuntu 24.04.3 |
| Docker Engine | Docker Engine |
| Python (Backend) | 3.10.22 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
| Gunicorn Workers | 2 |
| PostgreSQL | 14.25 |
| RabbitMQ | 3.12.14 |
| Nginx | 1.31.10 |
| Locust | 2.47.0 |
| Python (Locust) | 3.11.18 |

> Version and environment details above are carried forward from BL001. The supplied artifacts for BL002 establish the two-worker configuration, but do not independently re-verify every software version.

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

The backend and Locust ran inside WSL2 and communicated through a shared Docker network.

### 2.4. Background Applications

As in the previous baseline, development applications were open during the test. The Windows Task Manager readings were manually observed during the run.

## 3. Test Configuration

### 3.1. Stress-Test Stages

The test increased the target user count every 20 minutes.

| Level | Start | End | Target Users | Spawn Rate (users/sec) |
|---|---:|---:|---:|---:|
| 1 | 19:30 | 19:50 | 150 | 2 |
| 2 | 19:50 | 20:10 | 200 | 2 |
| 3 | 20:10 | 20:30 | 250 | 3 |
| 4 | 20:30 | 20:50 | 300 | 3 |
| 5 | 20:50 | 21:10 | 350 | 3 |
| 6 | 21:10 | 21:30 | 400 | 4 |
| 7 | 21:30 | 21:50 | 450 | 4 |
| 8 | 21:50 | 22:10 | 500 | 5 |

### 3.2. Monitoring

Resource utilization was monitored using a separate process that periodically collected:

- WSL memory usage and available memory
- WSL swap usage
- Linux load average
- VM statistics
- Docker container CPU utilization
- Docker container memory utilization

Windows CPU and RAM utilization were also observed manually through Task Manager.

Locust statistics were exported to CSV after the test.

## 4. Stage Results

The following values are the snapshots recorded during the test.

**Important:** The request counts are cumulative Locust snapshots, not independent request counts for each level. They must not be added together to calculate the total number of requests.

| Level | Users | Requests (Cumulative Snapshot) | Failures (Cumulative Snapshot) | P95 | P99 | Reported RPS |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 150 | 29,773 | 0 | 3,700 ms | 6,600 ms | 32.2 |
| 2 | 200 | 66,131 | 0 | 4,300 ms | 6,900 ms | 35.0 |
| 3 | 250 | 103,280 | 0 | 6,000 ms | 7,400 ms | 36.8 |
| 4 | 300 | 141,605 | 0 | 6,800 ms | 8,100 ms | 38.2 |
| 5 | 350 | 183,391 | 0 | 7,400 ms | 8,800 ms | 38.9 |
| 6 | 400 | 229,198 | 0 | 7,900 ms | 9,400 ms | 40.8 |
| 7 | 450 | 274,484 | 0 | 8,900 ms | 11,000 ms | 41.9 |
| 8 | 500 | 324,442 | 0 | 9,000 ms | 11,000 ms | 43.2 |

The failure-rate field for Level 5 was left blank in the manually recorded notes. However, the final Locust CSV contains zero failures across the entire run.

### 4.1. Stage Observations

- The reported RPS increased at every stage, from 32.2 at 150 users to 43.2 at 500 users.
- P95 response time increased progressively as concurrency increased, from 3.7 seconds to 9 seconds.
- P99 increased from 6.6 seconds to 11 seconds.
- No failures were recorded in the final CSV export.
- Throughput continued to increase through the final tested level. This run therefore did not establish a point where throughput definitively decreased.

The stage RPS values are the values recorded at each stage. They should not be confused with the full-test average RPS calculated from the final CSV export.

## 5. Overall Locust Results

The following values are taken from the `Aggregated` row in the final Locust CSV export.

### 5.1. Aggregated Statistics

| Metric | Result |
|---|---:|
| Total Requests | 324,967 |
| Total Failures | 0 |
| Requests Per Second | 33.921 |
| Failures Per Second | 0 |
| Median Response Time | 6,800 ms |
| Average Response Time | 6,558.67 ms |
| Minimum Response Time | 42.66 ms |
| Maximum Response Time | 25,007.58 ms |
| Average Content Size | 4,679.16 bytes |
| P95 | 9,500 ms |
| P98 | 10,000 ms |
| P99 | 11,000 ms |
| P99.9 | 22,000 ms |
| P99.99 | 24,000 ms |

### 5.2. Response-Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 6,800 ms |
| P66 | 7,700 ms |
| P75 | 8,300 ms |
| P80 | 8,600 ms |
| P90 | 9,100 ms |
| P95 | 9,500 ms |
| P98 | 10,000 ms |
| P99 | 11,000 ms |
| P99.9 | 22,000 ms |
| P99.99 | 24,000 ms |
| P100 | 25,000 ms |

The distribution shows that 95% of requests completed within approximately 9.5 seconds and 99% completed within approximately 11 seconds. A smaller tail of requests took considerably longer, with the maximum reaching approximately 25 seconds.

### 5.3. Request-Count Reconciliation

The final manually recorded Level 8 snapshot contained 324,442 requests. The final CSV export contains 324,967 requests.

The difference is **525 requests** (approximately 0.16% of the CSV total). This is consistent with the test continuing to send and process requests while it was being stopped and the statistics were being exported.

For the final aggregated statistics in this document, the CSV export is treated as the authoritative final count:

- Final Level 8 manual snapshot: 324,442 requests
- Final CSV aggregate: 324,967 requests
- Difference: 525 requests

The CSV's aggregate RPS is 33.921. The 43.2 RPS recorded at Level 8 is the stage snapshot value and represents a different measurement scope; the two values are not contradictory.

## 6. Failure Analysis

The final Locust CSV recorded:

| Metric | Result |
|---|---:|
| Total Failures | 0 |
| Failure Rate | 0% |
| Failures Per Second | 0 |

No endpoint failures were recorded in the exported statistics.

This means that, for the workload and test conditions used in this run, Locust did not record failed requests.

## 7. Host Resource Utilization

### 7.1. Windows CPU and RAM

The following ranges were manually observed in Windows Task Manager during the test:

| Resource | Observed Range |
|---|---:|
| CPU Utilization | 38–78% |
| RAM Utilization | 44–58% |

These are manual observations rather than values calculated from the WSL resource-monitor log.

### 7.2. WSL Memory and Swap

The resource-monitor log contained 1,680 samples within the test window (approximately 19:30–22:10).

| Metric | Result |
|---|---:|
| Average WSL Memory Used | Approximately 1.07 GiB |
| Maximum WSL Memory Used | Approximately 1.20 GiB |
| Minimum WSL Memory Used | Approximately 637 MiB |
| Minimum Available Memory | Approximately 4.60 GiB |
| Swap Used | 0 bytes |

No swap usage was observed. Available WSL memory remained above approximately 4.6 GiB in the collected samples.

The WSL memory figures describe the Linux environment and should not be confused with total physical RAM utilization reported by Windows Task Manager.

### 7.3. Linux Load Average

The one-minute Linux load average reached a maximum observed value of approximately 5.7 during the test. Load average is not a direct CPU-utilization percentage and can also be affected by tasks waiting for I/O. It should therefore be interpreted alongside CPU and container metrics rather than on its own.

## 8. Docker Container Resource Utilization

The following statistics were calculated from the Docker samples collected during the active test window.

Docker CPU percentages are reported relative to CPU cores. A value above 100% means that a container used more than one CPU core.

| Container | Average CPU | Maximum CPU | Average Memory | Maximum Memory |
|---|---:|---:|---:|---:|
| `dj-warelio` | 177.81% | 196.69% | 197.3 MiB | 204.5 MiB |
| `warelio-pubsub` | 30.18% | 191.34% | 158.4 MiB | 210.9 MiB |
| `warelio-db` | 22.59% | 79.59% | 53.1 MiB | 58.4 MiB |
| `nginx-dj-warelio` | 1.87% | 4.21% | 19.8 MiB | 23.3 MiB |
| `warelio-locust` | 8.95% | 21.19% | 105.1 MiB | 129.0 MiB |

### 8.1. Django Backend Container

The `dj-warelio` container had the highest average CPU utilization.

- Average CPU utilization: approximately 177.8%.
- Maximum observed CPU utilization: approximately 196.7%.
- Maximum observed memory usage: approximately 204.5 MiB.

The average CPU usage corresponds to approximately 1.78 CPU cores. This is consistent with the backend being configured with two Gunicorn workers and indicates that the backend made substantial use of the available CPU capacity during the test.

The container's memory usage remained relatively stable compared with its CPU utilization.

### 8.2. PubSub Container

The `warelio-pubsub` container had an average CPU utilization of approximately 30.2%, with occasional peaks reaching 191.3%.

Its maximum observed memory usage was approximately 210.9 MiB.

The occasional CPU peaks are worth monitoring in future runs, although the average was considerably lower than the Django backend's average.

### 8.3. PostgreSQL Container

The `warelio-db` container had an average CPU utilization of approximately 22.6%, with a maximum observed value of 79.6%.

Its maximum observed memory usage was approximately 58.4 MiB.

The database consumed more CPU than in BL001, but the collected samples do not show sustained CPU saturation. Further query-level investigation would be needed to determine whether database operations contribute to the remaining response times.

### 8.4. Nginx Container

Nginx had low resource utilization:

- Average CPU utilization: approximately 1.87%.
- Maximum CPU utilization: approximately 4.21%.
- Maximum memory usage: approximately 23.3 MiB.

There is no indication in these measurements that Nginx was a major resource bottleneck.

### 8.5. Locust Container

The Locust container had an average CPU utilization of approximately 8.95%, with a maximum of 21.19%.

Its maximum observed memory usage was approximately 129 MiB.

Based on these measurements, Locust did not show high sustained CPU utilization during the test.

## 9. Performance Analysis and Observations

### 9.1. Throughput Under Increasing Concurrency

The stage snapshots showed increasing throughput as the user count increased:

- 150 users: 32.2 RPS
- 250 users: 36.8 RPS
- 350 users: 38.9 RPS
- 450 users: 41.9 RPS
- 500 users: 43.2 RPS

The final aggregate CSV throughput was 33.921 RPS across the entire test.

Unlike BL001, where throughput declined at higher concurrency, BL002 did not show a throughput decline in the recorded stage snapshots. The application continued to process requests at the highest tested concurrency of 500 users.

### 9.2. Response-Time Behavior

Response times increased as concurrency increased:

- P95 increased from 3.7 seconds at 150 users to 9 seconds at 500 users.
- P99 increased from 6.6 seconds to 11 seconds.

The overall CSV P95 was 9.5 seconds and P99 was 11 seconds.

Although the results are substantially better than BL001, response times still increase under higher concurrency. The application should not be considered to have unlimited capacity simply because it completed the test without recorded failures.

### 9.3. Backend CPU Utilization

The Django container averaged approximately 177.8% CPU utilization, or about 1.78 CPU cores.

This indicates that the backend was actively using the additional worker capacity. The high CPU usage makes application-level profiling, request execution analysis, and database-query investigation useful next steps.

However, container CPU measurements alone cannot identify the exact cause of the remaining latency.

### 9.4. Memory Utilization

No obvious memory saturation or swap activity was observed.

WSL maintained at least approximately 4.6 GiB of available memory during the monitored test window. Container memory usage also remained relatively stable.

Based on the collected measurements, memory pressure does not appear to be the primary limitation in this run.

## 10. Limitations

The following limitations should be considered:

1. The test was performed in a local WSL2 and Docker development environment, not on production infrastructure.
2. Windows CPU and RAM utilization were manually observed in Task Manager; they were not sampled continuously by the resource-monitor script.
3. The resource-monitor log contains periodic samples, not continuous profiling data.
4. The final manual request-count snapshot and final CSV count differ by 525 requests because requests continued while the test was being stopped and exported.
5. Stage RPS snapshots and the final CSV aggregate RPS represent different measurement scopes.
6. The test workload represents the configured Locust user behavior and does not represent every possible production traffic pattern.
7. The results do not identify the exact source of request latency.
8. The test reached 500 concurrent users, but this does not establish 500 users as a sustainable production capacity.
9. The previous baseline and this baseline had different durations and maximum user counts. Aggregate RPS and latency are more suitable for comparison than raw request totals.

## 11. Test Artifacts

| Artifact | Description |
|---|---|
| Locust CSV export | Per-endpoint and aggregated request statistics, response times, and failure counts |
| Resource Monitor Log | WSL memory, swap, load average, and Docker container resource samples |
| Manual stage notes | User count, spawn rate, stage timing, Task Manager observations, and stage-level Locust snapshots |

## 12. Conclusion

BL002 tested the Warelio backend with two Gunicorn workers, gradually increasing concurrency from 150 to 500 users over approximately 2 hours and 40 minutes.

The final Locust CSV reported:

- **Total requests:** 324,967
- **Total failures:** 0
- **Aggregate throughput:** 33.921 RPS
- **Median response time:** 6.8 seconds
- **P95 response time:** 9.5 seconds
- **P99 response time:** 11 seconds
- **Maximum response time:** approximately 25 seconds

The application continued processing requests through the final 500-user stage without recorded failures. Throughput snapshots increased throughout the test, although response times also increased with concurrency.

Resource monitoring showed that the Django backend container was the largest CPU consumer, averaging approximately 177.8% CPU utilization. No obvious memory saturation or swap activity was observed.

### 12.1. Capacity Interpretation

- **Maximum tested concurrency:** 500 virtual users.
- **Highest stage RPS snapshot:** 43.2 RPS at 500 users.
- **Aggregate RPS across the full run:** 33.921.
- **Recorded failures:** 0.
- **Confirmed sustainable capacity:** Not yet determined.

The 500-user result is the maximum concurrency tested, not a proven sustainable operating limit. A separate steady-load test with explicit latency and failure-rate acceptance criteria is required to establish sustainable capacity.

### 12.2. Next Steps

Recommended next steps include:

- Compare BL002 against BL001 using aggregate RPS and latency percentiles.
- Investigate the Django backend's CPU usage and profile the slowest request paths.
- Review database query performance and query counts for high-latency endpoints.
- Keep the Gunicorn worker configuration fixed during the next comparable optimization run.
- Repeat the same workload after each optimization to isolate the effect of each change.
- Run a steady-load test to identify a concurrency level that maintains acceptable response times and failure rates.


## 9.5. Endpoint-Level Performance Analysis

The endpoint-level statistics below are taken from the individual rows in the final Locust CSV. They describe the entire test run, not one specific user-count stage.

| Endpoint | Requests | Average (ms) | P95 (ms) | P99 (ms) | Maximum (ms) |
|---|---:|---:|---:|---:|---:|
| `POST /auth/jwt/create/` | 19,649 | 7,105 | 10,000 | 15,000 | 25,008 |
| `GET /inventoryvs/[id]` | 12,074 | 6,498 | 9,500 | 11,000 | 24,703 |
| `GET /inventoryvs/warehouse/[id]` | 24,317 | 6,536 | 9,500 | 11,000 | 24,694 |
| `GET /productvs/` | 7,336 | 6,571 | 9,500 | 12,000 | 24,214 |
| `GET /stock_requstvs/` | 1,803 | 6,688 | 9,500 | 12,000 | 21,856 |
| `GET /stock_requstvs/[id]` | 1,714 | 6,599 | 9,600 | 11,000 | 24,233 |
| `POST /stock_requstvs/{id}/approve/` | 2,910 | 6,603 | 9,500 | 10,000 | 24,117 |
| `POST /stock_requstvs/{id}/complete/invalid` | 2,945 | 6,639 | 9,500 | 10,000 | 24,007 |
| `GET /stockentryvs/` | 10,915 | 6,495 | 9,500 | 11,000 | 24,012 |

### Endpoints to investigate first

1. **`POST /auth/jwt/create/` — clearest latency outlier**
   - 19,649 requests, the highest average response time at approximately **7,105 ms**.
   - P95 = **10,000 ms**, P99 = **15,000 ms**, maximum = **25,008 ms**.
   - Its average is roughly 550 ms above the next-highest endpoint and is the strongest endpoint-level outlier in this run.
   - Investigate password hashing cost, authentication lookup queries, database indexes, serializer/authentication code, and whether token creation or other synchronous work is performed in the request path. Profile before changing implementation.

2. **Stock-request endpoints — monitor as a group**
   - `GET /stock_requstvs/`: average **6,688 ms**, P95 **9,500 ms**, P99 **12,000 ms**.
   - `GET /stock_requstvs/[id]`: average **6,599 ms**, P95 **9,600 ms**, P99 **11,000 ms**.
   - `POST /stock_requstvs/<built-in function id>/approve/`: average **6,603 ms**, P95 **9,500 ms**, P99 **10,000 ms**.
   - `POST /stock_requstvs/<built-in function id>/complete/invalid`: average **6,639 ms**, P95 **9,500 ms**, P99 **10,000 ms**.
   - The stock-request list and detail endpoints have relatively low request counts compared with common CRUD endpoints, so repeat them with representative data volumes and dedicated task weights. Review related-object loading, serializer nesting, permissions, and approval/completion business logic.

3. **Inventory warehouse listing — high traffic, not the worst latency**
   - `GET /inventoryvs/warehouse/[id]` handled **24,317 requests**, the highest request count of any endpoint.
   - Average = **6,536 ms**, P95 = **9,500 ms**, P99 = **11,000 ms**.
   - It is not the slowest endpoint by average or percentile, but because it receives the most traffic it can contribute substantially to total backend/database work. Inspect query count, filtering, pagination, indexes, and response payload size.

4. **Other high-volume reads**
   - `GET /inventoryvs/[id]`: 12,074 requests.
   - `GET /stockentryvs/`: 10,915 requests.
   - `GET /stockentryvs/[id]`: 10,859 requests.
   - Their average latencies are all around 6.5 seconds. They are worth profiling because of their traffic share, even though they are not clear outliers.

### Important interpretation

The latency gap between most endpoints is relatively small: many endpoints cluster around approximately 6.45–6.57 seconds average response time, with P95 generally around 9.4–9.6 seconds. This broad, fairly uniform slowdown suggests that the test may be exposing a shared bottleneck (for example, worker scheduling, database connection/query contention, or host/runtime overhead), rather than proving that every endpoint has an independent code-level problem.

The authentication-create endpoint is a more distinct outlier. The stock-request routes deserve targeted review because of their business logic and comparatively high tail values, while the inventory warehouse listing deserves attention due to its request volume.

**Do not conclude from this CSV alone that a specific SQL query or serializer is the cause.** The CSV reports endpoint timings, not internal Django, SQL, or Python profiling data. The next step is to profile these endpoints individually and capture query counts and query durations.

