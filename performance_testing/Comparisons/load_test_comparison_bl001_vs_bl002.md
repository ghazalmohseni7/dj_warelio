# Baseline Comparison – BL-001 vs BL-002

## 1. Overview

This document compares the first two performance-test baselines of the Warelio backend application.

- **BL-001:** Initial baseline, executed on December 5, 2026.
- **BL-002:** Second baseline, executed on December 8, 2026, with Gunicorn configured to use two workers.

The primary objective is to examine the observed performance differences after changing the Gunicorn worker configuration.

Both executions were performed in a local Docker-based environment running inside WSL2. The results should be interpreted as measurements from this specific test environment, not as production capacity figures.

## 2. Test Configuration

| Property | BL-001 | BL-002 |
|---|---:|---:|
| Test date | 2026-12-05 | 2026-12-08 |
| Test type | Load Test | Load Test |
| Test duration | Not specified in this comparison source | 2 hours |
| Target users | Not specified in this comparison source | 100 |
| Spawn rate | Not specified in this comparison source | 1 user/second |
| Gunicorn workers | Default configuration | 2 |
| Execution environment | Local Docker / WSL2 | Local Docker / WSL2 |

The available BL-002 report identifies the Gunicorn worker-count change as the main configuration change being investigated. However, the detailed BL-001 configuration is not reproduced in full here. Therefore, this comparison does not assume that every other test condition was identical.

## 3. Overall Performance Results

| Metric | BL-001 | BL-002 | Observed change |
|---|---:|---:|---:|
| Total requests | 144,627 | 216,228 | +49.5% |
| Throughput (requests/sec) | 19.84 | 30.19 | +52.2% |
| Average response time | 2,030.95 ms | 284.67 ms | -86.0% |
| P50 | 1,600 ms | 170 ms | -89.4% |
| P95 | 4,400 ms | 890 ms | -79.8% |
| P99 | 7,700 ms | 1,200 ms | -84.4% |
| P99.9 | 17,000 ms | 1,900 ms | -88.8% |

*Percentage changes are calculated relative to BL-001. For response times, a negative change represents a reduction.*

### 3.1 Throughput

Throughput increased from **19.84 requests/sec** in BL-001 to **30.19 requests/sec** in BL-002.

This is an observed increase of approximately **52.2%**.

BL-002 also processed 216,228 requests, compared with 144,627 requests in BL-001. The higher total request count is consistent with the higher reported throughput, although total request count is also affected by the duration and execution conditions of a test.

### 3.2 Average Response Time

Average response time decreased from **2,030.95 ms** to **284.67 ms**, an observed reduction of approximately **86.0%**.

This is a substantial difference in the aggregated measurements. Average response time alone, however, does not describe the experience of slower requests, so percentile results should also be considered.

### 3.3 Response-Time Percentiles

The percentile measurements also improved in BL-002:

| Percentile | BL-001 | BL-002 | Reduction |
|---|---:|---:|---:|
| P50 | 1,600 ms | 170 ms | 89.4% |
| P95 | 4,400 ms | 890 ms | 79.8% |
| P99 | 7,700 ms | 1,200 ms | 84.4% |
| P99.9 | 17,000 ms | 1,900 ms | 88.8% |

For example:

- In BL-001, 95% of recorded requests completed within approximately 4.4 seconds.
- In BL-002, 95% of recorded requests completed within approximately 890 milliseconds.
- P99 decreased from approximately 7.7 seconds to 1.2 seconds.

These results indicate that the improvement was not limited to the average; the measured tail latencies also decreased.

## 4. Failure-Count Comparison: Important Limitation

| Metric | BL-001 | BL-002 |
|---|---:|---:|
| Locust-reported failures | 503 | 0 |
| Failure-classification behavior | Expected HTTP 401 responses were counted as failures | Expected HTTP 401 responses were explicitly handled as successful responses |

The 503 failures reported by BL-001 were identified as expected HTTP 401 business responses from the stock-request approval endpoint. In BL-002, the Locust test implementation was updated so that these expected responses were no longer counted as failures.

Therefore, **the failure counts from BL-001 and BL-002 are not directly comparable**.

The zero failures in BL-002 describe Locust's classification under the updated test implementation. They do not prove that every business operation completed with a successful state change, nor do they establish that the application had no errors.

For a valid comparison in future tests, the same failure-classification rules should be used across all test runs. If necessary, BL-001 can be re-evaluated using its raw output and the updated classification rules.

## 5. Resource-Utilization Observations

BL-002 included manual host-level observations from Windows Task Manager:

| Resource | BL-002 observation |
|---|---|
| CPU utilization | Approximately 22%–55% |
| CPU peak | Brief spike to 99% |
| RAM utilization | Approximately 42%–55% |

Continuous Docker container monitoring was not performed during BL-002. The available comparison data does not provide equivalent, continuous resource measurements for BL-001.

Consequently, this comparison cannot establish:

- How much additional CPU the second worker required.
- Whether memory consumption increased significantly.
- Which container or process caused the brief CPU peak.
- Whether the database, application server, or Locust load generator became a resource bottleneck.

Host-level observations must not be interpreted as individual container utilization.

## 6. Interpretation

The measurements show that BL-002 performed substantially better than BL-001 across the reported throughput and response-time metrics.

The observed differences include:

1. Approximately 52.2% higher reported throughput.
2. Approximately 86.0% lower average response time.
3. Approximately 79.8% lower P95 response time.
4. Approximately 84.4% lower P99 response time.
5. Approximately 88.8% lower P99.9 response time.

These results are consistent with the possibility that the two-worker Gunicorn configuration improved the application's ability to handle concurrent requests.

However, **the results do not isolate the effect of worker count with certainty**. The executions took place on different dates, and the available reports do not establish that all test conditions, background activity, resource availability, and test implementation details were identical.

In particular:

- BL-002 used an updated Locust failure-classification implementation.
- Both Locust and backend services shared the same physical machine.
- Background desktop applications also used host resources.
- BL-002 did not include continuous per-container resource monitoring.
- The detailed BL-001 configuration is not fully documented in the available BL-002 comparison data.

The correct conclusion is that BL-002 showed a substantial measured improvement after the Gunicorn configuration was changed to two workers. Further controlled tests are needed before attributing the entire improvement to that change.

## 7. Next Experiments

The following experiments are recommended:

### 7.1 Repeat the Two-Worker Test

Repeat BL-002 with the same test scenario and configuration to check whether its results are reproducible.

### 7.2 Test Four Gunicorn Workers

Run another test with four Gunicorn workers while keeping the other test conditions as consistent as possible.

Record:

- Total requests.
- Requests per second.
- Average response time.
- P50, P95, P99, and P99.9.
- Failure count, using the same classification rules.
- CPU and memory utilization.

### 7.3 Improve Resource Monitoring

Enable continuous Docker resource monitoring during future executions. Collect per-container CPU and memory measurements for at least:

- Django / Gunicorn.
- PostgreSQL.
- Nginx.
- RabbitMQ.
- Locust, if it runs in a container.

This will help identify whether the application server, database, or load generator is approaching a resource limit.

### 7.4 Investigate Slow Endpoints

The BL-002 report identified the following endpoints as candidates for further investigation:

| Priority | Endpoint | BL-002 average | BL-002 P95 | BL-002 P99 |
|---|---|---:|---:|---:|
| High | `POST /auth/jwt/create/` | 826.03 ms | 1,300 ms | 1,700 ms |
| Medium | `GET /stockentryvs/` | 269.18 ms | 870 ms | 1,200 ms |
| Medium | `POST /stock_requstvs/create` | 267.86 ms | 850 ms | 1,100 ms |
| Medium | `DELETE /productvs/delete` | 260.72 ms | 860 ms | 1,200 ms |

These are investigation candidates based on response-time measurements, not confirmed CPU, memory, or database bottlenecks.

The authentication endpoint should be investigated first because it had a substantially higher average response time than the overall application average.

The stock-entry list endpoint is also worth reviewing for ORM query efficiency, N+1 queries, pagination, and database indexing.

## 8. Conclusion

BL-002 recorded a substantial improvement over BL-001 in throughput, average response time, and response-time percentiles.

The results provide a useful indication that the two-worker Gunicorn configuration may handle the tested concurrent workload more effectively than the initial configuration.

Nevertheless, the comparison has limitations: the test runs were performed on different dates, the Locust failure-classification logic changed, and continuous container-level resource measurements were not available.

The next step is to repeat the two-worker test and run a four-worker test under controlled conditions, with consistent Locust scenarios and continuous resource monitoring. This will provide stronger evidence about the relationship between Gunicorn worker count, throughput, latency, and resource consumption.

---

## 9. References

- `baseline_01/load_test/baseline_loadtest.md` — Initial baseline report.
- `baseline_02/load_test/baseline_loadtest.md` — Second baseline report (BL-002).
- `environment/wsl_on_my_computer.md` — Local WSL2 and hardware environment documentation.

*Note: Adjust the reference paths if the final directory or filename structure differs.*
