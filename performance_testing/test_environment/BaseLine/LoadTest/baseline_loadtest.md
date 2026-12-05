# Baseline v1.0 – Initial Performance Test

## 1. Overview

This document records the initial performance test results of the Warelio backend application.

The purpose of this baseline is to establish an initial performance reference for future comparisons after application code changes, database optimizations, infrastructure modifications, or architectural improvements.

This test was conducted in a local Docker-based environment running inside WSL2.

### Test Summary

| Property | Value |
|---|---|
| Test ID | BL-001 |
| Test Version | v1.0 |
| Test Type | Load Test |
| Test Date | 2026-12-05 |
| Start Time | 13:13 |
| End Time | 15:13 |
| Duration | 2 hours |
| Target Users | 100 |
| Spawn Rate | 1 user/second |
| Total Requests | 144,627 |
| Reported Failures | 503 |
| Expected Business Responses | 503 |
| Unexpected Failures | 0 reported |

---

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

Both Locust and the backend services were running on the same physical machine.

### 2.3 Background Applications

The following applications were also running during the test:

- Two PyCharm instances.
- Google Chrome with four open tabs.
- Telegram Desktop.
- VPN client.

These applications shared the available host and WSL2 resources with the testing environment.

No resource isolation was configured for the load generator and backend containers.

---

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

Gunicorn was started using the following command:

```bash
#!/bin/bash

echo "Starting Gunicorn..."

exec gunicorn dj_warelio.wsgi:application -b 0.0.0.0:8001
```

No custom worker count or thread configuration was applied.

The default Gunicorn worker configuration was used.

### 3.3 Locust Configuration

| Property | Value |
|---|---|
| Locust Version | 2.47.0 |
| Python Version | 3.11.18 |
| Execution Mode | Standalone |
| Target Users | 100 |
| Spawn Rate | 1 user/second |
| Test Duration | 2 hours |

The target user count was reached progressively at a rate of one user per second.

### 3.4 Request Routing

Locust sent requests through Nginx:

```text
Locust
   |
   v
Nginx
   |
   v
Gunicorn
   |
   v
Django
   |
   +---- PostgreSQL
   |
   +---- RabbitMQ (when required)
```

The measured response times therefore represent the complete request path rather than Django in isolation.

---

## 4. Database Initial State

The database was initially empty.

Before starting the test, 100 records were inserted into each database table.

| Property | Value |
|---|---|
| Initial Database State | Empty |
| Pre-test Data Preparation | Database Seeding |
| Records per Table | 100 |
| Database | PostgreSQL 14 |

The test was therefore performed against a seeded database rather than an empty database.

No separate database resource monitoring was performed.

---

## 5. Test Results

### 5.1 Overall Statistics

The following statistics were extracted from the Locust aggregated CSV results.

| Metric | Result |
|---|---:|
| Total Requests | 144,627 |
| Failure Count | 503 |
| Average Response Time | 2,030.95 ms |
| Median Response Time | 1,600 ms |
| Minimum Response Time | 2.91 ms |
| Maximum Response Time | 22,473.35 ms |
| P50 | 1,600 ms |
| P90 | 3,700 ms |
| P95 | 4,400 ms |
| P98 | 6,900 ms |
| P99 | 7,700 ms |
| P99.9 | 17,000 ms |
| Requests per Second (Locust) | 19.84 |
| Failures per Second (Locust) | 0.069 |

### 5.2 Response Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 1.6 seconds |
| P66 | 2.5 seconds |
| P75 | 2.9 seconds |
| P80 | 3.1 seconds |
| P90 | 3.7 seconds |
| P95 | 4.4 seconds |
| P98 | 6.9 seconds |
| P99 | 7.7 seconds |
| P99.9 | 17 seconds |

The P95 value indicates that 95% of recorded requests completed within approximately 4.4 seconds.

The P99 value indicates that 99% of recorded requests completed within approximately 7.7 seconds.

### 5.3 Business Response Handling

All 503 failures reported by Locust were associated with one endpoint:

```text
POST /stock_requstvs/{id}/approve/
```

These responses returned HTTP 401.

The HTTP 401 response is considered an expected business outcome for this endpoint under the tested scenario.

However, the Locust test implementation did not explicitly classify HTTP 401 responses as successful responses during this run.

As a result:

- Locust recorded 503 failures.
- These responses were not unexpected application failures.
- No other unexpected failures were reported.

#### Corrected Business-Level Statistics

| Metric | Value |
|---|---:|
| Total Requests | 144,627 |
| Expected Business Responses (401) | 503 |
| Unexpected Failures | 0 |
| Expected Success Rate | 100% |

The expected success rate above represents the business-level classification, not the original Locust failure statistics.

The original CSV results remain unchanged.

The Locust test implementation was updated after this run to recognize the expected HTTP 401 response as a successful business outcome.

---

## 6. Resource Monitoring

No continuous resource monitoring was performed during this test.

Although an initial Docker resource snapshot was available before the test, CPU and memory consumption during the two-hour execution were not recorded.

Consequently, the following metrics are unavailable for this run:

- Average CPU utilization.
- Peak CPU utilization.
- Average memory consumption.
- Peak memory consumption.
- Per-container resource utilization during the test.

These measurements will be included in future test executions.

---

## 7. Initial Observations

The following observations can be made from this test execution:

1. A total of 144,627 requests were processed during the two-hour test.
2. Locust reported an average throughput of approximately 19.84 requests per second.
3. The overall average response time was approximately 2.03 seconds.
4. The P95 response time was 4.4 seconds.
5. The P99 response time was 7.7 seconds.
6. All reported failures were associated with the expected HTTP 401 response from a single endpoint.
7. No other unexpected failures were reported.
8. Locust and the backend shared the same physical machine and WSL2 resources.
9. Other desktop applications were running during the test.
10. No resource monitoring was available to determine whether CPU or memory contention affected the results.

### Important Limitations

This execution represents an initial local performance baseline.

The results should not be interpreted as the maximum capacity of the application or as production server capacity.

The following factors may influence the measurements:

- Shared resources between Locust and backend services.
- Background desktop applications.
- Lack of continuous CPU and memory monitoring.
- Local Docker networking.
- The relatively small initial database dataset.

---

## 8. Test Artifacts

The following artifacts should be stored alongside this document.

| File | Description |
|---|---|
| `README.md` | Baseline test documentation |
| `results.csv` | Original Locust request statistics |
| `failures.csv` | Original Locust failure details |
| `history.csv` | Test execution history |
| `screenshots/` | Locust UI screenshots and supporting evidence |

The original Locust CSV output must be preserved without modifying its reported failure counts.

Business-level interpretation should be documented separately from raw test results.

---

## 9. Future Baseline Comparisons

Future test executions should use the same configuration whenever possible to provide meaningful comparisons.

The following conditions should be kept consistent:

- Hardware and WSL2 resource configuration.
- Backend application version.
- Gunicorn configuration.
- Database initial state and seed data.
- Locust user count.
- Spawn rate.
- Test duration.
- Tested endpoints and task weights.

Future executions should additionally include:

- Continuous Docker resource monitoring.
- CPU and memory utilization.
- Peak resource consumption.
- Locust response-time statistics.
- Failure details.
- Database resource utilization when available.

Any change in the environment or test configuration should be documented before comparing results.

---

## 10. Baseline Status

| Property | Status |
|---|---|
| Initial Baseline Execution | Completed |
| Raw Request Statistics | Available |
| Business Failure Classification | Reviewed |
| Environment Documentation | Available |
| Resource Monitoring | Not Performed |
| Future Comparison Reference | Established |

**Baseline Reference:** BL-001

**Version:** v1.0

**Date:** 2026-12-05
