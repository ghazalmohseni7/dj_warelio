# Spike Test — Warelio Backend

**Test Date:** December 6, 2026  
**Test Period:** 14:26 – 14:38  
**Test Duration:** Approximately 12 minutes  
**Maximum Concurrent Users:** 300  
**Test Tool:** Locust 2.47.0

---

## 1. Overview

This document describes the results of a spike test performed against the Warelio backend application.

The purpose of this test was to observe how the application behaves when the number of concurrent virtual users increases sharply and then decreases.

Unlike a gradual load test, a spike test introduces a sudden increase in traffic to evaluate the application's behavior under abrupt load changes.

The test focused on:

- Response time changes during sudden increases in concurrency.
- Request throughput (Requests Per Second).
- Failure behavior under high concurrency.
- Application behavior after the load was reduced.
- CPU and memory utilization of the host environment.
- Resource utilization of individual Docker containers.
- The application's ability to recover after a traffic spike.

## 2. Test Environment

The test was performed using the same local development environment and Docker-based deployment used for the previous Warelio performance tests.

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

Gunicorn was started using:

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

### 3.1. Spike Test Strategy

The test consisted of five consecutive stages.

The number of virtual users was first increased sharply from 30 to 300. The high load was then maintained before reducing the number of users to observe the application's behavior during the recovery period.

| Stage | Description | Target Users | Spawn Rate (users/sec) | Duration |
|---|---|---:|---:|---:|
| 1 | Baseline | 30 | 5 | 2 min |
| 2 | Initial Spike | 300 | 30 | 1 min |
| 3 | Sustained Spike | 300 | 30 | 3 min |
| 4 | Load Reduction | 30 | 50 | 1 min |
| 5 | Recovery Observation | 30 | 5 | 5 min |

The test was controlled manually through the Locust Web UI. User count and spawn rate were changed at each stage.

### 3.2. Test Monitoring

Resource utilization was monitored using a separate resource monitoring process.

The collected monitoring data included:

- Host CPU utilization
- Host memory utilization
- Linux system memory usage
- Linux system load average
- VM statistics
- Docker container CPU utilization
- Docker container memory utilization

Locust request statistics were exported to CSV after the test.

## 4. Stage Results

The following table contains the statistics recorded manually at the end of each stage.

**Important:** Request Count and Failure Count are cumulative snapshots from Locust, not independent counts for each stage. Therefore, these values must not be added together or interpreted as individual stage totals.

| Stage | Time | Users | Requests (Cumulative) | Failures (Cumulative) | P95 | P99 | Current RPS |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | 14:26–14:28 | 30 | 887 | 0 | 5,600 ms | 12,000 ms | 8.8 |
| 2 | 14:28–14:29 | 300 | 1,150 | 0 | 29,000 ms | 49,000 ms | 2.4 |
| 3 | 14:29–14:32 | 300 | 3,203 | 457 | 60,000 ms | 60,000 ms | 23.8 |
| 4 | 14:32–14:33 | 30 | 3,803 | 481 | 60,000 ms | 60,000 ms | 8.0 |
| 5 | 14:33–14:38 | 30 | 6,248 | 581 | 60,000 ms | 60,000 ms | 4.0 |

### 4.1. Stage Observations

**Stage 1 — Baseline**

At 30 concurrent users, no failures were recorded.

The recorded P95 was 5.6 seconds, and the P99 was 12 seconds.

**Stage 2 — Initial Spike**

The target concurrency was increased from 30 to 300 users, with a spawn rate of 30 users per second.

Response times increased significantly:

- P95 reached 29 seconds.
- P99 reached 49 seconds.
- Current RPS dropped to approximately 2.4.

No failures had been recorded in the cumulative statistics at the end of this stage.

**Stage 3 — Sustained Spike**

The application remained under a load of 300 concurrent users for another three minutes.

During this stage, failures began to appear and accumulated rapidly.

At the end of the stage:

- Cumulative failures: 457
- P95: 60 seconds
- P99: 60 seconds

Most observed failures were HTTP 504 Gateway Timeout responses.

One additional failure was reported by Locust for the JWT refresh request:

```text
CatchResponseError(
    "refresh jwt failed with status code 400 /
    {'refresh': ['This field may not be blank.']}"
)
```

The reason this response was classified as a failure despite the existing handling logic has not yet been confirmed.

**Stage 4 — Load Reduction**

The target user count was reduced from 300 to 30.

However, the cumulative failure count continued to increase, reaching 481.

The P95 and P99 remained at 60 seconds.

**Stage 5 — Recovery Observation**

The application remained at 30 target users for five minutes.

At the end of this stage:

- Cumulative requests: 6,248
- Cumulative failures: 581
- P95: 60 seconds
- P99: 60 seconds

The response-time percentiles remained high, and failures continued to accumulate during the recovery observation period.

This suggests that reducing the number of virtual users did not immediately restore the application's previous response-time behavior.

However, because the statistics are cumulative, the exact response-time distribution and failure rate of the recovery stage cannot be isolated from these snapshots alone.

## 5. Final Locust Results

The following statistics were obtained from the final Locust CSV export.

The final export was collected shortly after the end of the fifth stage while the test environment was being stopped. Consequently, its totals are slightly higher than the last manually recorded snapshot.

### 5.1. Aggregated Statistics

| Metric | Final Result |
|---|---:|
| Total Requests | 6,345 |
| Total Failures | 585 |
| Failure Rate | 9.22% |
| Requests Per Second | 8.54 |
| Failures Per Second | 0.787 |
| Median Response Time | 1,100 ms |
| Average Response Time | 11,000.62 ms |
| Minimum Response Time | 2.93 ms |
| Maximum Response Time | 60,090.89 ms |
| P95 | 60,000 ms |
| P98 | 60,000 ms |
| P99 | 60,000 ms |

### 5.2. Response Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 1,100 ms |
| P66 | 10,000 ms |
| P75 | 11,000 ms |
| P80 | 12,000 ms |
| P90 | 49,000 ms |
| P95 | 60,000 ms |
| P98 | 60,000 ms |
| P99 | 60,000 ms |

The response-time distribution indicates a significant difference between the median and higher percentiles.

Although 50% of requests completed within approximately 1.1 seconds, the upper percentiles reached 60 seconds.

This means that a substantial portion of requests experienced very long response times.

The maximum response time was approximately 60.09 seconds, suggesting that some requests reached or exceeded the application's observed timeout range.

### 5.3. Interpretation of the Final Results

The final failure rate was approximately 9.22%.

The final CSV recorded 6,345 requests and 585 failures, compared with 6,248 requests and 581 failures in the last manually recorded snapshot.

The difference is explained by the short interval between the last manual observation and the final CSV export.

For overall statistics, the final CSV export is used as the authoritative source.

## 6. Failure Analysis

The final Locust CSV recorded 585 failures across the tested endpoints.

The failures were observed mainly during the high-concurrency stages.

### 6.1. HTTP 504 Gateway Timeout

Most of the failures observed during the sustained spike stage were HTTP 504 Gateway Timeout responses.

These responses indicate that requests did not receive a successful response from the upstream application within the configured gateway timeout period.

The available test results do not identify the exact underlying cause of these timeouts.

Further investigation is required to determine whether they are related to application request processing, application-level concurrency, upstream request handling, or another component.

### 6.2. JWT Refresh Failure

One additional failure was observed for the JWT refresh operation:

```text
refresh jwt failed with status code 400
{'refresh': ['This field may not be blank.']}
```

This indicates that the refresh request reached the application without a valid refresh token value.

The reason for the missing value and why the response was classified as a Locust failure have not yet been investigated.

This issue should be examined separately from the HTTP 504 responses.

### 6.3. Failure Interpretation

The final failure count should not be treated as a count of confirmed application defects.

The available observations indicate that most failures were associated with HTTP 504 responses during the high-load period, while one JWT refresh failure was also observed.

A more detailed failure export or Locust exception analysis is required to establish the exact distribution of all 585 failures.

## 7. Host Resource Utilization

Resource utilization was monitored throughout the test using a separate monitoring process.

### 7.1. CPU Utilization

Task Manager observations during the stages:

| Stage | Users | CPU Utilization |
|---|---:|---:|
| 1 | 30 | 21–38% |
| 2 | 300 | 21–43% |
| 3 | 300 | 21–35% |
| 4 | 30 | 20–45% |
| 5 | 30 | 18–35% |

Host CPU utilization did not remain consistently high during the test.

However, the Docker monitoring data showed that individual containers, particularly the backend container, used a considerably higher proportion of CPU resources.

### 7.2. Memory Utilization

Task Manager observations:

| Stage | Users | RAM Utilization |
|---|---|---:|
| 1 | 30 | 71–72% |
| 2 | 300 | 71–72% |
| 3 | 300 | 71–72% |
| 4 | 30 | 67–72% |
| 5 | 30 | 67–68% |

The WSL resource monitor reported approximately 5.7 GiB of available memory for the Linux environment.

During the monitored period:

- Memory usage ranged approximately from 633 MiB to 999 MiB.
- No swap usage was observed.
- No clear evidence of WSL memory exhaustion was recorded.

The WSL memory figures represent the Linux environment's memory usage and should not be confused with the total physical RAM installed on the Windows host.

## 8. Docker Container Resource Utilization

The resource monitoring log collected CPU and memory statistics for the application's Docker containers.

The following table summarizes the observed values during the monitored test period.

| Container | Average CPU Utilization | Maximum Observed CPU | Maximum Observed Memory |
|---|---:|---:|---:|
| `dj-warelio` | 77.78% | 98.83% | 122.1 MiB |
| `warelio-pubsub` | 35.61% | 189.58% | 193.3 MiB |
| `warelio-db` | 10.88% | 36.20% | 49.76 MiB |
| `nginx-dj-warelio` | 0.60% | 2.63% | 18.16 MiB |
| `warelio-locust` | 2.99% | 11.87% | 86.14 MiB |

**Note:** Docker CPU percentages are reported relative to CPU cores. Values above 100% can occur when a container uses more than one CPU core. The averages above were calculated from the available monitoring samples during the test period.

### 8.1. Backend Container

The `dj-warelio` container showed the highest average CPU utilization among the application containers.

Its average CPU utilization was approximately 77.78%, with individual samples reaching approximately 98.83%.

Its memory usage remained relatively stable, reaching a maximum of approximately 122.1 MiB in the collected samples.

This makes backend request processing an important area for further performance investigation.

### 8.2. PubSub Container

The `warelio-pubsub` container showed an average CPU utilization of approximately 35.61%.

Its CPU utilization occasionally exceeded 100%, reaching approximately 189.58%.

Its maximum observed memory usage was approximately 193.3 MiB.

These observations indicate that PubSub resource utilization also increased during the monitored period and should be considered in further investigations.

### 8.3. PostgreSQL Container

The `warelio-db` container showed an average CPU utilization of approximately 10.88%.

Its maximum observed CPU utilization was approximately 36.20%, while its maximum observed memory usage was approximately 49.76 MiB.

Based on these measurements alone, there is no clear indication of sustained CPU or memory saturation in the PostgreSQL container.

### 8.4. Nginx Container

The Nginx container had very low CPU utilization throughout the monitored period.

Its average CPU utilization was approximately 0.60%, and its maximum observed memory usage was approximately 18.16 MiB.

### 8.5. Locust Container

The Locust container showed an average CPU utilization of approximately 2.99%.

Its maximum observed memory usage was approximately 86.14 MiB.

Based on the collected samples, Locust itself did not show high CPU utilization during the test.

## 9. Performance Analysis and Observations

The combined Locust and resource monitoring results reveal several important observations.

### 9.1. Response Times Increased Sharply During the Spike

Increasing the number of virtual users from 30 to 300 caused a significant increase in response times.

The recorded P95 increased from 5.6 seconds during the baseline stage to 29 seconds during the initial spike stage.

During the sustained spike stage, P95 reached 60 seconds.

This indicates that the application experienced substantial latency under the sudden increase in concurrency.

### 9.2. Failures Appeared During Sustained High Load

No failures were recorded in the cumulative statistics at the end of the first two stages.

However, during the sustained spike stage, the cumulative failure count increased to 457.

Most observed failures were HTTP 504 Gateway Timeout responses.

This suggests that maintaining 300 concurrent users for a longer period caused the application to experience significant request-processing problems.

### 9.3. Reducing the Load Did Not Immediately Restore Performance

After the target user count was reduced from 300 to 30, failures continued to accumulate.

The P95 and P99 also remained at 60 seconds in the recorded snapshots.

This suggests that the application did not immediately return to its initial response-time behavior after the load reduction.

Possible explanations include requests that were already in progress, accumulated work, or continued processing delays.

The available metrics do not establish which of these explanations is responsible.

### 9.4. Backend and PubSub CPU Utilization

The backend container showed relatively high CPU utilization, averaging approximately 77.78%.

The PubSub container also showed increased CPU usage, with occasional samples exceeding 100%.

In contrast, PostgreSQL and Nginx showed considerably lower average CPU utilization.

These observations make backend request processing and PubSub activity important areas for further investigation.

However, container CPU utilization alone is not sufficient to identify the exact bottleneck.

### 9.5. Memory Utilization

No swap usage or obvious WSL memory exhaustion was observed.

The Docker containers also maintained relatively stable memory usage during the monitored period.

Based on the available measurements, memory pressure does not appear to be the primary limitation observed during this test.

## 10. Recommended Investigation and Optimization Plan

The spike test revealed significant response-time degradation and request failures under a sudden increase in concurrency.

The collected metrics provide some useful investigation directions, but they do not yet identify a confirmed root cause.

The following steps are recommended before making extensive application changes.

### 10.1. Review Gunicorn Configuration

The backend was started using:

```bash
gunicorn dj_warelio.wsgi:application -b 0.0.0.0:8001
```

No explicit worker configuration was provided.

Gunicorn uses one synchronous worker by default when no worker count or alternative worker class is specified.

With a synchronous worker, requests are handled one at a time by that worker. Under concurrent traffic, requests may wait for the worker to become available.

This is a potential contributor to the observed latency and should be investigated first.

Recommended actions:

- Confirm the actual number and type of Gunicorn workers running in the container.
- Test different worker counts.
- Measure the effect of worker configuration changes on throughput and response times.
- Monitor CPU and memory consumption while changing the configuration.

For example, a separate test configuration could use two workers:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

This is an experimental configuration, not a confirmed optimal setting. Increasing the number of workers may also increase CPU usage and database connection demand.

Each configuration should be tested independently under the same workload.

### 10.2. Profile Django Endpoints

The final Locust CSV shows high response times across multiple endpoints.

Further investigation should identify where request execution time is being spent.

Recommended actions:

- Measure individual Django view execution times.
- Identify slow database queries.
- Check for N+1 query problems.
- Review unnecessary database operations inside request handlers.
- Identify expensive serialization or business-logic operations.
- Compare endpoint performance under low and high concurrency.

Django Debug Toolbar can help inspect queries in a development environment. Application-level timing logs and profiling tools can provide additional information.

### 10.3. Investigate PubSub Processing

The PubSub container showed an average CPU utilization of approximately 35.61%, with occasional peaks above 100%.

Its activity should be investigated alongside backend request processing.

Recommended actions:

- Monitor RabbitMQ queue depth.
- Check whether messages accumulate during high concurrency.
- Review consumer processing rates.
- Investigate whether message processing generates additional database or backend workload.
- Check whether background operations are properly separated from synchronous HTTP request processing.

The current measurements do not establish PubSub as the root cause, but its resource utilization makes it an important area to examine.

### 10.4. Review PostgreSQL Performance

Although PostgreSQL did not show sustained CPU saturation in the collected samples, database-related delays have not been ruled out.

Recommended actions:

- Identify slow queries.
- Review query counts per request.
- Check database indexes.
- Monitor active and idle connections.
- Investigate locks and waiting queries.
- Review connection management and connection limits.

Low CPU utilization does not necessarily mean that every database operation is fast. Requests may also spend time waiting for locks, connections, or query execution.

### 10.5. Measure Recovery Behavior More Precisely

The current test showed that response-time percentiles remained high after reducing the target user count.

However, cumulative Locust statistics do not provide enough information to calculate the exact recovery time.

For future tests, collect statistics at regular intervals, such as every 30 seconds.

Useful metrics include:

- Current RPS
- Failure rate
- P50, P95, and P99 response times
- Number of in-flight requests, where available
- Backend CPU and memory utilization
- PubSub CPU and memory utilization
- Database connection and query activity

This will help determine whether the application is gradually recovering, remaining overloaded, or continuing to accumulate delayed work.

### 10.6. Repeat Tests After Each Optimization

After changing a configuration or optimizing an application component:

1. Run a baseline test using the same environment and workload.
2. Compare throughput, response times, and failure rates.
3. Repeat the spike test using the same five-stage strategy.
4. Compare the recovery behavior with the original test.
5. Keep a record of each configuration and its results.

Changing one major variable at a time makes it easier to understand which modification affected performance.

## 11. Limitations

The following limitations should be considered when interpreting the results:

1. The test was performed in a local development environment using WSL2 and Docker, not on production infrastructure.
2. Two PyCharm instances and four Chrome tabs were open during the test and contributed to background system activity.
3. The Gunicorn configuration used default settings without custom worker or thread tuning.
4. User count and spawn rate were changed manually through the Locust Web UI.
5. The recorded stage statistics are cumulative snapshots, not independent per-stage statistics.
6. The final CSV was exported shortly after the last manually recorded stage snapshot. Therefore, its request and failure totals are slightly higher.
7. Most observed failures were HTTP 504 responses, but the available results do not identify their exact underlying cause.
8. One JWT refresh request was also reported as a Locust failure. Its cause and response-handling behavior have not yet been investigated.
9. Resource monitoring provides periodic CPU and memory snapshots. It does not independently identify the exact cause of application latency.
10. The test does not establish a definitive maximum user capacity or production capacity for the application.
11. The recovery observation period was limited to five minutes. The test therefore does not establish whether the application could recover after a longer period.

## 12. Test Artifacts

The following files were collected during the test:

| Artifact | Description |
|---|---|
| Locust CSV Export | Aggregated request statistics, response times, and failure counts |
| Resource Monitor Log | Host and Docker container resource utilization throughout the test |
| Locust Test Script | Workload definition and virtual user behavior |

## 13. Conclusion

The spike test was performed to evaluate the Warelio backend's behavior under a sudden increase in concurrent users and to observe its response after the load was reduced.

The test increased concurrency from 30 to 300 virtual users, maintained the high load, and then reduced the target user count back to 30.

### 13.1. Observed Performance

The final Locust export recorded:

- **Total requests:** 6,345
- **Total failures:** 585
- **Failure rate:** 9.22%
- **Average throughput:** 8.54 RPS
- **Median response time:** 1.1 seconds
- **P95 response time:** 60 seconds
- **P99 response time:** 60 seconds

Response times increased significantly during the spike, and failures began accumulating during the sustained high-load stage.

### 13.2. Recovery Behavior

Reducing the target user count from 300 to 30 did not result in an immediate improvement in the recorded response-time percentiles.

Failures continued to accumulate during the recovery observation period.

Therefore, the application did not demonstrate a clear return to its initial performance behavior within the observed recovery window.

Further testing with isolated stage statistics and additional monitoring would be required to determine the exact recovery time.

### 13.3. Resource Utilization

The backend container showed the highest average CPU utilization among the application containers.

The PubSub container also experienced relatively high CPU utilization and occasional peaks above 100%.

No obvious WSL memory exhaustion or swap activity was observed.

These findings suggest that backend request processing and PubSub activity should be investigated further.

### 13.4. Capacity Interpretation

Based on this test:

- **Maximum tested concurrency:** 300 virtual users.
- **Observed behavior at 300 users:** Significant latency increase and a large number of failures during sustained load.
- **Recovery behavior:** No clear recovery to the initial response-time behavior within the five-minute observation period.
- **Confirmed sustainable capacity:** Not yet determined.

It is important to distinguish between the maximum number of virtual users reached during a test and the number of users an application can serve while maintaining acceptable response times and failure rates.

This test does not establish 300 virtual users as the application's maximum capacity. It demonstrates that the tested spike workload at 300 virtual users caused significant performance degradation.

A separate steady-load test with clearly defined response-time and error-rate thresholds is required to determine sustainable capacity.

### 13.5. Next Steps

The next phase of performance investigation should focus on:

1. Reviewing the current Gunicorn worker configuration.
2. Establishing a controlled baseline before changing configurations.
3. Testing alternative Gunicorn worker configurations.
4. Profiling Django endpoints and investigating slow database queries.
5. Investigating RabbitMQ queue behavior and PubSub processing.
6. Reviewing PostgreSQL connections, queries, and locks.
7. Improving recovery monitoring by collecting interval-based statistics.
8. Repeating the original spike test after each optimization.
9. Comparing the results to evaluate whether the changes improve throughput, latency, failure rate, and recovery behavior.

The results of this test provide a baseline for future performance optimization and comparison.