# Baseline Comparison — BL001 vs BL002

**Project:** Warelio Backend  
**BL001:** December 5, 2026 — Default Gunicorn worker configuration  
**BL002:** December 9, 2026 — 2 Gunicorn workers

---

## 1. Purpose

This document compares the two Warelio backend stress-test baselines.

The main configuration difference is the Gunicorn worker count:

- **BL001:** Gunicorn was started without a custom worker configuration, using the default worker configuration.
- **BL002:** Gunicorn was configured with two workers.

The goal is to understand how the second configuration affected throughput, response times, failures, and resource utilization.

Both tests were performed on the same development machine and the same general WSL2/Docker application architecture. However, their durations and maximum user counts were different, so comparisons must account for those differences.

## 2. Test Configuration Comparison

| Setting | BL001 | BL002 |
|---|---:|---:|
| Test Date | Dec 5, 2026 | Dec 9, 2026 |
| Gunicorn Workers | Default configuration | 2 |
| Test Duration | ~2h 10m | ~2h 40m |
| Test Period | 18:35–20:45 | 19:30–22:10 |
| Number of Stages | 7 | 8 |
| Initial Users | 150 | 150 |
| Maximum Users | 450 | 500 |
| Locust Version | 2.47.0 | 2.47.0 |
| Host Machine | Same | Same |
| Runtime Architecture | WSL2 + Docker | WSL2 + Docker |

## 3. Overall Locust Results

The following values are taken from the final aggregated rows in the Locust CSV exports.

| Metric | BL001 | BL002 | Change |
|---|---:|---:|---:|
| Total Requests | 155,650 | 324,967 | +108.7% |
| Total Failures (raw) | 559 | 0 | Decreased to 0 |
| Aggregate RPS | 19.985 | 33.921 | +69.7% |
| Median Response Time | 12,000 ms | 6,800 ms | 43.3% lower |
| Average Response Time | 12,159.32 ms | 6,558.67 ms | 46.1% lower |
| Minimum Response Time | 520.63 ms | 42.66 ms | Lower |
| Maximum Response Time | 41,262.64 ms | 25,007.58 ms | 39.4% lower |
| P95 | 15,000 ms | 9,500 ms | 36.7% lower |
| P98 | 20,000 ms | 10,000 ms | 50.0% lower |
| P99 | 28,000 ms | 11,000 ms | 60.7% lower |
| P99.9 | 39,000 ms | 22,000 ms | 43.6% lower |

### 3.1. Throughput

Aggregate throughput increased from approximately 19.99 RPS in BL001 to 33.92 RPS in BL002.

This represents an increase of approximately **69.7%**.

The raw request count also increased by approximately 108.7%, but BL002 ran for about 30 minutes longer and reached a higher maximum user count. Therefore, raw request totals should not be used alone to measure the improvement.

### 3.2. Response Time

Response times improved across the main latency metrics.

- Median response time decreased from 12 seconds to 6.8 seconds.
- Average response time decreased from approximately 12.16 seconds to 6.56 seconds.
- P95 decreased from 15 seconds to 9.5 seconds.
- P99 decreased from 28 seconds to 11 seconds.

The largest relative improvement among these main percentiles was observed at P99, which decreased by approximately 60.7%.

This indicates that the long-response-time tail was substantially reduced in BL002.

### 3.3. Failure Comparison

BL001 recorded 559 raw failures. According to its failure analysis:

- 558 were expected HTTP 401 responses that Locust had classified as failures.
- 1 failure on `POST /stock_requstvs/create` remained unexplained.

BL002 recorded zero failures in its final CSV export.

Therefore, the comparison should distinguish between raw Locust failures and confirmed application errors. BL001 had one unclassified failure, while BL002 had no recorded failures.

## 4. Stage-Level Throughput and Concurrency

### 4.1. BL001

BL001 reached a maximum of 450 concurrent users.

| Users | Reported RPS | P95 |
|---:|---:|---:|
| 150 | 11.8 | 10,000 ms |
| 200 | 15.9 | 12,000 ms |
| 250 | 18.9 | 13,000 ms |
| 300 | 23.6 | 13,000 ms |
| 350 | 27.9 | 13,000 ms |
| 400 | 25.8 | 15,000 ms |
| 450 | 13.9 | 15,000 ms |

Throughput peaked at 350 users and then declined as concurrency increased. At 450 users, throughput had fallen to 13.9 RPS.

### 4.2. BL002

BL002 reached a maximum of 500 concurrent users.

| Users | Reported RPS | P95 |
|---:|---:|---:|
| 150 | 32.2 | 3,700 ms |
| 200 | 35.0 | 4,300 ms |
| 250 | 36.8 | 6,000 ms |
| 300 | 38.2 | 6,800 ms |
| 350 | 38.9 | 7,400 ms |
| 400 | 40.8 | 7,900 ms |
| 450 | 41.9 | 8,900 ms |
| 500 | 43.2 | 9,000 ms |

The reported stage RPS increased throughout BL002, including at the final 500-user stage. No throughput decline was observed in the recorded stage snapshots.

> Stage RPS values are stage snapshots. They are not the same metric as the full-run aggregate RPS in the CSV. For the overall comparison, use 19.985 RPS for BL001 and 33.921 RPS for BL002.

## 5. Resource Utilization Comparison

### 5.1. Host-Level CPU and RAM

| Resource | BL001 | BL002 |
|---|---:|---:|
| Windows CPU (manual Task Manager observations) | 21–64% across stages | 38–78% |
| Windows RAM (manual Task Manager observations) | 64–78% across stages | 44–58% |

These are manually observed ranges and are not continuous measurements. They should be treated as approximate observations rather than directly comparable sampled averages.

The WSL resource-monitor logs showed no swap usage in either test. BL002 maintained at least approximately 4.6 GiB of available WSL memory.

### 5.2. Docker Container CPU and Memory

| Container | BL001 Average CPU | BL002 Average CPU | BL001 Max Memory | BL002 Max Memory |
|---|---:|---:|---:|---:|
| `dj-warelio` | ~85–91% | 177.81% | 129.6 MiB | 204.5 MiB |
| `warelio-pubsub` | ~16–29% | 30.18% | 189.9 MiB | 210.9 MiB |
| `warelio-db` | ~10–16% | 22.59% | 50.8 MiB | 58.4 MiB |
| `nginx-dj-warelio` | ~0.7–1.3% | 1.87% | 21.3 MiB | 23.3 MiB |
| `warelio-locust` | ~3.3–5.9% | 8.95% | 104.2 MiB | 129.0 MiB |

BL001 values are approximate ranges reported in its baseline document. BL002 values are calculated from the resource-monitor samples collected during its active test window. The collection and averaging details are not guaranteed to be identical, so these figures should be interpreted as indicative rather than perfectly controlled measurements.

### 5.3. Django Backend CPU

The most noticeable resource change was in the Django backend container.

- BL001: approximately 85–91% average CPU utilization.
- BL002: approximately 177.81% average CPU utilization.

Docker CPU percentages are measured relative to CPU cores. Therefore, 177.81% represents approximately 1.78 CPU cores, not 177.81% of the entire host CPU.

This is consistent with the two-worker configuration allowing the backend to use more CPU processing capacity under concurrent load.

The higher CPU usage is not, by itself, a negative result. It occurred alongside higher aggregate throughput and lower response times. It does, however, show that the backend was using substantially more CPU resources to achieve the improved results.

### 5.4. Database and Other Containers

The PostgreSQL container's average CPU utilization was higher in BL002 than the approximate range reported for BL001. Its maximum memory usage also increased modestly.

The PubSub and Locust containers likewise showed higher average CPU utilization in BL002. Nginx remained a low-resource consumer in both runs.

These increases should be interpreted in the context of BL002 handling more concurrent users and a higher request throughput.

### 5.5. Memory Pressure

Neither baseline showed clear evidence of WSL swap usage.

In BL002, WSL memory usage peaked at approximately 1.2 GiB, with at least approximately 4.6 GiB available. The observed container memory usage also remained relatively stable.

The collected data does not suggest that memory pressure was the primary limitation in either run.

## 6. Main Findings

The comparison shows several important differences:

1. **Higher aggregate throughput:** BL002 achieved approximately 69.7% higher aggregate RPS.
2. **Lower response times:** Median, average, P95, and P99 response times all improved.
3. **Better tail latency:** P99 decreased from 28 seconds to 11 seconds.
4. **More concurrency tested:** BL002 reached 500 users, compared with 450 in BL001.
5. **No recorded failures in BL002:** The final CSV contained zero failures.
6. **Higher backend CPU usage:** The Django container used approximately 1.78 CPU cores on average in BL002.
7. **No obvious memory saturation:** WSL retained substantial available memory and did not use swap.

The results are consistent with the two-worker configuration improving the backend's ability to process concurrent requests. However, these two runs alone do not prove that the worker count was the only cause of the improvement. A controlled repeat with the same workload, timing, and environment would increase confidence in the comparison.

## 7. Interpretation and Limitations

The tests did not have identical durations or maximum concurrency:

- BL001 ran for approximately 2 hours and 10 minutes and reached 450 users.
- BL002 ran for approximately 2 hours and 40 minutes and reached 500 users.

For this reason:

- Aggregate RPS and response-time percentiles are more useful for comparison than raw request totals.
- Stage-level RPS values should be compared cautiously because they are snapshots.
- Host CPU and RAM values are manual observations, not continuous measurements.
- Container resource statistics are useful indicators but do not independently identify the cause of latency.
- The tests do not establish production capacity or a sustainable user limit.

The comparison also does not establish that two workers are the optimal Gunicorn configuration. Testing additional worker configurations under an identical workload would be needed to determine that.

## 8. Conclusion

BL002 showed a substantial improvement over BL001.

With two Gunicorn workers, the Warelio backend achieved approximately 33.92 aggregate RPS compared with 19.99 RPS in BL001, an increase of approximately 69.7%.

At the same time:

- Average response time decreased by approximately 46.1%.
- P95 decreased by approximately 36.7%.
- P99 decreased by approximately 60.7%.
- The maximum tested concurrency increased from 450 to 500 users.
- The final Locust CSV recorded zero failures.

The Django container's average CPU utilization increased to approximately 177.8%, indicating that the backend used more CPU capacity under the two-worker configuration. No obvious memory saturation or swap activity was observed.

**Overall, BL002 is a clearly stronger baseline than BL001 in terms of throughput and response-time behavior.** The next optimization steps should focus on profiling backend request execution and database interactions while keeping the workload and Gunicorn configuration controlled so that each change can be evaluated independently.

The maximum tested concurrency of 500 users should not be treated as confirmed sustainable capacity. A steady-load test with explicit response-time and failure-rate thresholds is still required.


## 9.1. Full Metric-by-Metric Assessment

This section separates metrics that demonstrate a meaningful improvement from metrics that need cautious interpretation.

| Metric | BL001 | BL002 | Assessment |
|---|---:|---:|---|
| Aggregate requests/s | 19.985 | 33.921 | **+69.7% throughput** |
| Median response time | 12,000 ms | 6,800 ms | **43.3% lower** |
| Average response time | 12,159.32 ms | 6,558.67 ms | **46.1% lower** |
| P95 | 15,000 ms | 9,500 ms | **36.7% lower** |
| P98 | 20,000 ms | 10,000 ms | **50.0% lower** |
| P99 | 28,000 ms | 11,000 ms | **60.7% lower** |
| P99.9 | 39,000 ms | 22,000 ms | **43.6% lower** |
| P99.99 | 41,000 ms | 24,000 ms | **41.5% lower** |
| Maximum response time | 41,262.64 ms | 25,007.58 ms | **39.4% lower** |
| Minimum response time | 520.63 ms | 42.66 ms | Lower, but not a reliable overall performance indicator |
| Raw request count | 155,650 | 324,967 | +108.8%, but test duration and maximum users differ |
| Raw Locust failures | 559 | 0 | BL002 recorded no failures; 558 BL001 failures were expected 401s |
| Failures/s | 0.0718 | 0 | Lower in BL002; BL001's value includes expected 401 responses |
| Maximum concurrent users tested | 450 | 500 | +11.1%, not proof of sustainable capacity |

### What the metrics say overall

The most convincing result is the combination of **69.7% higher aggregate throughput** and **36.7% lower P95 latency**, with the P99 improving by **60.7%**. In other words, BL002 processed requests faster overall and handled the slow tail substantially better, while also being tested at a higher maximum concurrency.

The P99 improvement is particularly notable: the 99th-percentile response time fell from 28 seconds to 11 seconds. P95 fell from 15 seconds to 9.5 seconds. These are meaningful improvements, although the remaining response times are still high in absolute terms and leave room for optimization.

The minimum response time fell from about 521 ms to about 43 ms, but minimum latency is determined by a single fastest request and is highly sensitive to caching, scheduling, and measurement variation. It should not be used as evidence of a 91.8% general performance improvement.

The raw request count more than doubled, but BL002 lasted about 30 minutes longer and reached 500 rather than 450 users. Therefore, the raw total is not a fair standalone comparison. Aggregate RPS is the more useful throughput measure here.

### Resource-use trade-off

BL002's Django container averaged approximately **177.81% Docker CPU**, equivalent to about **1.78 CPU cores**. BL001's documented estimate was approximately **85–91%**. This is a substantial increase in backend CPU use, but it occurred alongside higher throughput and lower latency. It is consistent with the two-worker configuration using more available CPU processing capacity.

The database container also used more CPU on average (BL001 approximately 10–16%; BL002 22.59%). This is worth tracking as backend throughput rises. However, neither the WSL memory observations nor swap data indicate obvious memory exhaustion in BL002: WSL memory peaked at about 1.2 GiB and swap remained unused. Nginx remained a low-CPU component.

The host-level CPU and RAM values are manual observations and should not be treated as precise sampled averages. Container metrics are also not perfectly apples-to-apples because BL001's values are approximate ranges while BL002's are calculated from its resource-monitor samples.

## 9.2. BL002 Endpoint Prioritization

The endpoint-level CSV for BL002 makes it possible to identify current slow endpoints. It does **not** allow a direct endpoint-by-endpoint improvement comparison against BL001 because the available BL001 baseline document does not contain its complete endpoint latency CSV.

| Endpoint | Requests in BL002 | Average (ms) | P95 (ms) | P99 (ms) | Why monitor it |
|---|---:|---:|---:|---:|---|
| `POST /auth/jwt/create/` | 19,649 | 7,105 | 10,000 | 15,000 | Highest average, P95, and P99 among endpoints; clear latency outlier |
| `GET /stock_requstvs/` | 1,803 | 6,688 | 9,500 | 12,000 | Highest average after auth; comparatively small sample |
| `POST /stock_requstvs/{id}/complete/invalid` | 2,945 | 6,639 | 9,500 | 10,000 | High average within stock-request workflow |
| `POST /stock_requstvs/{id}/approve/` | 2,910 | 6,603 | 9,500 | 10,000 | Business-logic endpoint; worth checking permissions and DB work |
| `GET /stock_requstvs/[id]` | 1,714 | 6,599 | 9,600 | 11,000 | Highest P95 outside auth among the listed routes |
| `GET /inventoryvs/warehouse/[id]` | 24,317 | 6,536 | 9,500 | 11,000 | Highest traffic volume; not the slowest, but potentially large aggregate cost |
| `GET /inventoryvs/[id]` | 12,074 | 6,498 | 9,500 | 11,000 | High traffic volume |
| `GET /stockentryvs/` | 10,915 | 6,495 | 9,500 | 11,000 | High traffic volume |

### Recommended investigation order

1. **Authentication creation:** profile password hashing, user lookup, indexes, serializer/authentication logic, and token generation.
2. **Stock-request workflow:** inspect list/detail/approve/complete paths, permissions, nested serializers, related-object access, and query counts.
3. **Inventory warehouse listing:** inspect SQL query plans, filtering, pagination, indexes, and response size because it has the highest request count.
4. **Stock-entry reads:** profile list/detail queries due to their substantial request volume.

Most other endpoints cluster around 6.45–6.57 seconds average response time. This suggests a shared load-related bottleneck may be affecting the application broadly; the CSV alone cannot attribute the latency to a specific SQL query or code path. Use Django profiling/APM or targeted query logging to establish the cause.

## 9.3. Overall Verdict

**BL002 is materially better than BL001 on the key throughput and latency metrics.** The strongest summary is:

- Aggregate throughput: **+69.7%**
- Average latency: **46.1% lower**
- P95 latency: **36.7% lower**
- P99 latency: **60.7% lower**
- Maximum tested concurrency: **+11.1%**
- BL002 recorded **zero Locust failures** in its final CSV.

This is a strong improvement in the measured test results, not proof that the application is production-ready or that two Gunicorn workers are definitively optimal. The next experiment should keep the same workload and duration while profiling the endpoints above. Then compare worker configurations and database behavior under identical conditions.
