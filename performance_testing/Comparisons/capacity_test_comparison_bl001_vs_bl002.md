# Capacity Test Comparison – BL-001 vs BL-002

## 1. Overview

This document compares the first two capacity-test runs of the Warelio backend application.

- **BL-001:** Initial capacity test, executed on December 5, 2026, using the initial Gunicorn configuration.
- **BL-002:** Second capacity test, executed on December 8, 2026, with Gunicorn configured to use two workers.

The main objective is to compare how the application behaved under gradually increasing concurrency and to examine the observed performance differences after changing the Gunicorn worker configuration.

Both tests were performed in a local Docker-based environment running inside WSL2. These results describe the behavior observed on this development machine under the tested Locust workload. They should not be interpreted as production capacity figures.

## 2. Test Configuration

| Property | BL-001 | BL-002 |
|---|---:|---:|
| Test date | 2026-12-05 | 2026-12-08 |
| Test type | Capacity Test | Capacity Test |
| Initial users | 100 | 100 |
| Maximum tested users | 250 | 250 |
| User increment | 25 | 25 |
| Spawn rate | 1 user/second | 1 user/second |
| Duration per level | 15 minutes | 15 minutes |
| Total planned duration | 1 hour 45 minutes | 1 hour 45 minutes |
| Gunicorn workers | Initial/default configuration | 2 |
| Execution environment | Local Docker / WSL2 | Local Docker / WSL2 |

The two tests used the same general capacity-test progression: starting at 100 users and increasing concurrency by 25 users until reaching 250 users.

The main configuration change investigated in BL-002 was the use of two Gunicorn workers. However, the test runs took place on different dates, and not every environmental or implementation detail can be confirmed as identical. The results therefore show an observed difference, not a perfectly isolated measurement of the worker-count change.

## 3. Overall Performance Results

The following table compares the final aggregated Locust CSV results from both runs.

| Metric | BL-001 | BL-002 | Observed change |
|---|---:|---:|---:|
| Total requests | 115,284 | 236,101 | +104.8% |
| Throughput (requests/sec) | 18.23 | 37.52 | +105.9% |
| Average response time | 6,551.30 ms | 1,685.82 ms | -74.3% |
| Median response time (P50) | 6,500 ms | 1,700 ms | -73.8% |
| P95 | 8,600 ms | 2,900 ms | -66.3% |
| P98 | 9,900 ms | 3,200 ms | -67.7% |
| P99 | 12,000 ms | 3,700 ms | -69.2% |
| P99.9 | 14,000 ms | 4,700 ms | -66.4% |

*Percentage changes are calculated relative to BL-001. For response times, a negative change represents a reduction.*

### 3.1 Throughput

Average throughput increased from **18.23 requests/sec** in BL-001 to approximately **37.52 requests/sec** in BL-002.

This represents an observed increase of approximately **105.9%**. In other words, the second run processed requests at slightly more than twice the average rate of the initial run.

The total number of recorded requests also increased from 115,284 to 236,101. This is consistent with the higher average throughput. Total request count is nevertheless affected by test duration and execution conditions, so throughput is the more useful metric for comparing processing rate.

### 3.2 Average Response Time

Average response time decreased from approximately **6.55 seconds** in BL-001 to **1.69 seconds** in BL-002.

This represents an observed reduction of approximately **74.3%**.

The decrease indicates that requests completed substantially faster on average in the second run. Average response time should not be considered alone, however, because it can hide slower requests in the tail of the response-time distribution.

### 3.3 Response-Time Percentiles

The percentile measurements also improved in BL-002:

| Percentile | BL-001 | BL-002 | Reduction |
|---|---:|---:|---:|
| P50 | 6,500 ms | 1,700 ms | 73.8% |
| P95 | 8,600 ms | 2,900 ms | 66.3% |
| P98 | 9,900 ms | 3,200 ms | 67.7% |
| P99 | 12,000 ms | 3,700 ms | 69.2% |
| P99.9 | 14,000 ms | 4,700 ms | 66.4% |

For example:

- In BL-001, 95% of recorded requests completed within approximately 8.6 seconds.
- In BL-002, 95% of recorded requests completed within approximately 2.9 seconds.
- P99 decreased from approximately 12 seconds to 3.7 seconds.

The improvement is therefore not limited to the average response time. The measured tail latencies also decreased substantially.

## 4. Failure-Count Comparison: Important Limitation

| Metric | BL-001 | BL-002 |
|---|---:|---:|
| Locust-reported failures | 336 | 0 |
| Expected HTTP 401 handling | Counted as failures | Explicitly handled as expected responses |

The failure counts from the two runs are **not directly comparable**, because the Locust response-classification logic changed between tests.

In BL-001:

- 335 failures were expected HTTP 401 responses from the stock-request approval endpoint.
- One additional failure was recorded for a response with HTTP 200 status; the reason for this classification was not confirmed.

In BL-002, expected HTTP 401 responses were handled explicitly and were no longer counted as failures by Locust.

Therefore, the zero failures reported in BL-002 describe Locust's classification under the updated test implementation. They do not prove that every business operation completed with the intended state change, or that the application had no errors.

For future comparisons, the same failure-classification rules should be used in every test run. Ideally, the BL-001 results should also be re-evaluated using the corrected classification logic if the required raw data is available.

## 5. Resource-Utilization Observations

The two runs did not use equivalent resource-monitoring methods, so resource utilization cannot be compared directly across BL-001 and BL-002.

### 5.1 BL-001

The initial capacity test included continuous Docker resource monitoring. Some notable observations were:

| Container | Average CPU | Maximum observed CPU |
|---|---:|---:|
| Django / Gunicorn (`dj-warelio`) | 87.20% | 99.18% |
| PubSub | 24.57% | Occasional peaks above 100% |

The backend container used a substantial amount of CPU during the initial test. This was observed alongside a throughput plateau between the higher concurrency levels.

### 5.2 BL-002

The second capacity test included continuous Docker resource monitoring as well as manual host-level observations from Windows Task Manager.

Selected Docker measurements during the test:

| Container | Average CPU | Maximum observed CPU | Average memory | Maximum observed memory |
|---|---:|---:|---:|---:|
| Django / Gunicorn (`dj-warelio`) | 166.93% | 193.56% | 152.50 MiB | 163.90 MiB |
| PostgreSQL (`warelio-db`) | 29.37% | 76.92% | 26.16 MiB | 31.02 MiB |
| Nginx (`nginx-dj-warelio`) | 2.15% | 4.84% | 12.22 MiB | 14.11 MiB |
| PubSub (`warelio-pubsub`) | 29.03% | 182.35% | 124.61 MiB | 176.50 MiB |
| Locust (`warelio-locust`) | 10.41% | 51.22% | 87.14 MiB | 101.00 MiB |

Docker CPU percentages are reported relative to a CPU core. Therefore, a value above 100% means that a container used more than one CPU core; it does not mean that the host CPU utilization exceeded 100%.

Manual Windows Task Manager observations during BL-002 were approximately:

- Host CPU utilization: 28%–75%.
- Host RAM utilization: 45%–61%.

These host-level observations were recorded manually and are approximate. They are not equivalent to the per-container Docker measurements.

### 5.3 Resource-Utilization Interpretation

The BL-002 backend container averaged approximately 166.93% CPU utilization, with a maximum observed sample of 193.56%. This indicates that the Django/Gunicorn container used substantial CPU resources during the second test.

The PubSub container also had occasional CPU peaks above 100%, although its average CPU utilization was approximately 29%.

PostgreSQL had a lower average CPU utilization than the backend container, while Nginx and Locust showed relatively low average CPU usage in the collected samples.

These measurements make backend request processing the highest-priority area for further profiling. They do not, by themselves, identify the exact cause of latency or prove that a particular component is the bottleneck.

The resource-monitoring data also should not be used to claim a direct CPU increase or decrease between the two tests without accounting for the different monitoring conditions and workload behavior.

## 6. Capacity Progression

Both tests increased the number of virtual users in steps of 25, from 100 to 250.

The manually recorded RPS snapshots show the following progression:

| Concurrent users | BL-001 RPS | BL-002 RPS |
|---:|---:|---:|
| 100 | 11.6 | 29.4 |
| 125 | Not available in the summarized comparison | 31.1 |
| 150 | 15.9 | 32.4 |
| 175 | 16.9 | 35.7 |
| 200 | 22.1 | 37.1 |
| 225 | 21.9 | 48.1 |
| 250 | 22.2 | 58.5 |

*BL-001 values are taken from the initial capacity-test report. BL-002 values are manual snapshots recorded at the end of each 15-minute stage. The BL-001 125-user snapshot is not available in the summarized source data.*

The two runs show different throughput behavior as concurrency increased.

In BL-001, throughput increased from 11.6 RPS at 100 users to approximately 22.1 RPS at 200 users. Increasing concurrency from 200 to 250 users produced almost no additional throughput: the final stage reached approximately 22.2 RPS.

In BL-002, the recorded current RPS increased across the stages and reached 58.5 RPS at 250 users.

The stage values are point-in-time observations, whereas the overall CSV throughput is an average over the complete test. They should not be substituted for one another.

## 7. Final CSV Versus Last Stage Snapshot

The final Locust CSV export for BL-002 contained:

- Total requests: 236,101
- Total failures: 0
- Average throughput: approximately 37.52 RPS

The last manually recorded stage snapshot contained:

- Cumulative requests: 233,794
- Cumulative failures: 0
- Current RPS: 58.5

The final CSV contains 2,307 more requests than the last manual snapshot. This difference is expected because additional requests can complete while the test is being stopped and the results are being exported.

The **58.5 RPS** value is the current RPS observed at the final stage, while **37.52 RPS** is the average throughput across the complete run. These values describe different time windows and are not contradictory.

For overall test statistics, the final CSV is used as the primary source. Manual stage snapshots are used to examine how throughput and resource utilization changed as concurrency increased.

## 8. Interpretation

The measurements show that BL-002 performed substantially better than BL-001 across the reported throughput and response-time metrics.

The observed differences include:

1. Approximately **105.9% higher average throughput**.
2. Approximately **74.3% lower average response time**.
3. Approximately **66.3% lower P95 response time**.
4. Approximately **69.2% lower P99 response time**.
5. More than twice as many requests processed in the final CSV.

These results are consistent with the possibility that the two-worker Gunicorn configuration improved the application's ability to handle concurrent requests.

However, the results do not isolate the effect of worker count with certainty. The tests were performed on different dates, and the available data does not establish that every condition was identical. The Locust failure-classification logic also changed between runs.

The resource measurements suggest that the backend container remained a major CPU consumer in BL-002. Consequently, adding workers should not automatically be assumed to be the only or final optimization needed.

The appropriate conclusion is that **BL-002 showed a substantial measured improvement after the Gunicorn configuration was changed to two workers**, while controlled repeat tests are still needed to attribute the entire improvement to that change.

## 9. Next Experiments

The following experiments are recommended.

### 9.1 Repeat the Two-Worker Capacity Test

Repeat BL-002 using the same Locust script, user progression, spawn rate, duration, and failure-classification rules.

This will help determine whether the observed results are reproducible.

### 9.2 Test a Different Worker Count

Run another capacity test with a different Gunicorn worker count, such as four workers, while keeping the rest of the setup as consistent as possible.

Record:

- Total requests.
- Average requests per second.
- Average response time.
- P50, P95, P98, P99, and P99.9.
- Failure count using the same classification rules.
- Per-container CPU and memory utilization.

The purpose is to understand whether additional workers improve throughput and latency, or whether CPU contention and other constraints limit further gains.

### 9.3 Profile the Backend and Slow Endpoints

The BL-002 endpoint results identify `POST /auth/jwt/create/` as a high-priority investigation candidate. Its average response time was approximately 2,158.79 ms, with P95 of 3,400 ms and P99 of 4,400 ms.

Other endpoints with relatively high tail latency included stock-request item operations, supplier updates, warehouse creation, and several product and category operations.

These are profiling candidates based on response-time measurements, not confirmed CPU or database bottlenecks.

Potential investigation areas include:

- Authentication and password-hashing cost.
- ORM query count and N+1 queries.
- Related-object fetching and serializer work.
- Database indexes and slow queries.
- Validation and transaction overhead.

### 9.4 Keep Resource Monitoring Consistent

Continue collecting per-container CPU and memory measurements during every run.

At minimum, monitor:

- Django / Gunicorn.
- PostgreSQL.
- Nginx.
- PubSub.
- Locust.

Use the same monitoring approach and sampling interval in future tests so that resource measurements can be compared more reliably.

## 10. Conclusion

The second capacity test, BL-002, showed a substantial improvement over the initial run, BL-001.

Average throughput increased from **18.23 RPS** to approximately **37.52 RPS**, while average response time decreased from approximately **6.55 seconds** to **1.69 seconds**. P95 decreased from **8.6 seconds** to **2.9 seconds**, and P99 decreased from **12 seconds** to **3.7 seconds**.

The second run also continued to show increasing current throughput as concurrency increased to 250 users, unlike the initial run, where throughput had nearly plateaued between 200 and 250 users.

These results suggest that the two-worker Gunicorn configuration handled the tested workload more effectively. However, the comparison does not prove that worker count alone caused the full improvement, and the zero failure count in BL-002 is not directly comparable with BL-001 because the Locust failure-classification logic changed.

The next step is to repeat the two-worker test and compare it with another worker configuration under consistent conditions. Backend profiling and continuous resource monitoring should continue alongside these tests.

The maximum tested concurrency in both runs was 250 virtual users. **The sustainable capacity of the application has not yet been determined.**

---

## 11. References

- `baseline_01/capacity_test/baseline_capacitytest.md` — Initial capacity-test report (BL-001).
- `baseline_02/capacity_test/capacity_test_2_workers.md` — Second capacity-test report (BL-002).
- `baseline_01/...` and `baseline_02/...` — Corresponding Locust CSV exports, Locust test scripts, and resource-monitoring logs.

*Note: Adjust the reference paths to match the final project directory structure.*
