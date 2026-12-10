# Spike Test Comparison — BL001 vs BL002

**Application:** Warelio Backend  
**BL001:** December 6, 2026 — Gunicorn default configuration (one synchronous worker by default)  
**BL002:** December 10, 2026 — Gunicorn configured with 2 workers  
**Test Tool:** Locust 2.47.0

---

## 1. Purpose

This document compares two spike tests performed against the Warelio backend.

The main configuration change between the runs was the Gunicorn worker count:

- **BL001:** No explicit worker count was configured. Gunicorn's default is one synchronous worker.
- **BL002:** Gunicorn was configured with two workers.

Both tests used the same five-stage spike-test shape, moving from 30 users to 300 users, sustaining the high load, and then reducing the target to 30 users.

The goal is to assess how the two-worker configuration affected throughput, response times, failures, resource utilization, and recovery behavior.

## 2. Test Configuration Comparison

| Item | BL001 — Previous Run | BL002 — Current Run |
|---|---|---|
| Test date | Dec 6, 2026 | Dec 10, 2026 |
| Gunicorn worker configuration | Default; no explicit worker count | 2 workers |
| Maximum target users | 300 | 300 |
| Stage 1 | 30 users, spawn 5/sec, 2 min | 30 users, spawn 5/sec, 2 min |
| Stage 2 | 300 users, spawn 30/sec, 1 min | 300 users, spawn 30/sec, 1 min |
| Stage 3 | 300 users, spawn 30/sec, 3 min | 300 users, spawn 30/sec, 3 min |
| Stage 4 | 30 users, spawn 50/sec, 1 min | 30 users, spawn 50/sec, 1 min |
| Stage 5 | 30 users, spawn 5/sec, 5 min | 30 users, spawn 5/sec, 5 min |
| Test duration | Approximately 12 min | Approximately 12 min |
| Host environment | Windows 10, WSL2, Docker | Windows 10, WSL2, Docker |

The two runs were performed on the same local development setup and used the same intended workload pattern. They were performed on different dates, so background activity, data state, and other uncontrolled differences may still affect the comparison.

## 3. Overall Locust Results

The final aggregated Locust CSV results are used for this comparison.

| Metric | BL001 — No Explicit Worker Count | BL002 — 2 Workers | Change |
|---|---:|---:|---:|
| Total Requests | 6,345 | 10,701 | +68.65% |
| Total Failures | 585 | 428 | -26.84% |
| Failure Rate | 9.22% | 4.00% | -56.62% |
| Average RPS | 8.54 | 13.07 | +53.05% |
| Median Response Time | 1,100 ms | 1,000 ms | -9.09% |
| Average Response Time | 11,000.62 ms | 5,384.12 ms | -51.06% |
| P95 | 60,000 ms | 23,000 ms | -61.67% |
| P99 | 60,000 ms | 60,000 ms | No change |
| Maximum Response Time | 60,090.89 ms | 60,066.36 ms | Approximately unchanged |

### 3.1. Throughput

BL002 processed 10,701 requests, compared with 6,345 in BL001. This is approximately 68.65% more requests over the test run.

Average throughput increased from 8.54 RPS to 13.07 RPS, an improvement of approximately 53.05%.

This is a clear improvement in the amount of work completed during the test. It is consistent with the backend being able to process more requests concurrently with two workers.

### 3.2. Response Times

The average response time decreased from approximately 11.0 seconds to 5.38 seconds, an improvement of approximately 51.06%.

P95 decreased from 60 seconds to 23 seconds, an improvement of approximately 61.67%.

The median changed only slightly, from 1.1 seconds to 1 second. This indicates that the largest benefit was not in the typical/median request, but in reducing the latency experienced by slower requests.

However, P99 remained at 60 seconds in both runs. The slowest portion of requests therefore continued to reach the observed timeout range.

### 3.3. Failures

The final failure count decreased from 585 to 428, a reduction of approximately 26.84%.

The overall failure rate decreased from 9.22% to 4.00%, a relative reduction of approximately 56.62%.

However, the failure categories must be considered before interpreting this as an equivalent reduction in server-side failures. BL002 recorded 336 HTTP 400 JWT refresh failures caused by a blank refresh-token field. Those are test-flow/token-handling errors, not evidence of backend overload. BL002 also recorded 92 HTTP 504 gateway timeouts.

The BL001 failure analysis reported that most failures were HTTP 504 responses, but its source document did not provide a complete per-status breakdown of all 585 failures. Therefore, a precise like-for-like comparison of HTTP 504 counts cannot be made from the available artifacts.

## 4. Stage-by-Stage Snapshot Comparison

The tables below compare the manually recorded cumulative snapshots. Request and failure counts are cumulative within each run; they are not per-stage counts.

### 4.1. BL001 — No Explicit Worker Count

| Stage | Users | Requests | Failures | P95 | P99 | RPS |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 30 | 887 | 0 | 5,600 ms | 12,000 ms | 8.8 |
| 2 | 300 | 1,150 | 0 | 29,000 ms | 49,000 ms | 2.4 |
| 3 | 300 | 3,203 | 457 | 60,000 ms | 60,000 ms | 23.8 |
| 4 | 30 | 3,803 | 481 | 60,000 ms | 60,000 ms | 8.0 |
| 5 | 30 | 6,248 | 581 | 60,000 ms | 60,000 ms | 4.0 |

### 4.2. BL002 — Two Workers

| Stage | Users | Requests | Failures | P95 | P99 | RPS |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 30 | 1,339 | 0 | 1,500 ms | 4,800 ms | 8.3 |
| 2 | 300 | 1,905 | 55 | 34,000 ms | 58,000 ms | 9.8 |
| 3 | 300 | 4,619 | 128 | 52,000 ms | 60,000 ms | 29.3 |
| 4 | 30 | 7,303 | 198 | 35,000 ms | 60,000 ms | 10.6 |
| 5 | 30 | 10,580 | 418 | 24,000 ms | 60,000 ms | 10.1 |

### 4.3. Stage Observations

**Stage 1 — Baseline (30 users)**

BL002 had a lower P95 (1.5 seconds vs 5.6 seconds) and lower P99 (4.8 seconds vs 12 seconds). Both runs recorded zero failures at this stage.

The snapshot RPS values were similar: 8.3 in BL002 and 8.8 in BL001. This suggests that the largest benefit of the second worker becomes more visible under higher concurrency rather than at this low-load snapshot.

**Stage 2 — Initial Spike (300 users)**

BL001's snapshot RPS dropped to 2.4, with P95 at 29 seconds and P99 at 49 seconds. BL002 recorded 9.8 RPS, with P95 at 34 seconds and P99 at 58 seconds.

BL002 completed requests at a higher snapshot rate, but its latency percentiles were slightly worse at this particular snapshot. Its cumulative failure count had also reached 55, while BL001 had recorded no failures yet.

This shows that the second worker improved throughput, but it did not prevent latency from increasing sharply during the initial jump to 300 users.

**Stage 3 — Sustained Spike (300 users)**

At the end of the sustained high-load stage, BL002 recorded 29.3 RPS compared with 23.8 RPS in BL001.

BL002 also had lower P95 (52 seconds vs 60 seconds). P99 was 60 seconds in both runs.

Cumulative failures were 128 in BL002 and 457 in BL001. This is a substantial difference in the observed cumulative counts, although BL002's failures include the JWT refresh 400 issue described earlier.

**Stage 4 — Load Reduction (30 users)**

After reducing the target user count to 30, BL002's P95 improved to 35 seconds, while BL001 remained at 60 seconds.

BL002 recorded 10.6 RPS compared with 8.0 RPS in BL001. P99 remained at 60 seconds in both runs.

**Stage 5 — Recovery Observation (30 users)**

At the end of the five-minute recovery observation, BL002's P95 had improved to 24 seconds, while BL001 remained at 60 seconds.

BL002 also maintained 10.1 RPS compared with 4.0 RPS in BL001. However, P99 remained at 60 seconds in both runs.

This is one of the clearest differences between the runs: BL002 showed better throughput and a much better P95 by the end of the recovery window. Nevertheless, the P99 indicates that some requests still experienced very long delays.

## 5. Resource Utilization Comparison

### 5.1. Host CPU and RAM

| Metric | BL001 | BL002 |
|---|---:|---:|
| CPU during Stage 1 | 21–38% | 19–46% |
| CPU during Stage 2 | 21–43% | 35–66% |
| CPU during Stage 3 | 21–35% | 38–64% |
| CPU during Stage 4 | 20–45% | 19–54% |
| CPU during Stage 5 | 18–35% | 16–40% |
| RAM observed | 67–72% | 60–62% |

Host CPU utilization was generally higher during the high-concurrency stages in BL002. This is expected when the backend can use more worker processes and perform more work in parallel.

The observed host RAM percentage was lower in BL002. Since the runs took place on different dates and Task Manager values are approximate snapshots, this should not be interpreted as proof that adding workers reduced the application's memory requirements.

### 5.2. Docker Container CPU Comparison

| Container | BL001 Average CPU | BL001 Maximum CPU | BL002 Average CPU | BL002 Maximum CPU |
|---|---:|---:|---:|---:|
| `dj-warelio` | 77.78% | 98.83% | 109.25% | 197.54% |
| `warelio-pubsub` | 35.61% | 189.58% | 26.80% | 159.74% |
| `warelio-db` | 10.88% | 36.20% | 16.18% | 56.15% |
| `nginx-dj-warelio` | 0.60% | 2.63% | 0.91% | 2.02% |
| `warelio-locust` | 2.99% | 11.87% | 4.22% | 29.14% |

**Important:** Docker CPU percentages are relative to CPU cores and can exceed 100%. The BL001 and BL002 averages were calculated from their respective resource-monitor logs. The sampling windows and exact sample coverage are not identical, so these values are directional rather than perfectly controlled measurements.

### 5.3. Backend CPU

The backend average CPU increased from 77.78% in BL001 to 109.25% in BL002, and its maximum increased from 98.83% to 197.54%.

This is an important observation. BL002 processed substantially more requests and used more backend CPU. The higher CPU consumption is not automatically a negative result: the application was completing more work and using additional parallel processing capacity.

At the same time, a peak near 198% indicates that the backend can consume close to two CPU cores at a sample. On a host with four physical cores and eight logical processors, this makes CPU scheduling and per-request CPU cost worth investigating.

### 5.4. PubSub CPU

The PubSub average CPU decreased from 35.61% to 26.80%, while its peak decreased from 189.58% to 159.74%.

This may indicate a different workload distribution between the runs, but it does not prove that the Gunicorn worker change directly reduced PubSub work. Queue depth and message-processing metrics would be needed to establish that relationship.

### 5.5. PostgreSQL CPU

PostgreSQL average CPU increased from 10.88% to 16.18%, and its maximum increased from 36.20% to 56.15%.

The database did more CPU work in BL002, which is plausible given the higher number of completed requests. The observed values do not show sustained CPU saturation, but query latency, lock waits, and connection acquisition still need to be checked.

### 5.6. Memory

BL001's reported maximum memory values were approximately 122.1 MiB for `dj-warelio`, 193.3 MiB for PubSub, 49.76 MiB for PostgreSQL, 18.16 MiB for Nginx, and 86.14 MiB for Locust.

BL002's resource log showed maximum values of approximately 187.20 MiB for `dj-warelio`, 209.50 MiB for PubSub, 53.02 MiB for PostgreSQL, 19.78 MiB for Nginx, and 91.33 MiB for Locust.

The backend container's memory usage increased with the two-worker configuration, as expected when running more worker processes. However, the measured maximum remained below 200 MiB in the collected samples. The test did not show evidence of host or WSL memory exhaustion.

## 6. What Improved and What Did Not?

### 6.1. Improvements Observed in BL002

- Average throughput increased by approximately 53%.
- Total completed requests increased by approximately 69%.
- Average response time decreased by approximately 51%.
- P95 decreased from 60 seconds to 23 seconds.
- Overall failure rate decreased from 9.22% to 4.00%.
- During the recovery snapshot, P95 improved to 24 seconds instead of remaining at 60 seconds.
- The backend handled more work while using more CPU, consistent with increased parallel request processing.

### 6.2. Problems That Remain

- P99 remained at 60 seconds in both runs.
- HTTP 504 failures still occurred in BL002.
- The initial spike to 300 users still caused a major increase in response time.
- The backend container reached approximately 197.54% CPU.
- Some endpoints still showed P95 values between 25 and 60 seconds.
- The JWT refresh task produced 336 HTTP 400 failures because the refresh field was blank; this must be fixed in the test script before drawing conclusions from the total failure rate.

## 7. Endpoint Profiling Priorities for BL002

The BL002 endpoint CSV shows that the remaining latency is not evenly distributed.

| Priority | Endpoint(s) | Evidence | Investigation Focus |
|---|---|---|---|
| High | `POST /auth/jwt/create/` | 917 requests, 9 failures, average 14.64 s, P95/P99 60 s | Password verification, authentication backend, database access, repeated queries |
| High | `GET /inventoryvs/warehouse/[id]` | 853 requests, 11 failures | Query count, joins, inventory filtering, serializer work |
| High | `GET /stock_requstvs/[id]`, `GET /stock_requstvs/` | Average 7.39 s for detail and 7.49 s for list; P95 48 s and 26 s | Related-object loading, N+1 queries, serializer and permission logic |
| High | `DELETE /projectvs/delete`, `DELETE /warehouevs/delete` | P95 39 s and 36 s; failures recorded | Cascades, signals, transactions, locks, related rows |
| Medium–High | Supplier/product create and invalid-validation endpoints | P95 approximately 25–28 s | Validation path database work, serializer validation, test-data contention |
| Medium–High | Product and stock-entry list/detail endpoints | Multiple 504s and P95 up to 19 s | Query plans, indexes, joins, serialization |

The JWT refresh endpoint should be handled separately: its dominant error is a blank refresh token in the Locust request, not a demonstrated Django performance issue.

## 8. Interpretation

The comparison strongly suggests that moving from Gunicorn's default single synchronous worker to two workers improved Warelio's ability to serve concurrent requests in this test.

The improvement is visible in throughput, average response time, P95, and the final recovery snapshot. The backend container also used more CPU, which is consistent with more work being processed in parallel.

However, the change did not eliminate the slowest requests. P99 remained at 60 seconds in both runs, and BL002 still produced 92 HTTP 504 failures. This suggests that adding workers relieved one concurrency limitation but did not remove all causes of long request times.

The next step should not be to keep increasing the worker count without measurement. The backend already reached nearly two CPU cores of utilization. More workers may increase CPU contention, memory consumption, and database connection demand without improving tail latency.

## 9. Recommended Next Steps

1. Fix the Locust JWT refresh task so that it always sends a valid refresh token, then repeat the spike test.
2. Profile `/auth/jwt/create/` and `/inventoryvs/warehouse/[id]` first.
3. Investigate slow stock-request and delete endpoints.
4. Capture SQL query counts, query durations, slow queries, locks, and active connections.
5. Monitor Gunicorn worker activity and confirm the actual number of live worker processes.
6. Capture RabbitMQ queue depth and consumer throughput during the spike.
7. Repeat the test with the same workload and compare P95/P99 and HTTP 504 counts.
8. Only after endpoint profiling, test another worker configuration as a separate controlled experiment.

## 10. Limitations

1. The tests were run on different dates, not simultaneously under a perfectly controlled environment.
2. The test environment is local WSL2/Docker development infrastructure, not production.
3. User count and spawn rate were changed manually through the Locust UI.
4. Stage snapshots are cumulative, not independent per-stage statistics.
5. BL002's final CSV was exported shortly after its last manual snapshot, adding 121 requests and 10 failures.
6. BL002 includes 336 JWT refresh HTTP 400 failures caused by a blank token field. These are not equivalent to backend overload failures.
7. BL001's source document reports that most failures were HTTP 504, but does not provide a complete status-code breakdown for all failures. Exact 504-to-504 comparison is therefore unavailable.
8. Resource-monitor sampling windows and coverage differ slightly between runs.
9. Docker CPU values can exceed 100% because they are expressed relative to CPU cores.
10. Neither test establishes a definitive sustainable capacity or production user limit.

## 11. Conclusion

Adding two Gunicorn workers produced a substantial improvement in the Warelio spike-test results.

Compared with BL001, BL002 achieved approximately 53% higher average throughput, 51% lower average response time, and 62% lower P95 latency. The overall failure ratio also decreased from 9.22% to 4.00%, although BL002's total includes 336 JWT refresh HTTP 400 failures caused by an empty token field.

The improvement was not complete: P99 remained at 60 seconds, and 92 HTTP 504 errors were still recorded. The backend container's CPU usage increased and reached nearly 198%, showing that the backend was using more processing capacity to handle the increased workload.

The two-worker configuration is therefore a clear improvement over the previous default configuration for this workload, but it should not yet be considered optimal. The next phase should focus on fixing the Locust refresh-token flow and profiling the slowest endpoints, especially JWT creation, inventory-by-warehouse retrieval, stock-request operations, and delete operations.
