# Performance Test – BL-003

## 1. Overview

This document records the third performance test execution of the Warelio backend application.

The primary objective of this test was to evaluate the impact of Django persistent database connections and connection health checks on application performance.

The results are compared against the previous baseline (BL-002), which was executed using two Gunicorn workers and `CONN_MAX_AGE=0`.

Both tests were conducted in the same local Docker-based environment running inside WSL2.

### Test Summary

| Property | Value |
|---|---|
| Test ID | BL-003 |
| Test Version | v1.2 |
| Test Type | Load Test |
| Test Date | 2026-12-18 |
| Duration | 2 hours |
| Target Users | 100 |
| Spawn Rate | 1 user/second |
| Gunicorn Workers | 2 |
| `CONN_MAX_AGE` | 60 |
| `CONN_HEALTH_CHECKS` | True |
| Total Requests | 224,947 |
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
| Database Location | Docker container |
| Network | Shared Docker Bridge Network |
| Request Entry Point | Nginx |
| Application Server | Gunicorn |

Both Locust and backend services were running on the same physical machine.

The main execution environment and software stack were kept consistent with BL-002.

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

The following versions were retained from the previous baseline:

| Component | Version |
|---|---|
| Python (Backend) | 3.10.22 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
| PostgreSQL | 14.25 |
| RabbitMQ | 3.12.14 |
| Nginx | 1.31.10 |

### 3.2 Gunicorn Configuration

The application server was started using two Gunicorn workers:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

The worker count was kept unchanged compared with BL-002 to make the database connection configuration the main experimental variable.

### 3.3 Django Database Configuration

The database connection configuration was updated as follows:

```python
DATABASES = {
    'default': {
        # Existing database configuration

        'CONN_MAX_AGE': 60,
        'CONN_HEALTH_CHECKS': True,

        'OPTIONS': {
            'application_name': 'warelio-django',
        },
    }
}
```

The main changes compared with BL-002 were:

| Setting | BL-002 | BL-003 |
|---|---|---|
| `CONN_MAX_AGE` | 0 | 60 |
| `CONN_HEALTH_CHECKS` | Not explicitly configured | True |
| `application_name` | Not configured | warelio-django |

`CONN_MAX_AGE=60` allows Django to reuse database connections instead of closing them at the end of every request.

`CONN_HEALTH_CHECKS=True` enables a health check when Django reuses an existing connection during a request.

The `application_name` option identifies Django connections in PostgreSQL monitoring tools.

**Note:** `CONN_MAX_AGE` controls the maximum lifetime of persistent connections. It is not a connection pool and does not guarantee that a connection will remain open for exactly 60 seconds.

### 3.4 Locust Configuration

| Property | Value |
|---|---|
| Locust Version | 2.47.0 |
| Python Version | 3.11.18 |
| Execution Mode | Standalone |
| Target Users | 100 |
| Spawn Rate | 1 user/second |
| Test Duration | 2 hours |

### 3.5 Request Routing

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
| Total Requests | 224,947 |
| Failure Count | 0 |
| Average Response Time | 179.10 ms |
| Median Response Time | 19 ms |
| Minimum Response Time | 2.84 ms |
| Maximum Response Time | 2,661.14 ms |
| P50 | 19 ms |
| P66 | 190 ms |
| P75 | 310 ms |
| P80 | 380 ms |
| P90 | 550 ms |
| P95 | 680 ms |
| P98 | 860 ms |
| P99 | 990 ms |
| P99.9 | 1,400 ms |
| P99.99 | 2,200 ms |
| Requests per Second (Locust) | 31.35 |
| Failures per Second (Locust) | 0 |

### 4.2 Response Time Distribution

| Percentile | Response Time |
|---|---:|
| P50 | 19 ms |
| P66 | 190 ms |
| P75 | 310 ms |
| P80 | 380 ms |
| P90 | 550 ms |
| P95 | 680 ms |
| P98 | 860 ms |
| P99 | 990 ms |
| P99.9 | 1,400 ms |
| P99.99 | 2,200 ms |

The P50 value indicates that approximately half of the recorded requests completed within 19 milliseconds.

The P95 value indicates that 95% of recorded requests completed within approximately 680 milliseconds.

The P99 value indicates that 99% of recorded requests completed within approximately 990 milliseconds.

Although the median response time is relatively low, higher percentiles still indicate that some requests experience considerably higher latency.

### 4.3 Failure Handling

The Locust test implementation handles expected business responses according to the test scenario.

Results:

| Metric | Value |
|---|---:|
| Total Requests | 224,947 |
| Reported Failures | 0 |
| Failures per Second | 0 |
| Unexpected Failures | 0 |

A zero failure count represents the Locust classification under the current test implementation. It does not necessarily mean every business operation resulted in a successful state change.

The original CSV output is preserved without modification.

## 5. Resource Monitoring

Continuous resource monitoring was performed during this execution using a monitoring script.

The monitoring process collected system memory, CPU load, and Docker container resource utilization.

### 5.1 WSL System Resources

| Metric | Result |
|---|---:|
| Total WSL Memory | Approximately 5.7 GiB |
| Average Used Memory | Approximately 1.15 GiB |
| Peak Used Memory | Approximately 1.2 GiB |
| Average Available Memory | Approximately 4.6 GiB |
| Average CPU User Usage | 18.81% |
| Average CPU System Usage | 5.92% |
| Average CPU Idle | 74.96% |

The average CPU utilization calculated from user and system CPU time was approximately 24.73%.

These values represent WSL-level resource measurements, not Windows host resource utilization.

### 5.2 Docker Container Resource Usage

The following table summarizes the average and peak resource usage observed during the test.

| Container | Average CPU | Peak CPU | Average RAM | Peak RAM |
|---|---:|---:|---:|---:|
| `dj-warelio` | 124.60% | 197.86% | 194.5 MiB | 205.1 MiB |
| `warelio-db` | 5.01% | 32.65% | 54.4 MiB | 59.2 MiB |
| `warelio-pubsub` | 31.51% | 204.55% | 160.8 MiB | 210.8 MiB |
| `warelio-locust` | 8.01% | 15.12% | 95.7 MiB | 107.5 MiB |
| `nginx-dj-warelio` | 1.95% | 3.44% | 15.5 MiB | 16.5 MiB |

Docker CPU percentages can exceed 100% because they represent usage across multiple CPU cores.

For example, 124.60% CPU usage represents approximately 1.25 CPU cores.

### 5.3 Resource Observations

- The Django container used an average of approximately 1.25 CPU cores.
- PostgreSQL had relatively low average CPU utilization during the test.
- The PubSub container experienced occasional CPU spikes above 200%.
- Nginx had relatively low CPU and memory consumption.
- Container memory usage remained relatively stable during the test.

### 5.4 Windows Host Resource Observations

Manual observations from Windows Task Manager:

| Resource | Observed Utilization |
|---|---|
| CPU | Approximately 17%–59% |
| RAM | Approximately 57%–59% |

These values represent manual host-level observations and should not be interpreted as continuous measurements.

The host-level measurements and WSL-level measurements have different scopes and should not be directly compared.

## 6. PostgreSQL Connection Monitoring

Continuous PostgreSQL connection monitoring was introduced in BL-003.

The monitoring script periodically collected connection information from `pg_stat_activity`.

### 6.1 Connection Statistics

| Metric | Result |
|---|---:|
| Total CSV Records | 4,191 |
| Django Connection Records | 2,789 |
| Monitoring Connection Records | 1,401 |
| Unique Django Backend PIDs | 240 |
| Maximum Simultaneous Django Connections | 2 |
| Django Idle Records | 2,768 |
| Django Active Records | 21 |

The `application_name` field was used to distinguish Django connections from the monitoring script's own database connection.

The `pg_connection_monitor` connection records belong to the monitoring script and should not be counted as application connections.

### 6.2 Connection Interpretation

The 240 unique backend PIDs represent distinct PostgreSQL sessions observed throughout the approximately two-hour test.

They do not represent 240 simultaneous database connections.

The maximum number of simultaneous Django connections observed was only 2.

This is consistent with the current deployment configuration of two synchronous Gunicorn workers.

With synchronous workers, each worker processes one request at a time and can reuse its database connection.

Therefore, 100 concurrent Locust users do not necessarily require 100 simultaneous PostgreSQL connections.

### 6.3 Connection Lifetime and Reuse

Although `CONN_MAX_AGE=60` enables persistent database connections, the monitoring results show that connections were still replaced during the test.

This is expected because Django checks connection age at request boundaries. The configured maximum age should not be interpreted as an exact wall-clock timer.

The monitoring results provide useful information about connection behavior, but BL-002 did not include equivalent continuous connection monitoring.

Therefore, connection turnover cannot be quantitatively compared between BL-002 and BL-003.

### 6.4 PgBouncer Consideration

Based on the observed maximum of two simultaneous Django connections, there is currently no evidence of connection pressure in this two-worker configuration.

Introducing PgBouncer is not currently justified by the observed connection count alone.

Connection pooling may become more relevant if the application later uses:

- More Gunicorn workers.
- Multiple application instances.
- Threaded workers.
- Higher database connection concurrency.

Further monitoring should be performed before introducing an additional connection management layer.

## 7. Performance Comparison: BL-002 vs BL-003

Both tests used the same main load-test configuration:

- Locust users: 100
- Spawn rate: 1 user/second
- Test duration: 2 hours
- Gunicorn workers: 2
- Backend and Locust: Dockerized and running in WSL2

The main configuration changes were related to Django database connections.

### 7.1 Configuration Comparison

| Setting | BL-002 | BL-003 |
|---|---|---|
| Gunicorn Workers | 2 | 2 |
| `CONN_MAX_AGE` | 0 | 60 |
| `CONN_HEALTH_CHECKS` | Not explicitly configured | True |
| `application_name` | Not configured | warelio-django |

The Gunicorn worker count remained unchanged to keep the application server configuration consistent.

### 7.2 Overall Performance Comparison

| Metric | BL-002 | BL-003 | Change |
|---|---:|---:|---:|
| Total Requests | 216,228 | 224,947 | +4.03% |
| Requests/sec | 30.19 | 31.35 | +3.86% |
| Average Response Time | 284.67 ms | 179.10 ms | -37.09% |
| Failure Count | 0 | 0 | No change |

BL-003 processed approximately 8,719 more requests during the same test duration.

Throughput increased by approximately 3.86%, while average response time decreased by approximately 37.09%.

The main improvement was in response latency rather than throughput.

### 7.3 Response Time Percentile Comparison

| Percentile | BL-002 | BL-003 | Reduction |
|---|---:|---:|---:|
| P50 | 170 ms | 19 ms | 88.82% |
| P66 | 370 ms | 190 ms | 48.65% |
| P75 | 490 ms | 310 ms | 36.73% |
| P80 | 560 ms | 380 ms | 32.14% |
| P90 | 730 ms | 550 ms | 24.66% |
| P95 | 890 ms | 680 ms | 23.60% |
| P98 | 1,100 ms | 860 ms | 21.82% |
| P99 | 1,200 ms | 990 ms | 17.50% |
| P99.9 | 1,900 ms | 1,400 ms | 26.32% |
| Maximum | 7,813.79 ms | 2,661.14 ms | 65.94% |

The percentile results show improvements across the response-time distribution.

The median response time decreased significantly, and higher percentiles also improved.

This indicates that the improvement was not limited to fast requests; slower requests generally became faster as well.

However, P99 is still close to one second, so there is room for further optimization.

### 7.4 Endpoint Comparison

The following endpoints have comparable measurements available from both baselines.

| Endpoint | Metric | BL-002 | BL-003 | Reduction |
|---|---|---:|---:|---:|
| `POST /auth/jwt/create/` | Average | 826.03 ms | 696.36 ms | 15.70% |
| `POST /auth/jwt/create/` | P95 | 1,300 ms | 1,100 ms | 15.38% |
| `POST /auth/jwt/create/` | P99 | 1,700 ms | 1,400 ms | 17.65% |
| `GET /stockentryvs/` | Average | 269.18 ms | 172.15 ms | 36.04% |
| `GET /stockentryvs/` | P95 | 870 ms | 650 ms | 25.29% |
| `GET /stockentryvs/` | P99 | 1,200 ms | 980 ms | 18.33% |
| `POST /stock_requstvs/create` | Average | 267.86 ms | 143.33 ms | 46.51% |
| `POST /stock_requstvs/create` | P95 | 850 ms | 560 ms | 34.12% |
| `POST /stock_requstvs/create` | P99 | 1,100 ms | 950 ms | 13.64% |
| `DELETE /productvs/delete` | Average | 260.72 ms | 139.97 ms | 46.32% |
| `DELETE /productvs/delete` | P95 | 860 ms | 580 ms | 32.56% |
| `DELETE /productvs/delete` | P99 | 1,200 ms | 830 ms | 30.83% |
| `GET /projectvs/` | Average | 266.10 ms | 158.59 ms | 40.40% |
| `GET /projectvs/` | P95 | 820 ms | 620 ms | 24.39% |
| `GET /projectvs/` | P99 | 1,100 ms | 870 ms | 20.91% |
| `POST /stock_requstvs/create/invalid` | Average | 270.16 ms | 145.03 ms | 46.32% |
| `POST /stock_requstvs/create/invalid` | P95 | 870 ms | 560 ms | 35.63% |
| `POST /stock_requstvs/create/invalid` | P99 | 1,300 ms | 750 ms | 42.31% |
| `PATCH /stock_requstvs_item/update` | Average | 262.73 ms | 144.57 ms | 44.98% |
| `PATCH /stock_requstvs_item/update` | P95 | 860 ms | 580 ms | 32.56% |
| `PATCH /stock_requstvs_item/update` | P99 | 1,200 ms | 930 ms | 22.50% |

The endpoint comparison shows improvements in both average and higher-percentile response times.

The largest average response-time reductions among the listed endpoints were observed in:

- Stock Request Create.
- Product Delete.
- Stock Request Create (Invalid).
- Stock Request Item Update.
- Project List.

The authentication endpoint also improved, but it remains noticeably slower than the other endpoints.

These results identify response-time improvements but do not establish the underlying cause of each improvement.

### 7.5 System Resource Comparison

Manual Windows Task Manager observations:

| Resource | BL-002 | BL-003 |
|---|---:|---:|
| CPU | 22%–55%, with a brief spike to 99% | 17%–59% |
| RAM | 42%–55% | 57%–59% |

CPU usage was within a broadly similar range in both tests.

The recorded RAM usage was higher during BL-003.

These values are manual observations rather than continuous measurements, so they should not be treated as precise averages.

Continuous Docker resource monitoring was only available in BL-003. Therefore, a direct comparison of per-container CPU and memory consumption is not available.

### 7.6 PostgreSQL Connection Comparison

PostgreSQL connection monitoring was introduced in BL-003.

Since BL-002 did not include equivalent monitoring, the following metrics cannot be directly compared between the two baselines:

- Number of unique PostgreSQL backend PIDs.
- Maximum simultaneous Django connections.
- Connection lifetime.
- Connection turnover.
- Active and idle connection distribution.

The BL-003 monitoring results showed a maximum of two simultaneous Django connections during the test.

This does not provide evidence of connection pressure in the current two-worker configuration.

## 8. Endpoints Requiring Further Investigation

Although the overall application performance improved, some endpoints still show relatively high response times.

### 8.1 Authentication Endpoint

**Endpoint:** `POST /auth/jwt/create/`

| Metric | BL-003 |
|---|---:|
| Request Count | 11,686 |
| Average Response Time | 696.36 ms |
| P95 | 1,100 ms |
| P99 | 1,400 ms |
| P99.9 | 1,900 ms |
| Maximum | 2,578.52 ms |

This endpoint has the highest average response time among the tested endpoints.

Potential areas for investigation:

- Password hashing and verification overhead.
- Authentication-related database queries.
- User lookup and ORM query efficiency.
- Token generation overhead.
- Other synchronous operations performed during authentication.

This endpoint should remain the first priority for further performance investigation.

### 8.2 Stock Entry List Endpoint

**Endpoint:** `GET /stockentryvs/`

| Metric | BL-003 |
|---|---:|
| Request Count | 7,513 |
| Average Response Time | 172.15 ms |
| P95 | 650 ms |
| P99 | 980 ms |
| P99.9 | 1,500 ms |
| Maximum | 2,661.14 ms |

Although its average response time improved compared with BL-002, its higher percentiles indicate that some requests still experience considerably higher latency.

Potential areas for investigation:

- QuerySet optimization.
- N+1 query problems.
- `select_related()` and `prefetch_related()` usage.
- Pagination and returned dataset size.
- Database indexing.
- Query execution time.

This endpoint remains a good candidate for database and ORM optimization.

### 8.3 Additional Endpoints to Review

| Endpoint | Average | P95 | P99 |
|---|---:|---:|---:|
| POST `/stock_requstvs/` | 171.55 ms | 650 ms | 960 ms |
| GET `/categoryvs/` | 160.98 ms | 610 ms | 920 ms |
| GET `/projectvs/` | 158.59 ms | 620 ms | 870 ms |
| GET `/stock_requstvs/` | 171.55 ms | 650 ms | 960 ms |

These endpoints should be reviewed based on their actual application usage and query execution behavior.

**Note:** Locust response-time statistics do not directly measure CPU or memory consumption per endpoint. The listed endpoints are identified based on latency, not resource utilization.

## 9. Observations and Conclusions

1. The application processed 224,947 requests during the two-hour test.
2. Average throughput increased to approximately 31.35 requests per second.
3. Average response time decreased to approximately 179.10 milliseconds.
4. P50 response time decreased from 170 ms to 19 ms.
5. P95 response time decreased from 890 ms to 680 ms.
6. P99 response time decreased from 1,200 ms to 990 ms.
7. Maximum response time decreased from approximately 7.81 seconds to 2.66 seconds.
8. No unexpected Locust failures were reported.
9. The Django container used an average of approximately 1.25 CPU cores.
10. PostgreSQL had relatively low average CPU utilization during the test.
11. The PubSub container experienced occasional CPU spikes above 200%.
12. The maximum number of simultaneous Django database connections observed was 2.
13. The authentication endpoint remained noticeably slower than most other endpoints.
14. The Stock Entry List endpoint still shows higher tail latency and should be reviewed for possible ORM and database optimization opportunities.

### 9.1 Overall Performance Assessment

Compared with BL-002, BL-003 showed improvements in the main Locust performance metrics.

The most significant improvement was in response latency rather than throughput.

The results are consistent with a positive effect from the database connection configuration changes.

However, `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` were changed together. Therefore, their individual effects cannot be isolated from this comparison.

The `application_name` setting improves connection identification and monitoring, but does not itself provide a performance improvement.

### 9.2 Important Limitations

This execution represents a local performance test, not a production capacity benchmark.

The following factors should be considered when interpreting the results:

- Shared resources between Locust and backend services.
- Background desktop applications.
- No resource isolation between load generator and backend containers.
- Local Docker networking.
- Database initial state and dataset size.
- Potential differences in system conditions between executions.
- No continuous Docker resource measurements in BL-002.
- No PostgreSQL connection monitoring in BL-002.
- `CONN_MAX_AGE` and `CONN_HEALTH_CHECKS` were changed together.

The observed improvements should not be attributed exclusively to `CONN_MAX_AGE=60` without further controlled experiments.

## 10. Next Steps

The following experiments and optimizations are planned:

1. Repeat BL-003 under the same conditions to evaluate result consistency.
2. Evaluate `CONN_MAX_AGE=300` while keeping other database settings unchanged.
3. Compare PostgreSQL connection turnover between different `CONN_MAX_AGE` values.
4. Continue monitoring Docker container CPU and memory utilization.
5. Investigate the authentication endpoint's response time.
6. Profile the Stock Entry List endpoint and investigate possible ORM optimizations.
7. Investigate slow database queries and potential indexing improvements.
8. Evaluate whether increasing Gunicorn workers changes database connection concurrency and resource utilization.
9. Consider PgBouncer only if future tests demonstrate a need for connection pooling.

All future experiments should document any changes to application configuration, infrastructure, database state, and test scenarios.

## 11. Test Artifacts

| File | Description |
|---|---|
| `README.md` | BL-003 test documentation |
| `Locust_2026-12-18-15h56_locustfile.py_http___nginx-dj-warelio_requests.csv` | Original Locust request statistics |
| `postgres_connections_20261218_192631.csv` | PostgreSQL connection monitoring results |
| `resource_monitor_20261218_192546.log` | System and Docker resource monitoring log |
| `screenshots/` | Locust UI screenshots and supporting evidence |

Original Locust output and monitoring files should be preserved without modifying their recorded data.

## 12. Test Status

| Property | Status |
|---|---|
| Test Execution | Completed |
| Raw Request Statistics | Available |
| Business Failure Classification | Updated |
| Performance Comparison with BL-002 | Completed |
| Endpoint Investigation Candidates | Identified |
| Manual Host Resource Observation | Available |
| Continuous Docker Resource Monitoring | Completed |
| PostgreSQL Connection Monitoring | Completed |
| Persistent Connection Configuration | Tested |
| `CONN_MAX_AGE=300` Experiment | Planned |
| Endpoint Optimization | Pending |

**Test Reference:** Baseline_003

**Version:** v1.2

**Date:** 2026-12-18

**Previous Baseline:** Baseline_002