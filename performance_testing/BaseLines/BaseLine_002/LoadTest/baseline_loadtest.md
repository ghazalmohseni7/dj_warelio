# Performance Test – BL-002

## 1. Overview

This document records the second performance test execution of the Warelio backend application.

The primary objective of this test was to evaluate the impact of increasing the Gunicorn worker count on application performance under concurrent requests.

The results are compared against the initial baseline (BL-001), established on December 5, 2026.

Both tests were conducted in the same local Docker-based environment running inside WSL2.

### Test Summary

| Property | Value |
|---|---|
| Test ID | BL-002 |
| Test Version | v1.1 |
| Test Type | Load Test |
| Test Date | 2026-12-08 |
| Duration | 2 hours |
| Target Users | 100 |
| Spawn Rate | 1 user/second |
| Gunicorn Workers | 2 |
| Total Requests | 216,228 |
| Reported Failures | 0 |
| Unexpected Failures | 0 |

## 2. Test Environment

The test was executed using the environment described in:

`../../test-environment/environment.md`

### 2.1 Hardware

| Component | Specification |
|---|---|
| Operating System | Windows 10 Enterprise |
| CPU | Intel Core i7-6700HQ @ 2.60 GHz |
| Physical Cores | 4 |
| Logical Processors | 8 |
| Physical RAM | Approximately 12 GB |

### 2.2 Execution Environment

| Component | Configuration |
|---|---|
| Linux Environment | Ubuntu 24.04.3 LTS (WSL2) |
| Containerization | Docker Engine |
| Backend Location | WSL2 |
| Locust Location | WSL2 |
| Network | Shared Docker Bridge Network |
| Request Entry Point | Nginx |
| Application Server | Gunicorn |

Both Locust and backend services were running on the same physical machine.

### 2.3 Background Applications

The following applications were also running during the test:

- Two PyCharm instances.
- Google Chrome with four open tabs.
- Telegram Desktop.
- VPN client.

These applications shared the available host and WSL2 resources with the testing environment.

No resource isolation was configured between the load generator and backend containers.

## 3. Application Configuration

### 3.1 Backend Stack

| Component | Version |
|---|---|
| Python (Backend) | 3.10.22 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
| PostgreSQL | 14.25 |
| RabbitMQ | 3.12.14 |
| Nginx | 1.31.10 |

### 3.2 Gunicorn Configuration

Unlike the initial baseline, the Gunicorn worker count was explicitly configured to use two workers.

The application server was started using:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

The purpose of this change was to evaluate whether additional worker processes could improve request handling and concurrency.

### 3.3 Locust Configuration

| Property | Value |
|---|---|
| Locust Version | 2.47.0 |
| Python Version | 3.11.18 |
| Execution Mode | Standalone |
| Target Users | 100 |
| Spawn Rate | 1 user/second |
| Test Duration | 2 hours |

### 3.4 Request Routing

Locust sent requests through Nginx:

```text
Locust
   |
   v
Nginx
   |
   v
Gunicorn (2 Workers)
   |
   v
Django
   |
   +---- PostgreSQL
   |
   +---- RabbitMQ (when required)
```

The measured response times represent the complete request path rather than Django in isolation.

## 4. Test Results

### 4.1 Overall Statistics

The following statistics were extracted from the Locust aggregated CSV results.

| Metric | Result |
|---|---:|
| Total Requests | 216,228 |
| Failure Count | 0 |
| Average Response Time | 284.67 ms |
| Median Response Time | 170 ms |
| Minimum Response Time | 2.76 ms |
| Maximum Response Time | 7,813.79 ms |
| P50 | 170 ms |
| P66 | 370 ms |
| P75 | 490 ms |
| P80 | 560 ms |
| P90 | 730 ms |
| P95 | 890 ms |
| P98 | 1,100 ms |
| P99 | 1,200 ms |
| P99.9 | 1,900 ms |
| Requests per Second (Locust) | 30.19 |
| Failures per Second (Locust) | 0 |

### 4.2 Response Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 170 ms |
| P66 | 370 ms |
| P75 | 490 ms |
| P80 | 560 ms |
| P90 | 730 ms |
| P95 | 890 ms |
| P98 | 1,100 ms |
| P99 | 1,200 ms |
| P99.9 | 1,900 ms |

The P95 value indicates that 95% of recorded requests completed within approximately 890 milliseconds.

The P99 value indicates that 99% of recorded requests completed within approximately 1.2 seconds.

### 4.3 Failure Handling

The Locust test implementation was updated after the initial baseline.

HTTP 401 responses from the stock request approval endpoint were explicitly classified as expected business responses and no longer counted as failures.

Results:

| Metric | Value |
|---|---:|
| Total Requests | 216,228 |
| Reported Failures | 0 |
| Expected HTTP 401 Responses | Handled as success |
| Unexpected Failures | 0 |

A zero failure count represents the Locust classification under the updated test implementation. It does not necessarily mean every business operation resulted in a successful state change.

The original CSV output is preserved without modification.

## 5. Resource Monitoring

Continuous Docker resource monitoring was not performed during this execution.

However, system resource utilization was observed manually using Windows Task Manager.

| Resource | Observed Utilization |
|---|---|
| CPU | Approximately 22%–55% |
| CPU Peak | Brief spike to 99% |
| RAM | Approximately 42%–55% |

These values represent host-level observations and should not be interpreted as individual Docker container resource consumption.

No continuous measurements were collected for:

- Per-container CPU utilization.
- Per-container memory consumption.
- Average CPU utilization throughout the test.
- Peak memory consumption.
- Database-specific resource utilization.

Future executions should include continuous Docker resource monitoring.

## 6. Comparison with Initial Baseline (BL-001)

The following comparison evaluates the performance changes after increasing the Gunicorn worker count.

| Metric | BL-001 | BL-002 |
|---|---:|---:|
| Gunicorn Workers | Default | 2 |
| Total Requests | 144,627 | 216,228 |
| Requests/sec | 19.84 | 30.19 |
| Average Response Time | 2,030.95 ms | 284.67 ms |
| P50 | 1,600 ms | 170 ms |
| P95 | 4,400 ms | 890 ms |
| P99 | 7,700 ms | 1,200 ms |
| P99.9 | 17,000 ms | 1,900 ms |
| Failure Count | 503* | 0 |

*The 503 failures reported by BL-001 were expected HTTP 401 business responses that had not been classified as successful by the original Locust implementation.

### 6.1 Performance Changes

Compared with BL-001:

- Total request count increased by approximately 49.5%.
- Throughput increased by approximately 52.2%.
- Average response time decreased by approximately 86%.
- P95 response time improved by approximately 4.94 times.
- P99 response time improved by approximately 6.42 times.
- P99.9 response time improved by approximately 8.95 times.

These results indicate a substantial improvement in measured application performance following the Gunicorn configuration change.

However, additional controlled experiments are required to isolate the impact of worker count from other environmental factors.

## 7. Endpoints Requiring Further Investigation

Although the overall application performance improved significantly, some endpoints still show relatively high response times compared with the rest of the application.

The following endpoints were identified from the BL-002 Locust statistics as candidates for further investigation.

### 7.1 Authentication Endpoint

**Endpoint:** `POST /auth/jwt/create/`

| Metric | Result |
|---|---:|
| Request Count | 11,268 |
| Average Response Time | 826.03 ms |
| P95 | 1,300 ms |
| P99 | 1,700 ms |
| P99.9 | 4,900 ms |
| Maximum | 7,813.79 ms |

This endpoint has the highest average response time among all tested endpoints.

Its average response time is significantly higher than the overall application average of approximately 285 ms.

Potential areas for investigation:

- Password hashing and verification overhead.
- Authentication-related database queries.
- User lookup and ORM query efficiency.
- Token generation overhead.
- Other synchronous operations performed during authentication.

This endpoint should be the first priority for further performance investigation.

### 7.2 Stock Entry List Endpoint

**Endpoint:** `GET /stockentryvs/`

| Metric | Result |
|---|---:|
| Request Count | 7,265 |
| Average Response Time | 269.18 ms |
| P95 | 870 ms |
| P99 | 1,200 ms |
| P99.9 | 1,900 ms |
| Maximum | 5,632.99 ms |

Although its average response time is relatively close to the overall application average, its P95 and P99 values indicate that some requests experience considerably higher latency.

Potential areas for investigation:

- QuerySet optimization.
- N+1 query problems.
- `select_related()` and `prefetch_related()` usage.
- Pagination and returned dataset size.
- Database indexing.
- Query execution time.

This endpoint is a good candidate for database and ORM optimization.

### 7.3 Additional Endpoints to Review

The following endpoints also showed relatively high response times in the test results.

| Endpoint | Average | P95 | P99 |
|---|---:|---:|---:|
| POST `/stock_requstvs/create/invalid` | 270.16 ms | 870 ms | 1,300 ms |
| POST `/stock_requstvs/create` | 267.86 ms | 850 ms | 1,100 ms |
| DELETE `/productvs/delete` | 260.72 ms | 860 ms | 1,200 ms |
| PATCH `/stock_requstvs_item/update` | 262.73 ms | 860 ms | 1,200 ms |
| GET `/projectvs/` | 266.10 ms | 820 ms | 1,100 ms |

These endpoints do not necessarily represent confirmed performance bottlenecks.

Their response-time distributions should be investigated further, especially where P99 or P99.9 values are considerably higher than their average response times.

The invalid stock request creation endpoint is part of the validation testing scenario; its optimization priority should depend on whether its processing cost is relevant to real application usage.

### 7.4 Investigation Priorities

| Priority | Endpoint | Reason |
|---|---|---|
| High | `POST /auth/jwt/create/` | Significantly higher average response time |
| Medium | `GET /stockentryvs/` | Higher tail latency and list-query optimization opportunities |
| Medium | `POST /stock_requstvs/create` | Relatively high tail latency |
| Medium | `DELETE /productvs/delete` | High P95 and P99 relative to its average |
| Low / Review | Other listed endpoints | Further investigation based on application usage and query profiling |

These priorities are preliminary and should be revised after profiling and additional measurements.

**Note:** Locust response-time statistics do not directly measure CPU or memory consumption per endpoint. The listed endpoints are identified based on latency, not resource utilization.

## 8. Observations

1. The application processed 216,228 requests during the two-hour test.
2. Average throughput increased to approximately 30.19 requests per second.
3. Average response time decreased to approximately 285 milliseconds.
4. P95 response time decreased from 4.4 seconds to 890 milliseconds.
5. P99 response time decreased from 7.7 seconds to 1.2 seconds.
6. No unexpected Locust failures were reported.
7. CPU utilization fluctuated between approximately 22% and 55%, with one brief spike to 99%.
8. Host RAM utilization fluctuated between approximately 42% and 55%.
9. Continuous per-container resource monitoring was unavailable.
10. The authentication endpoint remained noticeably slower than most other endpoints.
11. The stock entry list endpoint showed higher tail latency and should be reviewed for possible ORM and database optimization opportunities.

### Important Limitations

This execution represents a local performance test, not a production capacity benchmark.

The following factors may influence the measurements:

- Shared resources between Locust and backend services.
- Background desktop applications.
- Lack of continuous resource monitoring.
- Local Docker networking.
- Database initial state and dataset size.
- Potential differences in system conditions between executions.

## 9. Test Artifacts

| File | Description |
|---|---|
| `README.md` | BL-002 test documentation |
| `results.csv` | Original Locust request statistics |
| `failures.csv` | Original Locust failure details, if exported |
| `history.csv` | Test execution history, if exported |
| `screenshots/` | Locust UI screenshots and supporting evidence |

Original Locust output files must be preserved without modifying their recorded statistics.

## 10. Next Steps

The following experiments and optimizations are planned:

1. Evaluate Gunicorn with four workers under the same load-test configuration.
2. Monitor CPU and memory consumption of individual Docker containers.
3. Compare throughput and response-time percentiles across worker configurations.
4. Investigate the authentication endpoint's response time.
5. Profile the stock entry list endpoint and investigate potential ORM optimizations.
6. Review additional endpoints identified in Section 7.
7. Investigate slow database queries and potential indexing improvements.
8. Establish a more controlled and repeatable benchmarking environment.

All future experiments should document any changes to application configuration, infrastructure, database state, and test scenarios.

## 11. Test Status

| Property | Status |
|---|---|
| Test Execution | Completed |
| Raw Request Statistics | Available |
| Business Failure Classification | Updated |
| Performance Comparison | Completed |
| Endpoint Investigation Candidates | Identified |
| Manual Host Resource Observation | Available |
| Continuous Container Monitoring | Not Performed |
| Future Worker Comparison | Planned |
| Endpoint Optimization | Pending |

**Test Reference:** Baseline_002

**Version:** v1.1

**Date:** 2026-12-08

**Previous Baseline:** Baseline_001