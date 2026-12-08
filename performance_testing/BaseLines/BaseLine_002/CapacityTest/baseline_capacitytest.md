# Capacity Test — Warelio Backend (2 Gunicorn Workers)

**Test date:** December 8, 2026  
**Test period:** 20:25–22:10  
**Duration:** Approximately 1 hour and 45 minutes  
**Test tool:** Locust  
**Maximum tested concurrency:** 250 virtual users  
**Gunicorn configuration:** 2 workers

---

## 1. Overview

This capacity test repeats the previous gradual-concurrency test after increasing the Gunicorn worker count to **2**.

The purpose is to compare the new configuration with the previous capacity-test baseline, which used Gunicorn's default single worker, and observe the impact on:

- Request throughput (RPS)
- Response-time percentiles (P95 and P99)
- Recorded failures
- Host CPU and RAM utilization
- Docker container CPU and memory utilization
- Endpoint-level response times

The test increases concurrency progressively rather than introducing a sudden traffic spike.

> **Important:** Reaching 250 Locust virtual users does not, by itself, establish that the application can sustainably serve 250 real users. Sustainable capacity requires predefined latency and error-rate objectives.

## 2. Test Environment

The test used the same local development environment and Docker-based deployment as the previous capacity test.

| Component | Configuration |
|---|---|
| Operating System | Windows 10 Enterprise |
| CPU | Intel Core i7-6700HQ @ 2.60 GHz |
| Physical cores / logical processors | 4 / 8 |
| Installed RAM | Approximately 12 GB |
| Runtime environment | WSL2 + Docker |
| Backend server | Gunicorn |
| Gunicorn workers | **2** |
| Application | Django / Warelio |
| Database | PostgreSQL |
| Reverse proxy | Nginx |
| Load generator | Locust |

The request path was:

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
Django
  |
  +------ PostgreSQL
  |
  +------ RabbitMQ / PubSub
```

The backend and load generator ran inside WSL2 and used the Docker network.

## 3. Test Configuration

### 3.1. Capacity Test Strategy

The test began at 100 concurrent users. Another 25 users were added manually every 15 minutes until the test reached 250 users.

The spawn rate remained **1 user/second** throughout the test.

| Stage | Time | Target users | Spawn rate | Duration |
|---|---|---:|---:|---:|
| Level 1 | 20:25–20:40 | 100 | 1 user/sec | 15 min |
| Level 2 | 20:40–20:55 | 125 | 1 user/sec | 15 min |
| Level 3 | 20:55–21:10 | 150 | 1 user/sec | 15 min |
| Level 4 | 21:10–21:25 | 175 | 1 user/sec | 15 min |
| Level 5 | 21:25–21:40 | 200 | 1 user/sec | 15 min |
| Level 6 | 21:40–21:55 | 225 | 1 user/sec | 15 min |
| Level 7 | 21:55–22:10 | 250 | 1 user/sec | 15 min |

The user count was increased manually through the Locust Web UI. Therefore, this test consisted of **seven stages**, each lasting approximately 15 minutes.

### 3.2. Monitoring

Host CPU and RAM utilization were observed manually through Windows Task Manager. These figures are approximate observations, not continuously sampled measurements.

Docker container metrics were collected separately in WSL2. The monitoring log includes periodic CPU and memory measurements for the application containers.

Locust statistics were manually noted at the end of each stage. The final CSV was exported after the test while the environment was being stopped.

## 4. Manually Recorded Stage Results

The following values are snapshots recorded at the end of each stage.

**Request Count and Failure Count are cumulative Locust counters.** They are not per-stage request totals and must not be added together.

| Users | Time | Cumulative requests | Failures | P95 | P99 | Current RPS | Host CPU | Host RAM |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 100 | 20:25–20:40 | 21,942 | 0 | 1,600 ms | 2,100 ms | 29.4 | 28–50% | 45–50% |
| 125 | 20:40–20:55 | 51,373 | 0 | 1,600 ms | 2,200 ms | 31.1 | 41–70% | 47–55% |
| 150 | 20:55–21:10 | 82,921 | 0 | 1,900 ms | 2,400 ms | 32.4 | 41–75% | 48–50% |
| 175 | 21:10–21:25 | 113,638 | 0 | 2,800 ms | 3,400 ms | 35.7 | 40–60% | 48–50% |
| 200 | 21:25–21:40 | 149,260 | 0 | 2,800 ms | 3,500 ms | 37.1 | 41–64% | 45–50% |
| 225 | 21:40–21:55 | 190,886 | 0 | 2,800 ms | 3,600 ms | 48.1 | 39–68% | 49–61% |
| 250 | 21:55–22:10 | 233,794 | 0 | 2,900 ms | 3,700 ms | 58.5 | 40–64% | 49–50% |

### 4.1. Stage Observations

- No failures were shown in the manually recorded snapshots.
- P95 and P99 remained relatively stable through 150 users, then increased at 175 users.
- From 175 to 250 users, the recorded P95 stayed around 2.8–2.9 seconds and P99 around 3.4–3.7 seconds.
- The current RPS increased throughout the test and reached 58.5 at the final snapshot.
- Host CPU utilization fluctuated, reaching a manually observed maximum of approximately 75%.
- Host RAM utilization remained approximately between 45% and 61%.

The RPS in this table is the **current value shown at each snapshot**, not the average RPS for the entire test.

## 5. Final Locust CSV Results

The final CSV contains the aggregated statistics for all recorded requests.

| Metric | Final result |
|---|---:|
| Total requests | 236,101 |
| Recorded failures | 0 |
| Recorded failure rate | 0% |
| Average RPS over the recorded run | 37.52 |
| Median response time | 1,700 ms |
| Average response time | 1,685.82 ms |
| P95 | 2,900 ms |
| P98 | 3,200 ms |
| P99 | 3,700 ms |
| P99.9 | 4,700 ms |
| Maximum response time | 5,759.50 ms |

### 5.1. Final CSV Versus Last Manual Snapshot

The last manual snapshot showed 233,794 requests and 0 failures. The final CSV contains 236,101 requests and 0 failures.

That is **2,307 additional requests** after the last manual snapshot. This is expected because requests could continue to complete while the containers were being stopped and the CSV was downloaded.

For whole-test aggregate metrics, use the final CSV. Use the manual snapshots to understand how the test evolved from one concurrency level to another.

### 5.2. Current RPS Versus Aggregate RPS

The final manual snapshot showed 58.5 current RPS at 250 users, while the final CSV reports 37.52 RPS.

These values describe different things:

- **58.5 current RPS:** The value visible at the final manual snapshot.
- **37.52 aggregate RPS:** The average throughput over the full recorded test period.

They are not contradictory and should not be compared as if they were the same measurement.

## 6. Comparison With the Previous Capacity Test

The previous capacity test used the same gradual user ramp but did not explicitly configure multiple Gunicorn workers. Its final CSV reported 115,284 requests, 18.23 RPS, P95 of 8,600 ms, and P99 of 12,000 ms.

### 6.1. Aggregate Comparison

| Metric | Previous test | 2-worker test | Change |
|---|---:|---:|---:|
| Total requests | 115,284 | 236,101 | **2.05×** |
| Aggregate RPS | 18.23 | 37.52 | **2.06×** |
| Average response time | 6,551 ms | 1,686 ms | **~74.3% lower** |
| P95 | 8,600 ms | 2,900 ms | **~66.3% lower** |
| P99 | 12,000 ms | 3,700 ms | **~69.2% lower** |
| Recorded failures | 336 | 0 | Lower recorded count |

The previous test's 336 recorded failures were not all confirmed application errors: 335 were expected HTTP 401 responses that Locust had classified as failures, and one HTTP 200 response was also classified as a failure for an unknown reason. The new CSV recorded zero failures.

### 6.2. Interpretation

The new configuration shows a substantial improvement in the aggregate results:

- Approximately twice as many requests were recorded.
- Aggregate throughput increased by approximately 2.06 times.
- P95 decreased from 8.6 seconds to 2.9 seconds.
- P99 decreased from 12 seconds to 3.7 seconds.
- No failures were recorded in the new CSV.

The P95 and P99 improvements are approximately 3.0× and 3.2× respectively when expressed as old latency divided by new latency.

This is a strong improvement under the tested workload. However, the comparison changes the Gunicorn worker count and should be treated as an observed result of this configuration change, not proof that worker count alone explains every difference. The tests were run at different times, and local machine activity and workload execution can introduce variation.

## 7. Docker Container Resource Utilization

The resource-monitoring log was sampled during the test period. The following summary uses samples from approximately 20:25 to 22:10.

| Container | Average CPU | Maximum CPU | Average memory | Maximum memory |
|---|---:|---:|---:|---:|
| `dj-warelio` | 166.9% | 193.6% | 152.5 MiB | 163.9 MiB |
| `warelio-pubsub` | 29.0% | 182.4% | 124.6 MiB | 176.5 MiB |
| `warelio-db` | 29.4% | 76.9% | 26.2 MiB | 31.0 MiB |
| `nginx-dj-warelio` | 2.2% | 4.8% | 12.2 MiB | 14.1 MiB |
| `warelio-locust` | 10.4% | 51.2% | 87.1 MiB | 101.0 MiB |

Docker CPU percentages are reported relative to CPU cores. A value above 100% means the container used more than one CPU core during that sample; it does not mean host CPU utilization exceeded 100%.

### 7.1. Django Backend

The `dj-warelio` container had the highest average CPU utilization:

- Average CPU: approximately 166.9%.
- Maximum CPU: approximately 193.6%.
- Average memory: approximately 152.5 MiB.
- Maximum memory: approximately 163.9 MiB.

The backend used roughly 1.67 CPU cores on average across the monitored samples, with peaks close to two cores. This is consistent with the fact that the server was configured with two Gunicorn workers, although it does not by itself prove that both workers were continuously busy.

The backend remains the highest-priority component to profile. Its CPU utilization is substantial, while the host-level CPU figure is lower because it represents the whole machine and not just this container.

### 7.2. PubSub

The PubSub container averaged approximately 29% CPU and reached peaks above 180%. Its memory usage averaged approximately 124.6 MiB.

The occasional CPU peaks make PubSub worth monitoring, especially to understand whether message consumption competes with backend request processing during high load.

### 7.3. PostgreSQL

The database container averaged approximately 29.4% CPU and reached a maximum observed sample of approximately 76.9%. Its average memory usage was approximately 26.2 MiB.

Compared with the previous test, the database CPU average increased. This may reflect the higher request throughput and greater amount of work reaching the database. These samples do not establish whether query execution, connection waiting, or locks are limiting performance.

### 7.4. Nginx

Nginx remained a low-resource consumer, with average CPU around 2.2% and average memory around 12.2 MiB. The collected samples do not suggest that Nginx is the primary resource bottleneck.

### 7.5. Locust

The Locust container averaged approximately 10.4% CPU and reached a maximum sample of approximately 51.2%. Its average memory usage was approximately 87.1 MiB.

The sampled values do not show sustained CPU saturation in the Locust container. However, the load generator should still be monitored in future tests to ensure it can generate the intended workload reliably.

## 8. Endpoint-Level Results

The final CSV contains 57 endpoint rows, with 236,101 requests and zero recorded failures across those rows.

### 8.1. Endpoints to Watch

The endpoints below had the highest P95/P99 values or stood out in average response time.

| Endpoint | Requests | Average | P95 | P99 |
|---|---:|---:|---:|---:|
| `POST /auth/jwt/create/` | 11,635 | 2,159 ms | 3,400 ms | 4,400 ms |
| `PATCH /projectvs/update` | 3,346 | 1,674 ms | 2,900 ms | 3,600 ms |
| `PATCH /suppliervs/update/invalid` | 3,472 | 1,660 ms | 2,900 ms | 3,500 ms |
| `DELETE /warehouevs/delete` | 1,686 | 1,665 ms | 2,900 ms | 3,700 ms |
| `POST /stock_requstvs/{id}/complete/` | 2,068 | 1,660 ms | 2,900 ms | 3,500 ms |
| `GET /suppliervs/` | 5,275 | 1,680 ms | 2,900 ms | 3,600 ms |
| `PATCH /suppliervs/update` | 3,456 | 1,679 ms | 2,800 ms | 3,800 ms |
| `GET /stock_requstvs_item/[id]` | 3,247 | 1,678 ms | 2,800 ms | 3,800 ms |
| `POST /warehouevs/create/` | 3,445 | 1,671 ms | 2,800 ms | 3,800 ms |

The authentication token creation endpoint is the clearest outlier in this CSV: its average response time, P95, and P99 are all higher than the other endpoints.

The other listed endpoints are much closer together. Their P95 values are approximately 2.8–2.9 seconds, so they should be treated as a group for further profiling rather than assumed to have independent bottlenecks.

### 8.2. Endpoint Interpretation and Follow-up

Prioritize investigation in this order:

1. **`POST /auth/jwt/create/`:** Inspect password hashing/authentication work, database access, and any repeated work performed during token creation. Compare it with token refresh.
2. **Supplier list and update endpoints:** Inspect query count, filtering, serialization, and whether list responses retrieve more data than needed.
3. **Warehouse deletion and creation:** Check related-object lookups, cascades, validation, and transaction duration.
4. **Stock request completion and item detail:** Inspect related-object access and query patterns.
5. **Project update:** Review serializer validation and database operations.

These are investigation priorities based on measured response times, not confirmed root causes.

The previous baseline Markdown file does not contain a complete per-endpoint latency table from its CSV. Therefore, this report identifies the slowest endpoints in the new test, but does not claim that each endpoint individually improved or regressed compared with the previous test. A previous per-endpoint CSV is needed for that comparison.

## 9. Main Findings

1. Increasing Gunicorn to two workers coincided with a substantial improvement in the overall capacity-test results.
2. Total recorded requests and aggregate RPS were approximately 2.05× and 2.06× the previous test.
3. P95 improved from 8.6 seconds to 2.9 seconds; P99 improved from 12 seconds to 3.7 seconds.
4. The new final CSV recorded zero failures.
5. The backend container used approximately 1.67 CPU cores on average and nearly two cores at its highest sampled point.
6. PubSub and PostgreSQL also showed meaningful CPU activity and should remain in the monitoring scope.
7. Authentication token creation was the clearest endpoint-level latency outlier.
8. The new test reached 250 virtual users, but sustainable production capacity has not yet been established.

## 10. Limitations

- The test was performed on a local development environment using Windows, WSL2, and Docker, not production infrastructure.
- Host CPU and RAM percentages were manually observed in Windows Task Manager and are approximate.
- Docker resource statistics are periodic samples, not continuous profiling.
- User levels were changed manually through the Locust Web UI.
- The stage request counts and failure counts are cumulative snapshots.
- Additional requests may have completed while containers were stopped and results were downloaded.
- The final CSV aggregate RPS is an average across the recorded run, while the manually recorded stage RPS values are current snapshots.
- The two tests were performed at different times. Background activity and other environmental differences may affect results.
- The new CSV reports zero Locust failures, but this does not independently prove the absence of functional, data-integrity, or untested errors.
- The test does not establish a definitive sustainable capacity or production user limit.

## 11. Test Artifacts

| Artifact | Description |
|---|---|
| Locust CSV export | Endpoint-level and aggregate request statistics |
| Resource monitor log | Periodic WSL and Docker container resource measurements |
| Locust test script | Virtual-user tasks and request behavior |
| Manual stage records | User levels, cumulative counters, current RPS, and Task Manager observations |

## 12. Conclusion

The capacity test was repeated with Gunicorn configured to use two workers. Under the tested workload, the new configuration processed approximately 236,101 requests, with an aggregate throughput of 37.52 RPS, P95 of 2.9 seconds, P99 of 3.7 seconds, and zero recorded failures.

Compared with the previous test, which recorded 115,284 requests, 18.23 RPS, P95 of 8.6 seconds, and P99 of 12 seconds, the new run shows roughly twice the total throughput and substantially lower response-time percentiles.

The backend container's CPU utilization increased to an average of approximately 166.9%, indicating substantial CPU use across the two-worker configuration. The authentication token creation endpoint was the most prominent latency outlier in the endpoint statistics.

The results are encouraging, but they should be treated as a comparison between two test runs rather than proof of a universal capacity limit. The next step is to profile the authentication endpoint and the Django request path, then repeat controlled tests while changing one major variable at a time.
