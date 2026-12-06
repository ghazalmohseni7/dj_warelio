# Capacity Test — Warelio Backend

**Test Date:** December 6, 2026  
**Test Period:** 18:10 – 19:55  
**Test Duration:** Approximately 1 hour and 45 minutes  
**Initial Concurrent Users:** 100  
**Maximum Tested Concurrent Users:** 250  
**Test Tool:** Locust 2.47.0

---

## 1. Overview

This document describes the results of a capacity test performed against the Warelio backend application.

The purpose of this test was to gradually increase the number of concurrent virtual users and observe how the application behaves as the workload grows.

Unlike a spike test, which introduces a sudden increase in traffic, a capacity test increases concurrency progressively. This makes it possible to observe changes in throughput, response times, failure rates, and resource utilization at different load levels.

The test focused on:

- How throughput changes as concurrency increases.
- How response times behave at different user levels.
- Whether the application can maintain stable request processing under increasing load.
- When performance degradation or throughput saturation becomes noticeable.
- CPU and memory utilization of the host environment.
- Resource utilization of individual Docker containers.
- Identifying a potential operating range for the current application configuration.

An important distinction is that the maximum number of virtual users reached during this test does not necessarily represent the application's sustainable production capacity.

## 2. Test Environment

The test was performed using the local development environment and Docker-based deployment used for the previous Warelio performance tests.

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

### 3.1. Capacity Test Strategy

The test used a gradual increase in the number of virtual users.

The initial load was set to 100 users. Concurrency was then increased by 25 users at each level until the test reached 250 concurrent users.

Each level was maintained for approximately 15 minutes.

| Stage | Description | Target Users | Spawn Rate (users/sec) | Duration |
|---|---|---:|---:|---:|
| 1 | Baseline | 100 | 1 | 15 min |
| 2 | Level 1 | 125 | 1 | 15 min |
| 3 | Level 2 | 150 | 1 | 15 min |
| 4 | Level 3 | 175 | 1 | 15 min |
| 5 | Level 4 | 200 | 1 | 15 min |
| 6 | Level 5 | 225 | 1 | 15 min |
| 7 | Level 6 | 250 | 1 | 15 min |

The user count and spawn rate were controlled manually through the Locust Web UI.

### 3.2. Test Monitoring

Resource utilization was monitored using Windows Task Manager and a separate resource-monitoring process inside WSL2.

The collected monitoring data included:

- Host CPU utilization
- Host memory utilization
- Linux system memory usage
- Linux system load average
- VM statistics
- Docker container CPU utilization
- Docker container memory utilization

Locust request statistics were recorded at the end of each stage and exported to CSV after the test.

## 4. Stage Results

The following table contains the statistics recorded manually at the end of each stage.

**Important:** Request Count and Failure Count are cumulative snapshots from Locust, not independent per-stage counts. These values must not be added together to calculate the total number of requests or failures.

| Stage | Time | Users | Requests (Cumulative) | Failures (Cumulative) | Recorded P95 | Recorded P99 | Current RPS |
|---|---|---:|---:|---:|---:|---:|---:|
| Baseline | 18:10–18:25 | 100 | 11,187 | 0 | 5,900 ms | 9,700 ms | 11.6 |
| Level 1 | 18:25–18:40 | 125 | 24,002 | 1 | 65,000 ms | 100,000 ms | 13.7 |
| Level 2 | 18:40–18:55 | 150 | 38,330 | 1 | 7,200 ms | 110,000 ms | 15.9 |
| Level 3 | 18:55–19:10 | 175 | 53,382 | 1 | 78,000 ms | 110,000 ms | 16.9 |
| Level 4 | 19:10–19:25 | 200 | 74,154 | 116 | 78,000 ms | 110,000 ms | 22.1 |
| Level 5 | 19:25–19:40 | 225 | 94,371 | 214 | 78,000 ms | 120,000 ms | 21.9 |
| Level 6 | 19:40–19:55 | 250 | 114,996 | 330 | 86,000 ms | 120,000 ms | 22.2 |

### 4.1. Stage Observations

**Stage 1 — Baseline (100 Users)**

The test started with 100 concurrent users.

At the end of this stage:

- Cumulative requests: 11,187
- Cumulative failures: 0
- Current RPS: 11.6
- Host CPU utilization: 13–51%
- Host RAM utilization: 69–73%

This stage established the initial performance reference for the capacity test.

**Stage 2 — Level 1 (125 Users)**

Concurrency was increased to 125 users.

At the end of this stage:

- Cumulative requests: 24,002
- Cumulative failures: 1
- Current RPS: 13.7
- Host CPU utilization: 22–48%
- Host RAM utilization: 71–73%

One failure was recorded, although the response status was HTTP 200. This is a Locust classification anomaly rather than a confirmed HTTP server error.

**Stage 3 — Level 2 (150 Users)**

Concurrency was increased to 150 users.

At the end of this stage:

- Cumulative requests: 38,330
- Cumulative failures: 1
- Current RPS: 15.9
- Host CPU utilization: 21–42%
- Host RAM utilization: 64–71%

The cumulative failure count did not increase during this stage.

Throughput continued to increase as more virtual users were introduced.

**Stage 4 — Level 3 (175 Users)**

Concurrency was increased to 175 users.

At the end of this stage:

- Cumulative requests: 53,382
- Cumulative failures: 1
- Current RPS: 16.9
- Host CPU utilization: 22–57%
- Host RAM utilization: 61–66%

The application continued processing requests, and no additional failures were recorded in the cumulative count.

**Stage 5 — Level 4 (200 Users)**

Concurrency was increased to 200 users.

At the end of this stage:

- Cumulative requests: 74,154
- Cumulative failures: 116
- Current RPS: 22.1
- Host CPU utilization: 21–45%
- Host RAM utilization: 65–66%

The cumulative failure count increased significantly.

Most of these failures were HTTP 401 responses. These responses were valid according to the application's business logic, but the corresponding status code had not been configured as an expected successful response in the Locust test.

Therefore, these failures should not be interpreted as confirmed application errors.

**Stage 6 — Level 5 (225 Users)**

Concurrency was increased to 225 users.

At the end of this stage:

- Cumulative requests: 94,371
- Cumulative failures: 214
- Current RPS: 21.9
- Host CPU utilization: 22–49%
- Host RAM utilization: 65–66%

The current RPS remained close to the previous level despite the increase in concurrency.

The cumulative failure count increased because expected HTTP 401 responses continued to be counted as failures.

**Stage 7 — Level 6 (250 Users)**

The final stage increased concurrency to 250 users.

At the end of this stage:

- Cumulative requests: 114,996
- Cumulative failures: 330
- Current RPS: 22.2
- Host CPU utilization: 22–53%
- Host RAM utilization: 61–67%

The application continued processing requests at the highest tested concurrency.

However, throughput showed only a small increase compared with the previous stages.

This behavior is important because it may indicate that the application was approaching a throughput limitation under the tested workload.

## 5. Final Locust Results

The following statistics were obtained from the final Locust CSV export.

The final export was collected after the last manually recorded stage while the test environment was being stopped.

During this interval, additional requests were still being processed.

Consequently, the final CSV contains more requests and failures than the last manually recorded snapshot.

### 5.1. Aggregated Statistics

| Metric | Final Result |
|---|---:|
| Total Requests | 115,284 |
| Total Recorded Failures | 336 |
| Reported Failure Rate | Approximately 0.29% |
| Requests Per Second | 18.23 |
| Failures Per Second | 0.053 |
| Median Response Time | 6,500 ms |
| Average Response Time | 6,551.30 ms |
| Minimum Response Time | 74.54 ms |
| Maximum Response Time | 15,595.26 ms |
| P95 | 8,600 ms |
| P98 | 9,900 ms |
| P99 | 12,000 ms |
| P99.9 | 14,000 ms |

### 5.2. Response Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 6,500 ms |
| P66 | 7,000 ms |
| P75 | 7,300 ms |
| P80 | 7,600 ms |
| P90 | 8,100 ms |
| P95 | 8,600 ms |
| P98 | 9,900 ms |
| P99 | 12,000 ms |
| P99.9 | 14,000 ms |
| Maximum | 15,595 ms |

The final response-time distribution shows that the typical request took approximately 6.5 seconds.

The P95 indicates that 95% of recorded requests completed within approximately 8.6 seconds, while the P99 indicates that 99% completed within approximately 12 seconds.

These response times are relatively high for an interactive backend API, even though the final export does not show a large number of confirmed HTTP or application-level failures.

### 5.3. Final CSV Versus Last Stage Snapshot

The last manually recorded snapshot contained:

- Requests: 114,996
- Failures: 330

The final CSV contained:

- Requests: 115,284
- Failures: 336

The difference is explained by the additional time required to stop the containers and export the Locust results while requests were still being processed.

The final CSV therefore includes 288 additional requests and 6 additional recorded failures.

The manually recorded stage values represent observations captured during the test, while the final CSV represents the aggregated results up to the time the test was stopped.

For overall test statistics, the final CSV is used as the primary source. The manually recorded snapshots are used to analyze the progression of the test across different concurrency levels.

## 6. Failure Analysis

The final Locust CSV recorded 336 failures across the tested endpoints.

However, these failures do not all represent actual application errors.

### 6.1. Failure Distribution

The CSV shows failures on two endpoints:

| Endpoint | Request Count | Failure Count |
|---|---:|---:|
| `POST /stock_requstvs/create` | 1,370 | 1 |
| `POST /stock_requstvs/{id}/approve/` | 1,167 | 335 |
| **Total** | **115,284** | **336** |

### 6.2. Expected HTTP 401 Responses

The 335 failures recorded for the stock request approval endpoint were associated with HTTP 401 responses.

These responses were expected and valid according to the application's business logic.

However, the Locust script did not accept HTTP 401 as a successful response for this operation.

Consequently, these responses were counted as failures.

The Locust response handling should be updated to classify expected HTTP 401 responses correctly.

### 6.3. Unexpected HTTP 200 Classification

One additional failure was recorded for the stock request creation endpoint.

However, the response had HTTP 200 status.

The reason Locust classified this response as a failure has not yet been confirmed.

This should be investigated separately by reviewing the corresponding task implementation and response-handling logic.

### 6.4. Failure Interpretation

The reported failure rate of approximately 0.29% should not be interpreted as the actual application error rate.

The available results indicate:

- 335 recorded failures were expected HTTP 401 responses.
- One recorded failure was associated with an HTTP 200 response.
- The CSV does not provide evidence of 335 server-side failures.
- The exact reason for the HTTP 200 response being classified as a failure remains unknown.

A corrected Locust script and a repeated test are required to establish a more reliable application failure rate.

## 7. Host Resource Utilization

Resource utilization was monitored throughout the test using Windows Task Manager and a separate WSL resource-monitoring process.

### 7.1. CPU Utilization

The following values were manually observed using Windows Task Manager:

| Stage | Users | Host CPU Utilization |
|---|---:|---:|
| Baseline | 100 | 13–51% |
| Level 1 | 125 | 22–48% |
| Level 2 | 150 | 21–42% |
| Level 3 | 175 | 22–57% |
| Level 4 | 200 | 21–45% |
| Level 5 | 225 | 22–49% |
| Level 6 | 250 | 22–53% |

Host CPU utilization fluctuated throughout the test.

Although the application reached 250 concurrent users, host CPU utilization did not remain consistently close to 100%.

However, this does not necessarily mean that CPU was not a limiting factor.

The host-level measurement includes activity from the entire environment, while individual Docker containers can have different CPU utilization patterns.

A process or container can also experience CPU limitations without the total host CPU utilization reaching 100%.

### 7.2. Memory Utilization

The following values were manually observed using Windows Task Manager:

| Stage | Users | Host RAM Utilization |
|---|---:|---:|
| Baseline | 100 | 69–73% |
| Level 1 | 125 | 71–73% |
| Level 2 | 150 | 64–71% |
| Level 3 | 175 | 61–66% |
| Level 4 | 200 | 65–66% |
| Level 5 | 225 | 65–66% |
| Level 6 | 250 | 61–67% |

Host memory utilization remained within approximately 61–73% during the test.

No clear pattern of continuously increasing host RAM utilization was observed.

The WSL resource monitor reported approximately 5.7 GiB of available memory for the Linux environment.

During the monitored period, memory usage remained approximately around 1 GiB, and no swap usage was observed.

Based on these observations, there is no direct evidence that host memory exhaustion was responsible for the throughput plateau.

However, Task Manager measurements alone are not sufficient to rule out memory pressure inside individual containers.

## 8. Docker Container Resource Utilization

The resource monitoring log collected CPU and memory statistics for the application's Docker containers.

The following table summarizes the measurements collected during the capacity test period, approximately 18:10–19:55.

| Container | Average CPU | Maximum CPU | Average Memory | Maximum Memory |
|---|---:|---:|---:|---:|
| `dj-warelio` | 87.20% | 99.18% | 123.16 MiB | 126.40 MiB |
| `warelio-pubsub` | 24.57% | 188.65% | 139.60 MiB | 193.60 MiB |
| `warelio-db` | 14.41% | 51.05% | 46.77 MiB | 50.43 MiB |
| `nginx-dj-warelio` | 1.01% | 2.42% | 15.74 MiB | 17.82 MiB |
| `warelio-locust` | 4.41% | 23.74% | 80.87 MiB | 98.48 MiB |

**Note:** Docker CPU percentages are reported relative to CPU cores. Values above 100% can occur when a container uses more than one CPU core.

The averages above were calculated from the available monitoring samples during the capacity test period.

### 8.1. Backend Container

The `dj-warelio` container showed the highest average CPU utilization among the monitored containers.

Its average CPU utilization was approximately 87.20%, with individual samples reaching approximately 99.18%.

Its memory usage remained relatively stable, reaching a maximum of approximately 126.40 MiB.

This indicates that backend request processing was consistently using a substantial amount of CPU resources during the test.

The high CPU utilization makes the backend container an important area for further performance investigation.

### 8.2. PubSub Container

The `warelio-pubsub` container showed an average CPU utilization of approximately 24.57%.

However, its CPU utilization occasionally increased significantly, reaching approximately 188.65%.

Its maximum observed memory usage was approximately 193.60 MiB.

These observations indicate that PubSub processing can also generate substantial CPU activity at certain points during the test.

Further investigation should examine its relationship with backend request processing and message consumption.

### 8.3. PostgreSQL Container

The `warelio-db` container showed an average CPU utilization of approximately 14.41%.

Its maximum observed CPU utilization was approximately 51.05%, while its maximum observed memory usage was approximately 50.43 MiB.

Based on these measurements alone, there is no clear indication of sustained CPU or memory saturation in the PostgreSQL container.

However, database-related delays have not been ruled out. Requests may also spend time waiting for connections, locks, or query execution.

### 8.4. Nginx Container

The Nginx container had very low CPU utilization throughout the monitored period.

Its average CPU utilization was approximately 1.01%, and its maximum observed memory usage was approximately 17.82 MiB.

Based on these measurements, Nginx does not appear to be a primary resource bottleneck in this test.

### 8.5. Locust Container

The Locust container showed an average CPU utilization of approximately 4.41%.

Its maximum observed CPU utilization was approximately 23.74%, and its maximum observed memory usage was approximately 98.48 MiB.

Based on the collected samples, Locust itself did not show sustained high CPU utilization during the test.

This reduces the likelihood that the load generator was the primary limitation, although it does not completely rule out load-generator effects.

## 9. Performance Analysis and Observations

The combined Locust and resource-monitoring results reveal several important characteristics of the current application configuration.

### 9.1. Throughput Increased with Concurrency Initially

Between 100 and 200 concurrent users, the recorded throughput increased from approximately 11.6 RPS to 22.1 RPS.

This indicates that the application benefited from additional concurrency during this range.

The system was able to process more requests per second as the number of virtual users increased.

### 9.2. Throughput Plateaued After 200 Users

After reaching 200 concurrent users, throughput remained approximately between 21.9 and 22.2 RPS.

| Concurrent Users | Current RPS |
|---:|---:|
| 100 | 11.6 |
| 125 | 13.7 |
| 150 | 15.9 |
| 175 | 16.9 |
| 200 | 22.1 |
| 225 | 21.9 |
| 250 | 22.2 |

Despite increasing concurrency from 200 to 250 users, throughput did not increase meaningfully.

This behavior suggests that the application may have reached a throughput limitation under the current configuration and workload.

Adding more concurrent users beyond this point may increase waiting time without improving the number of requests processed per second.

### 9.3. Response Times Remain Relatively High

The final CSV reported:

- Median response time: 6.5 seconds
- Average response time: approximately 6.55 seconds
- P95: 8.6 seconds
- P99: 12 seconds

These values indicate that the application was processing requests, but with relatively high latency.

A system can maintain a low number of actual application errors while still providing poor performance due to long response times.

Therefore, throughput and failure rate should not be considered independently of latency.

### 9.4. Backend CPU Utilization Is an Important Investigation Area

The `dj-warelio` container showed:

- Average CPU utilization: 87.20%
- Maximum observed CPU utilization: 99.18%

This is an important observation when considered alongside the throughput plateau.

The backend container was consistently using a substantial amount of CPU resources while the application was processing concurrent requests.

This suggests that backend request processing may be one of the primary constraints under the tested workload.

However, CPU utilization alone does not establish the exact root cause.

The current Gunicorn configuration, Django request processing, serialization, and application-level operations should be investigated.

### 9.5. Memory Did Not Show Clear Signs of Saturation

Host RAM utilization remained relatively stable throughout the test.

Docker container memory usage also remained comparatively stable.

No swap usage was observed in the WSL resource-monitoring log.

Based on the available measurements, memory exhaustion does not appear to be the primary limitation observed during this test.

### 9.6. PostgreSQL and Nginx Did Not Show Sustained CPU Saturation

PostgreSQL and Nginx showed considerably lower average CPU utilization than the backend container.

This makes the Django backend a higher-priority investigation area.

However, low CPU utilization does not necessarily mean that every database operation is fast. Database connection waiting, locks, and slow queries should still be investigated.

### 9.7. PubSub Activity Should Also Be Investigated

The PubSub container showed an average CPU utilization of approximately 24.57%, with occasional peaks above 100%.

This indicates that background message processing can consume a meaningful amount of CPU resources during some periods.

Its activity should be examined alongside backend request processing, particularly if message consumers perform additional database or application operations.

## 10. Capacity Interpretation

The main purpose of this test was to understand how far the current application configuration could be pushed under gradually increasing concurrency.

The following distinction is important:

- **Maximum tested concurrency:** The highest number of virtual users reached during the test.
- **Observed throughput:** The number of requests processed per second at a given concurrency level.
- **Throughput saturation:** A point where additional concurrency no longer produces a meaningful increase in throughput.
- **Sustainable capacity:** The maximum workload that can be maintained while meeting predefined response-time and failure-rate requirements.

### 10.1. Observed Capacity

Based on the collected results:

| Metric | Observation |
|---|---|
| Maximum tested concurrency | 250 virtual users |
| Initial concurrency | 100 virtual users |
| Throughput at 100 users | 11.6 RPS |
| Throughput at 150 users | 15.9 RPS |
| Throughput at 175 users | 16.9 RPS |
| Throughput at 200 users | 22.1 RPS |
| Throughput at 250 users | 22.2 RPS |
| Overall CSV throughput | 18.23 RPS |
| Final CSV P95 | 8.6 seconds |
| Final CSV P99 | 12 seconds |
| Backend average CPU utilization | 87.20% |
| Confirmed sustainable capacity | Not yet determined |

### 10.2. Throughput Saturation Point

The most important observation from this test is that throughput stopped increasing meaningfully after approximately 200 concurrent users.

Between 200 and 250 users:

- Concurrency increased by 25% between the first and last levels.
- Throughput remained close to 22 RPS.
- Backend CPU utilization was already relatively high.

This suggests that the current configuration is approaching a processing limit.

The 200–250 user range should therefore be considered a high-concurrency investigation range rather than a comfortable operating range.

### 10.3. What Does 250 Users Actually Mean?

The application successfully reached 250 concurrent Locust virtual users.

At the end of the final stage, it was processing approximately 22.2 requests per second.

This demonstrates that the application can execute the workload generated by 250 Locust virtual users in the tested environment.

However, it does not establish that the application can comfortably serve 250 real users while maintaining acceptable response times.

Locust virtual users execute the tasks defined in the test script.

Each virtual user may send multiple requests over time, and the resulting request rate depends on:

- Task distribution.
- Task execution time.
- Wait time between tasks, if configured.
- Number of requests generated by each task.
- Authentication and business logic behavior.

Therefore, 250 concurrent virtual users should not be interpreted as exactly 250 simultaneous human users.

### 10.4. Provisional Capacity Assessment

Based on the current test, the following conclusions can be made:

- **Tested upper bound:** 250 concurrent virtual users.
- **Observed throughput ceiling:** Approximately 22 RPS.
- **Throughput saturation begins to become noticeable:** Around 200 concurrent users.
- **High-concurrency investigation range:** 200–250 virtual users.
- **Sustainable operating capacity:** Not yet confirmed.

The range below approximately 200 virtual users provides a useful starting point for further controlled testing, but it should not automatically be considered safe or optimal.

The response-time requirements must first be defined and validated at each concurrency level.

In particular, the relatively high response times indicate that the current application configuration still requires optimization, even though it reached 250 virtual users.

### 10.5. Practical Capacity Recommendation

Based on the observed results, the following interpretation can be made:

- **Below 200 VUs:** Throughput was still increasing as concurrency increased. However, increasing throughput does not necessarily mean that response times were acceptable.
- **Around 200 VUs:** Throughput reached approximately 22 RPS.
- **Between 200 and 250 VUs:** Increasing the number of virtual users did not produce a meaningful improvement in throughput.
- **At 250 VUs:** The application continued processing the generated workload, but the limited throughput improvement suggests that there was not much remaining processing headroom under the tested configuration.

For the next phase of testing, **150 VUs can be used as a conservative starting point for investigating a practical operating range**.

This is a provisional testing recommendation, not a confirmed sustainable capacity. To validate it, response times and correctly classified failure rates must be measured independently at this concurrency level and compared against predefined performance requirements.

### 10.6. Main Performance Constraint to Investigate

One of the most important findings from the resource monitoring data is the difference in CPU utilization between the Django backend and PostgreSQL containers.

| Container | Average CPU Utilization |
|---|---:|
| Django Backend (`dj-warelio`) | 87.20% |
| PostgreSQL (`warelio-db`) | 14.41% |

The Django backend showed substantially higher CPU utilization than PostgreSQL.

Combined with the observed throughput plateau, this makes backend request processing the highest-priority area for further investigation.

The first areas to examine should be:

- Gunicorn worker configuration and request handling.
- Django view execution and application-level processing.
- Serialization and business logic overhead.
- Database query efficiency and unnecessary operations.

These observations suggest that backend processing may be a major performance constraint, but they do not prove the exact root cause.

Further profiling and controlled experiments are required before identifying a specific bottleneck or selecting an optimal configuration.

## 11. Recommended Investigation and Optimization Plan

The capacity test indicates that the application has a throughput plateau under the current configuration.

The following steps are recommended before attempting to increase the maximum concurrency further.

### 11.1. Correct Locust Failure Classification

This should be the first step.

The current CSV shows that 335 HTTP 401 responses were counted as failures even though they were valid according to the application's business logic.

Recommended actions:

- Review the approval endpoint's expected response behavior.
- Configure Locust to accept expected HTTP 401 responses where appropriate.
- Investigate why one HTTP 200 response was classified as a failure.
- Review failure handling logic in the Locust task definitions.
- Repeat the capacity test with the corrected script.

This will make the failure rate a more meaningful metric.

### 11.2. Review Gunicorn Configuration

The backend was started using:

```bash
gunicorn dj_warelio.wsgi:application -b 0.0.0.0:8001
```

No explicit worker configuration was provided.

Gunicorn uses one synchronous worker by default when no worker count or alternative worker class is specified.

With a synchronous worker, requests are handled one at a time by that worker. Under concurrent traffic, requests may wait for the worker to become available.

This is a potential contributor to the observed latency and throughput plateau.

Recommended actions:

- Confirm the actual number and type of Gunicorn workers.
- Test different worker counts.
- Measure the effect of worker configuration changes on throughput and response times.
- Monitor CPU and memory consumption while changing the configuration.
- Review database connection usage when increasing the number of workers.

For example, a separate experimental configuration could use two workers:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

This is an experimental configuration, not a confirmed optimal setting.

Increasing the number of workers may also increase CPU usage and database connection demand.

Each configuration should be tested independently under the same workload.

### 11.3. Profile Django Endpoints

The final CSV shows relatively high response times across many endpoints.

Further investigation should identify where request execution time is being spent.

Recommended actions:

- Measure individual Django view execution times.
- Identify slow database queries.
- Check for N+1 query problems.
- Review unnecessary database operations inside request handlers.
- Identify expensive serialization or business-logic operations.
- Compare endpoint performance under low and high concurrency.

Django Debug Toolbar can help inspect queries in a development environment. Application-level timing logs and profiling tools can provide additional information.

### 11.4. Review PostgreSQL Performance

Although PostgreSQL did not show sustained CPU saturation in the collected samples, database-related delays have not been ruled out.

Recommended actions:

- Identify slow queries.
- Review query counts per request.
- Check database indexes.
- Monitor active and idle connections.
- Investigate locks and waiting queries.
- Review connection management and connection limits.

Low database CPU utilization does not necessarily mean that every database operation is fast.

### 11.5. Investigate PubSub Processing

The PubSub container showed occasional CPU peaks above 100%.

Recommended actions:

- Monitor RabbitMQ queue depth.
- Check whether messages accumulate during high concurrency.
- Review consumer processing rates.
- Investigate whether message processing generates additional database or backend workload.
- Check whether background operations are properly separated from synchronous HTTP request processing.

The current measurements do not establish PubSub as the root cause, but its resource utilization makes it an important area to examine.

### 11.6. Collect More Detailed Resource Metrics

For more accurate investigation, resource utilization should continue to be collected at the container level.

Useful metrics include:

- Per-container CPU utilization.
- Per-container memory utilization.
- CPU throttling, where applicable.
- Container memory limits.
- PostgreSQL active connections.
- Database query duration.
- RabbitMQ queue depth and consumer activity.

This will help determine whether the throughput plateau is associated with a specific component.

### 11.7. Repeat the Capacity Test After Optimization

After changing a configuration or optimizing an application component:

1. Run the same baseline test.
2. Use the same user levels and spawn rate.
3. Maintain each stage for the same duration.
4. Compare throughput, response times, and failure rates.
5. Monitor resource utilization throughout the test.
6. Record the configuration changes.
7. Compare the new results with the original baseline.

Changing one major variable at a time makes it easier to understand which modification affected performance.

## 12. Limitations

The following limitations should be considered when interpreting the results:

1. The test was performed in a local development environment using WSL2 and Docker, not on production infrastructure.
2. Two PyCharm instances and four Chrome tabs were open during the test and contributed to background system activity.
3. The Gunicorn configuration used default settings without custom worker or thread tuning.
4. User count and spawn rate were changed manually through the Locust Web UI.
5. The recorded stage statistics are cumulative snapshots, not independent per-stage statistics.
6. The final CSV was exported after the last manually recorded stage snapshot. Additional requests were processed before the test environment was fully stopped.
7. The Locust script counted 335 expected HTTP 401 responses as failures.
8. One HTTP 200 response was also classified as a failure. The reason has not yet been confirmed.
9. The manually recorded stage percentiles and final CSV percentiles represent observations at different points in the test. The final CSV is used for overall response-time statistics.
10. CPU and RAM observations from Windows Task Manager were manually collected and are approximate.
11. Resource-monitoring samples provide periodic measurements and do not independently identify the exact cause of application latency.
12. The test does not establish a definitive maximum user capacity or production capacity for the application.
13. The results are specific to the tested hardware, software versions, application configuration, and Locust workload.

## 13. Test Artifacts

The following files were collected during the test:

| Artifact | Description |
|---|---|
| Locust CSV Export | Aggregated request statistics, response times, and failure counts |
| Resource Monitor Log | Host, WSL, and Docker container resource utilization throughout the test |
| Locust Test Script | Workload definition and virtual user behavior |
| Manual Stage Records | User count, cumulative request statistics, CPU and RAM observations |

## 14. Conclusion

The capacity test was performed to evaluate how the Warelio backend behaves as the number of concurrent virtual users increases gradually.

The test started with 100 users and increased concurrency in steps of 25 users until it reached 250 concurrent users.

### 14.1. Observed Performance

The final Locust export recorded:

- **Total requests:** 115,284
- **Total recorded failures:** 336
- **Reported failure rate:** Approximately 0.29%
- **Average throughput:** 18.23 RPS
- **Median response time:** 6.5 seconds
- **Average response time:** Approximately 6.55 seconds
- **P95 response time:** 8.6 seconds
- **P99 response time:** 12 seconds
- **Maximum response time:** Approximately 15.6 seconds

Most of the recorded failures were expected HTTP 401 responses that were incorrectly classified by the Locust script.

Therefore, the reported failure rate should not be interpreted as the application's actual error rate.

### 14.2. Throughput and Scaling Behavior

Throughput increased from 11.6 RPS at 100 users to approximately 22.1 RPS at 200 users.

However, increasing concurrency from 200 to 250 users did not produce a meaningful throughput improvement.

The final stage reached approximately 22.2 RPS.

This suggests that the current application configuration is approaching a throughput limitation under the tested workload.

### 14.3. Resource Utilization

The backend container showed an average CPU utilization of approximately 87.20%, with peaks close to 100%.

The PubSub container also experienced occasional CPU peaks above 100%.

In contrast, PostgreSQL and Nginx showed considerably lower average CPU utilization.

Host memory utilization remained relatively stable, and no swap usage was observed in the WSL resource-monitoring log.

These findings make backend request processing the highest-priority area for further investigation, while PubSub activity should also be examined.

### 14.4. Capacity Interpretation

Based on this test:

- **Maximum tested concurrency:** 250 virtual users.
- **Observed throughput at 250 users:** Approximately 22.2 RPS.
- **Observed throughput plateau:** Around 200–250 concurrent users.
- **Final CSV P95:** 8.6 seconds.
- **Final CSV P99:** 12 seconds.
- **Likely performance constraint:** Backend request processing.
- **Confirmed sustainable capacity:** Not yet determined.

The current configuration demonstrated that it could process the workload generated by 250 Locust virtual users.

However, the throughput plateau and relatively high response times indicate that simply increasing concurrency further is unlikely to provide a proportional improvement in request-processing capacity.

The test establishes 250 virtual users as the maximum tested concurrency, not the maximum sustainable capacity of the application.

A corrected Locust script, predefined performance thresholds, and repeated tests are required before assigning a reliable sustainable capacity figure.

### 14.5. Next Steps

The next phase of performance investigation should focus on:

1. Correcting the expected HTTP 401 response handling in Locust.
2. Investigating the unexpected HTTP 200 failure classification.
3. Reviewing the current Gunicorn worker configuration.
4. Profiling Django endpoints and investigating slow database queries.
5. Reviewing PostgreSQL connections, queries, and locks.
6. Investigating RabbitMQ queue behavior and PubSub processing.
7. Collecting and comparing per-container CPU and memory measurements.
8. Repeating the capacity test with the corrected Locust script.
9. Comparing the results before and after each optimization.
10. Establishing explicit response-time and error-rate thresholds to determine sustainable capacity.

The results of this test provide a useful baseline for future performance optimization and comparison.