# Performance Test – BL-003

## 1. Overview

This document records the third performance test execution of the Warelio backend application.

The primary objective of this test was to evaluate the impact of enabling Django persistent database connections and connection health checks while keeping the Gunicorn worker count at two.

The results are compared against BL-002, where the application was running with two Gunicorn workers but without persistent database connections (`CONN_MAX_AGE = 0`).

The main objectives were:

- Evaluate the performance impact of persistent database connections.
- Observe PostgreSQL connection behavior during sustained load.
- Determine whether a separate database connection pool is necessary.
- Evaluate whether `CONN_MAX_AGE = 60` is an appropriate configuration.
- Monitor CPU and memory consumption at both system and container levels.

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
| Total Requests | 224,947 |
| Reported Failures | 0 |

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
| Database Location | Docker Container |
| Network | Shared Docker Bridge Network |
| Request Entry Point | Nginx |
| Application Server | Gunicorn |
| Database | PostgreSQL |

Both Locust and backend services were running on the same physical machine.

No resource isolation was configured between the load generator and backend containers.

### 2.3 Background Applications

The following applications were also recorded in the previous baseline:

- Two PyCharm instances.
- Google Chrome with four open tabs.
- Telegram Desktop.
- VPN client.

These applications shared the available host and WSL2 resources with the testing environment.

## 3. Application Configuration

### 3.1 Backend Stack

The application stack remained unchanged from BL-002.

| Component | Version |
|---|---|
| Python (Backend) | 3.10.22 |
| Django | 5.2.1 |
| Gunicorn | 23.0.0 |
| PostgreSQL | 14.25 |
| RabbitMQ | 3.12.14 |
| Nginx | 1.31.10 |

### 3.2 Gunicorn Configuration

The application server continued to use two Gunicorn workers.

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

The worker configuration remained unchanged from BL-002 to isolate the database configuration as the primary experimental variable.

### 3.3 Database Configuration

Unlike BL-002, persistent database connections and connection health checks were enabled.

The following configuration was added to Django's database settings:

```python
DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': '...',
        'USER': '...',
        'PASSWORD': '...',
        'HOST': '...',
        'PORT': '...',
        'CONN_MAX_AGE': 60,
        'OPTIONS': {
            'application_name': 'warelio-django',
        },
        'CONN_HEALTH_CHECKS': True,
    }
}
```

#### Configuration Details

**CONN_MAX_AGE = 60**

Enables persistent database connections with a maximum connection age of 60 seconds.

Instead of closing a database connection immediately after each request, Django can reuse an existing connection across multiple requests until it reaches its configured maximum age.

Django checks connection age at request boundaries and closes connections when they become obsolete.

**CONN_HEALTH_CHECKS = True**

Enables database connection health checks for reused persistent connections.

Django checks whether an existing connection is still usable and can discard an unhealthy connection rather than continuing to use it.

**application_name = 'warelio-django'**

Assigns an identifiable application name to PostgreSQL connections.

This makes it easier to distinguish Django application connections from other database sessions when monitoring PostgreSQL through `pg_stat_activity`.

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

The P95 value indicates that 95% of recorded requests completed within approximately 680 milliseconds.

The P99 value indicates that 99% of recorded requests completed within approximately 990 milliseconds.

### 4.3 Failure Handling

The Locust CSV reported zero failures during the test.

| Metric | Value |
|---|---:|
| Total Requests | 224,947 |
| Reported Failures | 0 |
| Unexpected Failures | 0 |

The results reflect the failure classification implemented in the Locust test.

A zero failure count does not necessarily mean every business operation resulted in a successful state change.

The original CSV output is preserved without modification.

## 5. Resource Monitoring

Unlike BL-002, continuous resource monitoring was performed during this execution.

The monitoring script collected:

- WSL system memory usage.
- CPU information through `vmstat`.
- Docker container CPU utilization.
- Docker container memory consumption.
- Container network and block I/O statistics.

The resource monitoring log contains approximately 1,279 samples covering the test execution.

### 5.1 Manual Host Resource Observation

Resource utilization was also observed manually using Windows Task Manager.

| Resource | Observed Utilization |
|---|---|
| CPU | Approximately 17%–59% |
| RAM | Approximately 57%–59% |

These values represent host-level observations and should not be interpreted as individual Docker container resource consumption.

### 5.2 WSL System Resource Usage

According to the resource monitoring log:

| Metric | Result |
|---|---:|
| Total WSL Memory | 5.7 GiB |
| Average Used Memory | Approximately 1.15 GiB |
| Peak Used Memory | Approximately 1.2 GiB |
| Average Available Memory | Approximately 4.6 GiB |
| Average CPU User Time | 18.81% |
| Average CPU System Time | 5.92% |
| Average CPU Idle Time | 74.96% |

The average CPU utilization calculated from user and system CPU time was approximately 24.7%.

Note that WSL memory measurements and Windows Task Manager memory utilization represent different measurement scopes.

### 5.3 Docker Container Resource Usage

The following values were calculated from the collected Docker monitoring samples.

| Container | Average CPU | Peak CPU | Average Memory | Peak Memory |
|---|---:|---:|---:|---:|
| dj-warelio | 124.60% | 197.86% | 194.5 MiB | 205.1 MiB |
| warelio-db | 5.01% | 32.65% | 54.4 MiB | 59.2 MiB |
| warelio-pubsub | 31.51% | 204.55% | 160.8 MiB | 210.8 MiB |
| warelio-locust | 8.01% | 15.12% | 95.7 MiB | 107.5 MiB |
| nginx-dj-warelio | 1.95% | 3.44% | 15.5 MiB | 16.5 MiB |

**Note:** Docker CPU percentages can exceed 100% because CPU usage is reported relative to a single CPU core. Values above 100% indicate utilization of more than one core.

### 5.4 Resource Observations

1. The Django container used approximately 194.5 MiB of RAM on average.
2. Django CPU utilization averaged approximately 124.6%, with peaks close to 198%.
3. PostgreSQL had relatively low average CPU utilization of approximately 5%.
4. The PubSub container experienced occasional CPU spikes exceeding 200%.
5. Container memory consumption remained relatively stable throughout the test.
6. No significant WSL memory pressure was observed in the collected samples.

The PubSub container's CPU utilization is worth investigating separately in future experiments.

### 5.5 Comparison with BL-002 Resource Observations

| Resource | BL-002 | BL-003 |
|---|---|---|
| Host CPU | 22%–55%, brief peak at 99% | 17%–59% |
| Host RAM | 42%–55% | 57%–59% |
| Continuous Docker Monitoring | Not available | Available |

Host-level RAM utilization was somewhat higher in BL-003.

However, these observations alone are insufficient to establish a causal relationship between persistent database connections and increased memory consumption.

Per-container monitoring was not available in BL-002, so direct container-level comparisons are not possible.

## 6. PostgreSQL Connection Monitoring

One of the main objectives of BL-003 was to investigate how Django persistent connections behave during sustained concurrent requests.

A separate monitoring script was introduced to periodically query PostgreSQL's `pg_stat_activity` view.

The script collected connection information approximately every five seconds.

### 6.1 Monitoring Results

| Metric | Result |
|---|---:|
| Monitoring Duration | Approximately 2 hours |
| Total Recorded Rows | 4,191 |
| Django Connection Records | 2,789 |
| Monitoring Script Records | 1,401 |
| Unique Django Backend PIDs | 240 |
| Maximum Concurrent Django Connections | 2 |
| Django Idle Observations | 2,768 |
| Django Active Observations | 21 |

The monitoring script used the following application name:

`pg_connection_monitor`

These monitoring connections are separate from the Django application connections.

One additional record had no application name and was not included in the Django connection statistics.

### 6.2 Concurrent Connection Count

The monitoring results showed that:

- A maximum of two Django database connections existed simultaneously.
- Two connections were observed in 1,275 timestamp groups.
- One connection was observed in 239 timestamp groups.

The observed maximum is consistent with the current Gunicorn configuration using two synchronous workers.

Each synchronous worker handles one request at a time and can maintain its own persistent database connection.

Therefore, 100 concurrent Locust users do not necessarily translate into 100 PostgreSQL connections.

### 6.3 Connection States

The recorded Django connection states were:

| State | Observations |
|---|---:|
| idle | 2,768 |
| active | 21 |

Most sampled Django connections were in the `idle` state.

In PostgreSQL, an idle connection means that the database session is still open but is not currently executing a query and is waiting for the client.

This is expected behavior for persistent connections.

These counts represent sampled observations, not the total duration spent in each state.

### 6.4 Connection Lifecycle

A total of 240 unique PostgreSQL backend PIDs were observed during the two-hour monitoring period.

This indicates that database connections were recreated multiple times during the test rather than remaining open for the entire execution.

The observed connection turnover was generally around the one-minute timescale.

However, individual connection lifetimes varied.

This behavior is consistent with Django's persistent connection lifecycle, where connection age is checked at request boundaries rather than by a separate exact-duration timer.

### 6.5 Connection Pool Considerations

Although 100 virtual users were active during the test, PostgreSQL observed at most two simultaneous Django connections.

This is an important distinction between virtual user concurrency and actual database connection concurrency.

The current configuration uses Django persistent connections, not a separate connection pool.

Based on the collected results, there is currently no strong evidence that an external connection pool such as PgBouncer is necessary for this particular workload and deployment configuration.

However, connection requirements may change when:

- The number of Gunicorn workers increases.
- Multiple application instances are introduced.
- Threaded workers are used.
- Other application processes connect to the database.
- Database connection limits become a concern.

Further experiments are required before making a final decision about connection pooling.

## 7. Comparison with Previous Baseline (BL-002)

The following comparison evaluates the performance changes after enabling Django persistent connections and connection health checks.

Both executions used two Gunicorn workers.

| Metric | BL-002 | BL-003 |
|---|---:|---:|
| Gunicorn Workers | 2 | 2 |
| CONN_MAX_AGE | 0 | 60 |
| CONN_HEALTH_CHECKS | False / Default | True |
| Total Requests | 216,228 | 224,947 |
| Requests/sec | 30.19 | 31.35 |
| Average Response Time | 284.67 ms | 179.10 ms |
| P50 | 170 ms | 19 ms |
| P95 | 890 ms | 680 ms |
| P99 | 1,200 ms | 990 ms |
| P99.9 | 1,900 ms | 1,400 ms |
| Failure Count | 0 | 0 |

### 7.1 Performance Changes

Compared with BL-002:

- Total request count increased by approximately 4.03%.
- Throughput increased by approximately 3.86%.
- Average response time decreased by approximately 37.09%.
- P50 response time decreased by approximately 88.82%.
- P95 response time improved by approximately 23.60%.
- P99 response time improved by approximately 17.50%.
- P99.9 response time improved by approximately 26.32%.
- Maximum response time decreased by approximately 65.94%.

These results indicate an improvement in the measured application performance after enabling persistent database connections and connection health checks.

However, these results do not independently prove that persistent connections were responsible for the entire improvement.

Additional controlled experiments are required to isolate the impact of each database configuration setting.

## 8. Endpoints Requiring Further Investigation

Although the overall application performance improved, some endpoints still show relatively high response times.

The following endpoints were identified from the BL-003 Locust statistics.

### 8.1 Authentication Endpoint

**Endpoint:** `POST /auth/jwt/create/`

| Metric | Result |
|---|---:|
| Request Count | 11,686 |
| Average Response Time | 696.36 ms |
| P95 | 1,100 ms |
| P99 | 1,400 ms |
| P99.9 | 1,900 ms |
| Maximum | 2,578.52 ms |

This endpoint remains the slowest endpoint in the application.

Although its average response time improved compared with BL-002, it is still significantly slower than most other endpoints.

Potential areas for investigation:

- Password hashing and verification overhead.
- Authentication-related database queries.
- User lookup and ORM query efficiency.
- Token generation overhead.
- Other synchronous operations performed during authentication.

This endpoint should remain a high-priority candidate for further investigation.

### 8.2 Stock Entry List Endpoint

**Endpoint:** `GET /stockentryvs/`

| Metric | BL-002 | BL-003 |
|---|---:|---:|
| Request Count | 7,265 | 7,513 |
| Average Response Time | 269.18 ms | 172.15 ms |
| P95 | 870 ms | 650 ms |
| P99 | 1,200 ms | 980 ms |

The endpoint showed a noticeable improvement compared with the previous baseline.

However, its tail latency still indicates that some requests take considerably longer than the median.

Potential areas for investigation:

- QuerySet optimization.
- N+1 query problems.
- `select_related()` and `prefetch_related()` usage.
- Pagination and returned dataset size.
- Database indexing.
- Query execution time.

### 8.3 Additional Endpoints

Other endpoints with relatively high average response times include:

| Endpoint | Average | P95 | P99 |
|---|---:|---:|---:|
| POST `/auth/jwt/create/` | 696.36 ms | 1,100 ms | 1,400 ms |
| GET `/stockentryvs/` | 172.15 ms | 650 ms | 980 ms |
| GET `/stock_requstvs/` | 171.55 ms | 650 ms | 960 ms |
| GET `/categoryvs/` | 160.98 ms | 610 ms | 920 ms |
| GET `/projectvs/` | 158.59 ms | 620 ms | 870 ms |

These endpoints are candidates for further investigation rather than confirmed performance bottlenecks.

## 9. Observations and Conclusions

1. The application processed 224,947 requests during the two-hour test.
2. Average throughput increased to approximately 31.35 requests per second.
3. Average response time decreased from approximately 285 ms to 179 ms.
4. P95 response time decreased from 890 ms to 680 ms.
5. P99 response time decreased from 1,200 ms to 990 ms.
6. No Locust failures were reported.
7. Host CPU utilization fluctuated between approximately 17% and 59%.
8. Host RAM utilization fluctuated between approximately 57% and 59%.
9. Continuous Docker resource monitoring was successfully performed.
10. PostgreSQL observed a maximum of two simultaneous Django connections.
11. Most sampled Django connections were idle.
12. A total of 240 unique Django backend PIDs were observed during the monitoring period.
13. Connection turnover occurred repeatedly during the test, consistent with the configured connection lifetime.
14. The Django container had relatively high CPU utilization compared with the PostgreSQL container.
15. The PubSub container experienced occasional CPU spikes.
16. The authentication endpoint remained the most significant response-time investigation candidate.

### Important Limitations

This execution represents a local performance test, not a production capacity benchmark.

The following factors may influence the measurements:

- Shared resources between Locust and backend services.
- Background desktop applications.
- Local Docker networking.
- Database initial state and dataset size.
- Potential differences in system conditions between executions.
- Lack of resource isolation between the load generator and application services.
- Connection monitoring overhead.
- Differences in environmental conditions between baseline executions.

Furthermore, the performance improvements observed in BL-003 cannot be attributed exclusively to `CONN_MAX_AGE`, because persistent connections and connection health checks were introduced together.

## 10. Next Steps

The following experiments and optimizations are planned:

1. Evaluate `CONN_MAX_AGE = 300` under the same load-test configuration.
2. Compare PostgreSQL connection creation frequency across different connection lifetime configurations.
3. Monitor the number of simultaneous database connections as the Gunicorn worker count increases.
4. Investigate whether a separate connection pool is necessary under higher connection concurrency.
5. Investigate the authentication endpoint's response time.
6. Profile the stock entry list endpoint and investigate possible ORM optimizations.
7. Investigate CPU utilization of the PubSub container.
8. Compare two and four Gunicorn workers under identical test conditions.
9. Continue collecting per-container CPU and memory statistics.

All future experiments should document changes to application configuration, infrastructure, database settings, and test scenarios.

## 11. Test Artifacts

| File | Description |
|---|---|
| `README.md` | BL-003 test documentation |
| `Locust_2026-12-18-15h56_locustfile.py_http___nginx-dj-warelio_requests.csv` | Original Locust request statistics |
| `postgres_connections_20261218_192631.csv` | PostgreSQL connection monitoring output |
| `resource_monitor_20261218_192546.log` | Continuous system and Docker resource monitoring output |

Original Locust and monitoring output files must be preserved without modifying their recorded statistics.

## 12. Test Status

| Property | Status |
|---|---|
| Test Execution | Completed |
| Raw Request Statistics | Available |
| Persistent Connections | Enabled |
| Connection Health Checks | Enabled |
| PostgreSQL Connection Monitoring | Completed |
| Docker Resource Monitoring | Completed |
| Performance Comparison with BL-002 | Completed |
| Endpoint Investigation Candidates | Identified |
| Connection Pool Requirement | Further Investigation Needed |
| CONN_MAX_AGE Optimization | Pending |
| Endpoint Optimization | Pending |

**Test Reference:** Baseline_003

**Version:** v1.2

**Date:** 2026-12-18

**Previous Baseline:** Baseline_002