# Stress Test — Warelio Backend

**Test Date:** December 5, 2026  
**Test Duration:** Approximately 2 hours and 10 minutes  
**Test Period:** 18:35 – 20:45  
**Maximum Concurrent Users Tested:** 450  
**Test Tool:** Locust 2.47.0

---

## 1. Overview

This document describes the results of a stress test performed against the Warelio backend application.

The purpose of this test was to gradually increase the number of concurrent virtual users and observe how the application behaves under increasing load.

The test focused on:

- Response time changes as concurrency increases.
- Request throughput (Requests Per Second).
- Failure behavior under increasing load.
- CPU and memory utilization of the host environment.
- Resource utilization of individual Docker containers.
- Identifying potential performance bottlenecks.

The test was performed in seven consecutive stages, starting with 150 concurrent users and gradually increasing the load to 450 users.

## 2. Test Environment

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
| Docker Engine | Docker Engine |
| Python (Backend) | 3.10.22 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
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
Gunicorn
  |
  v
Django Application
  |
  +------ PostgreSQL
  |
  +------ RabbitMQ / PubSub
```

Both the backend application and Locust were running inside WSL2 and connected through a shared Docker network.

Gunicorn was started with the following command:

```bash
gunicorn dj_warelio.wsgi:application -b 0.0.0.0:8001
```

No custom Gunicorn worker or thread configuration was specified for this test.

### 2.4. Background Applications

The following applications were open during the test:

- Two PyCharm instances
- Google Chrome with four tabs

These applications were running alongside the test and should be considered when interpreting host-level resource utilization.

## 3. Test Configuration

### 3.1. Load Test Strategy

The test used a gradual increase in concurrent users across seven consecutive stages.

Each stage had a specified target user count, spawn rate, and execution duration.

| Stage | Target Users | Spawn Rate (users/sec) | Duration |
|---|---:|---:|---:|
| 1 | 150 | 2 | 20 min |
| 2 | 200 | 2 | 20 min |
| 3 | 250 | 3 | 15 min |
| 4 | 300 | 3 | 15 min |
| 5 | 350 | 3 | 20 min |
| 6 | 400 | 4 | 20 min |
| 7 | 450 | 4 | 20 min |

The test started with 150 concurrent users and reached a maximum of 450 concurrent users in the final stage.

### 3.2. Test Monitoring

Resource utilization was monitored throughout the test using a separate resource monitoring process.

The monitoring data included:

- Host CPU utilization
- Host memory utilization
- Linux system load average
- VM statistics
- Docker container CPU utilization
- Docker container memory utilization

Locust statistics were exported to CSV after the test.

## 4. Stage Results

The following table contains the recorded results for each stage.

**Important:** Request Count and Failure Count in this table are cumulative snapshots, not independent counts for each stage. Therefore, they must not be added together.

| Stage | Users | Requests (Cumulative) | Failures (Cumulative) | P95 Response Time | RPS |
|---|---:|---:|---:|---:|---:|
| 1 | 150 | 14,884 | 3 | 10,000 ms | 11.8 |
| 2 | 200 | 32,861 | 3 | 12,000 ms | 15.9 |
| 3 | 250 | 47,539 | 3 | 13,000 ms | 18.9 |
| 4 | 300 | 67,071 | 65 | 13,000 ms | 23.6 |
| 5 | 350 | 95,182 | 211 | 13,000 ms | 27.9 |
| 6 | 400 | 123,057 | 343 | 15,000 ms | 25.8 |
| 7 | 450 | 154,861 | 555 | 15,000 ms | 13.9 |

### 4.1. Stage Observations

- Request throughput increased as the number of concurrent users increased, reaching its highest recorded value at 350 users.
- The highest recorded throughput was 27.9 requests per second at 350 users.
- After reaching 350 users, throughput decreased despite increasing the number of concurrent users.
- P95 response time increased from 10 seconds at 150 users to 15 seconds at 400 users.
- The cumulative failure count started increasing noticeably at the 300-user stage.

These observations suggest that increasing concurrency beyond a certain point did not produce a corresponding increase in throughput.

## 5. Overall Locust Results

The following statistics were obtained from the final Locust CSV export.

### 5.1. Aggregated Statistics

| Metric | Result |
|---|---:|
| Total Requests | 155,650 |
| Total Failures | 559 |
| Requests Per Second | 19.985 |
| Failures Per Second | 0.0718 |
| Median Response Time | 12,000 ms |
| Average Response Time | 12,159.32 ms |
| Minimum Response Time | 520.63 ms |
| Maximum Response Time | 41,262.64 ms |
| P95 | 15,000 ms |
| P98 | 20,000 ms |
| P99 | 28,000 ms |
| P99.9 | 39,000 ms |

### 5.2. Response Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 12,000 ms |
| P66 | 13,000 ms |
| P75 | 14,000 ms |
| P80 | 14,000 ms |
| P90 | 15,000 ms |
| P95 | 15,000 ms |
| P98 | 20,000 ms |
| P99 | 28,000 ms |
| P99.9 | 39,000 ms |
| P99.99 | 41,000 ms |

The response time distribution indicates that the application experienced high response times across a substantial portion of requests.

For example:

- 50% of requests completed within approximately 12 seconds.
- 95% of requests completed within approximately 15 seconds.
- 99% of requests completed within approximately 28 seconds.

The difference between P95 and P99 also indicates that a smaller portion of requests experienced significantly longer response times.

## 6. Failure Analysis

The final Locust report recorded 559 failures.

The failures were distributed as follows:

| Endpoint | Failure Count |
|---|---:|
| `POST /stock_requstvs/{id}/approve/` | 558 |
| `POST /stock_requstvs/create` | 1 |
| Other Endpoints | 0 |
| **Total** | **559** |

### 6.1. Expected HTTP 401 Responses

The 558 failures associated with:

```http
POST /stock_requstvs/{id}/approve/
```

were expected HTTP 401 responses.

These responses were part of the application's expected business logic, but they had not been configured as successful responses in the Locust test script.

As a result, Locust incorrectly classified them as failures.

These 558 responses should therefore not be interpreted as application performance failures.

### 6.2. Remaining Failure

One failure was recorded for:

```http
POST /stock_requstvs/create
```

The cause of this individual failure has not been identified in the available test results.

Therefore, it is kept separate from the expected HTTP 401 responses.

**Failure interpretation:** The raw failure count is 559, but 558 of these are known expected responses. One failure remains unclassified.

## 7. Host Resource Utilization

Resource utilization was collected throughout the test using the resource monitoring log.

### 7.1. CPU Utilization

Task Manager observations during the stages:

| Stage | Users | CPU Utilization |
|---|---:|---:|
| 1 | 150 | 21–42% |
| 2 | 200 | 23–64% |
| 3 | 250 | 23–42% |
| 4 | 300 | 22–55% |
| 5 | 350 | 22–42% |
| 6 | 400 | 22–43% |
| 7 | 450 | 26–46% |

CPU utilization did not remain at a consistently high level across the test.

The WSL monitoring log also showed an average CPU idle percentage of approximately 78–81% across the stages.

This indicates that the overall WSL environment was not continuously using all available CPU capacity.

### 7.2. Memory Utilization

Task Manager observations:

| Stage | Users | RAM Utilization |
|---|---:|---:|
| 1 | 150 | 69–78% |
| 2 | 200 | 65–73% |
| 3 | 250 | 64–68% |
| 4 | 300 | 69–72% |
| 5 | 350 | 69–72% |
| 6 | 400 | 69–70% |
| 7 | 450 | 65–70% |

The WSL resource monitor reported approximately 5.7 GiB of available memory for the WSL environment.

During the test:

- Average WSL memory usage was approximately 1.1 GiB.
- Maximum observed usage was approximately 1.2 GiB.
- No swap usage was observed in the monitoring samples.

The WSL memory figures represent the Linux environment's memory usage and should not be confused with the total physical RAM installed on the Windows host.

## 8. Docker Container Resource Utilization

The resource monitoring log collected CPU and memory statistics for the application's Docker containers.

The following table summarizes approximate average CPU utilization across the seven stages.

Docker CPU percentages are reported relative to CPU cores. Values above 100% can occur when a container uses more than one CPU core.

| Container | Average CPU Utilization Across Stages | Approx. Maximum Memory |
|---|---:|---:|
| `dj-warelio` | 85–91% | 129.6 MiB |
| `warelio-pubsub` | 16–29% | 189.9 MiB |
| `warelio-db` | 10–16% | 50.8 MiB |
| `nginx-dj-warelio` | 0.7–1.3% | 21.3 MiB |
| `warelio-locust` | 3.3–5.9% | 104.2 MiB |

### 8.1. Backend Container

The `dj-warelio` container consistently showed the highest average CPU utilization.

Its average CPU utilization remained around 85–91% across the stages, with individual samples reaching approximately 98–99%.

Its memory usage remained relatively stable, with a maximum observed value of approximately 129.6 MiB.

This makes the backend application container an important area for further performance investigation.

### 8.2. PubSub Container

The `warelio-pubsub` container had a relatively low average CPU utilization, although occasional peaks exceeded 100%.

Its maximum observed memory usage was approximately 189.9 MiB.

### 8.3. PostgreSQL Container

The `warelio-db` container showed an average CPU utilization of approximately 10–16%.

Its observed memory usage remained around 50 MiB.

Based on these measurements alone, there is no clear indication of sustained CPU or memory saturation in the PostgreSQL container.

### 8.4. Nginx Container

The Nginx container had very low CPU utilization throughout the test.

Its maximum observed memory usage was approximately 21.3 MiB.

### 8.5. Locust Container

The Locust container's average CPU utilization increased gradually as the number of virtual users increased.

Its maximum observed memory usage was approximately 104.2 MiB.

## 9. Performance Analysis and Observations

The combined Locust and resource monitoring results reveal several important observations.

### 9.1. Throughput Does Not Scale Linearly With Concurrency

Increasing the number of users initially increased throughput.

However, after reaching 350 users, the recorded RPS decreased:

- 350 users: 27.9 RPS
- 400 users: 25.8 RPS
- 450 users: 13.9 RPS

This suggests that the application was no longer able to process requests at the same rate as concurrency increased.

### 9.2. Response Times Increased Under Higher Load

P95 response time increased as the test progressed:

- 150 users: 10 seconds
- 200 users: 12 seconds
- 250–350 users: 13 seconds
- 400–450 users: 15 seconds

The overall P99 response time reached 28 seconds, while the maximum recorded response time exceeded 41 seconds.

This indicates substantial latency under the tested load.

### 9.3. Backend CPU Utilization

The backend container consistently consumed a relatively high proportion of one CPU core.

At the same time, overall WSL CPU utilization remained below full capacity.

This suggests that the backend process may be an important contributor to the observed performance limitations.

However, CPU utilization alone is not sufficient to identify the exact bottleneck. Further investigation of request execution time, database queries, application-level concurrency, and Gunicorn configuration is needed.

### 9.4. Memory Utilization

No obvious memory saturation or swap activity was observed in the WSL monitoring data.

The Docker containers also maintained relatively stable memory usage during the test.

Based on the collected measurements, memory pressure does not appear to be the primary limitation in this test.

## 10. Limitations

The following limitations should be considered when interpreting the results:

1. The test was performed on a local development environment using WSL2 and Docker, not on production infrastructure.
2. Two PyCharm instances and four Chrome tabs were open during the test and contributed to background system activity.
3. The Gunicorn configuration used default settings without custom worker or thread tuning.
4. The test measured application behavior under the configured Locust workload; it does not represent every possible production traffic pattern.
5. The expected HTTP 401 responses were initially classified as failures by Locust. Future test runs should explicitly handle expected responses.
6. The individual failure recorded for `POST /stock_requstvs/create` has not yet been investigated.
7. Resource monitoring provides periodic CPU and memory snapshots. It does not independently identify the exact cause of application latency.
8. The results should not be interpreted as a definitive maximum user capacity or production capacity for the application.

## 11. Test Artifacts

The following files were collected during the test:

| Artifact | Description |
|---|---|
| Locust CSV export | Aggregated request statistics, response times, and failure counts |
| Resource Monitor Log | Host and Docker container resource utilization throughout the test |
| Locust Test Script | Workload definition and virtual user behavior |

## 12. Conclusion

The stress test was performed over approximately 2 hours and 10 minutes, with the number of concurrent virtual users gradually increasing from 150 to 450.

A total of 155,650 requests were recorded, with an average throughput of approximately 19.99 requests per second.

### 12.1. Observed Throughput and Concurrency

The application remained running throughout the test and continued processing requests up to the final stage of 450 concurrent virtual users.

However, the highest recorded throughput was **27.9 RPS at 350 concurrent users**.

Beyond this point, increasing concurrency did not improve throughput:

- **350 users:** 27.9 RPS
- **400 users:** 25.8 RPS
- **450 users:** 13.9 RPS

The noticeable throughput decline between 350 and 400 users, followed by a sharper drop at 450 users, suggests that the application was approaching or experiencing a performance bottleneck under the tested workload.

### 12.2. Response Time and Overall Performance

Despite achieving its highest throughput at 350 users, response times were already relatively high at this stage.

The overall test results showed:

- Median response time: 12 seconds
- P95 response time: 15 seconds
- P99 response time: 28 seconds
- Maximum response time: approximately 41.3 seconds

Therefore, the 350-user stage should be considered the point of **highest observed throughput in this test**, not necessarily a level of acceptable application performance.

### 12.3. Resource Utilization

Resource monitoring showed that the Django backend container consistently had the highest CPU utilization among the application containers.

In contrast, the overall WSL environment did not show sustained CPU saturation, and no obvious memory pressure was observed.

These findings make backend request processing and application-level concurrency important areas for further investigation. However, the collected metrics alone are not sufficient to identify the exact bottleneck.

### 12.4. Capacity Interpretation

Based on this test, the following conclusions can be drawn:

- **Maximum tested concurrency:** 450 virtual users. The application remained running and continued processing requests at this load, although performance had degraded considerably.
- **Highest observed throughput:** 27.9 RPS at 350 virtual users.
- **Beginning of noticeable throughput degradation:** Between 350 and 400 virtual users.
- **Confirmed sustainable capacity:** Not yet determined.

It is important to distinguish between the maximum number of users reached during a test and the number of users the application can serve while maintaining acceptable response times and error rates.

Since response times were already high at 350 users, this test does not establish 350 users as a recommended or sustainable operating capacity. Similarly, reaching 450 users does not mean the application can serve that many users with acceptable performance.

A separate steady-load test, using clearly defined acceptable response-time and error-rate thresholds, is required to determine the application's sustainable capacity.

### 12.5. Next Steps

The results provide a baseline for future performance optimization and comparison.

Recommended areas for further investigation include:

- Reviewing Django request execution and database query performance.
- Investigating application-level concurrency and Gunicorn worker configuration.
- Profiling slow endpoints to identify expensive operations.
- Repeating the test after optimization under the same environment and workload.
- Performing a steady-load test to determine sustainable capacity rather than relying only on the maximum concurrency reached.

