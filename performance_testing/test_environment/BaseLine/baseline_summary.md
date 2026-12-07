# Warelio – Performance Testing and Optimization Plan

## 1. Overview

This document describes the initial performance baseline of the Warelio backend, the observations collected during the tests, and the proposed workflow for identifying and optimizing performance bottlenecks.

The objective is not simply to increase the maximum number of concurrent users. It is to understand how the application behaves under different workloads, identify expensive operations, and measure the impact of each optimization.

The optimization process will follow this cycle:

1. Establish a reproducible baseline.
2. Identify potential bottlenecks.
3. Profile the application.
4. Introduce one optimization at a time.
5. Repeat the relevant tests.
6. Compare the results against the baseline.

---

# 2. Initial Performance Baseline

Four different performance tests have been performed.

| Test | Configuration | Duration | Final RPS | Final P95 |
|---|---|---:|---:|---:|
| Load Test | 100 users | 2 hours | 19.84 | 4.4 s |
| Capacity Test | 100–250 users | 1h 45m | 18.23 | 8.6 s |
| Stress Test | 150–450 users | 2h 10m | 19.985 | 15 s |
| Spike Test | Up to 300 users | 12 min | 8.54 | 60 s |

*Values are taken from the final aggregated Locust reports. Stage-level results are documented separately.*

## 2.1 Key Observations

### Load Test

- 100 concurrent users were maintained for two hours.
- Approximately 19.84 requests per second were processed.
- P95 response time was 4.4 seconds.
- All reported failures were expected HTTP 401 business responses.

### Capacity Test

- Concurrency increased gradually from 100 to 250 users.
- Throughput reached approximately 22 RPS around 200–250 users.
- Increasing concurrency beyond this point did not produce a significant throughput improvement.
- The final aggregated P95 was 8.6 seconds.

### Stress Test

- Concurrency increased from 150 to 450 users.
- The highest observed throughput was 27.9 RPS at 350 users.
- Throughput subsequently decreased as concurrency increased.
- The backend container consistently showed relatively high CPU utilization.
- The final aggregated P95 was 15 seconds.

### Spike Test

- Concurrency increased suddenly from 30 to 300 users.
- Significant latency degradation occurred.
- HTTP 504 Gateway Timeout responses were recorded.
- Performance did not immediately recover after reducing concurrency.

## 2.2 Resource Monitoring Findings

The Django backend container showed the highest CPU utilization among the monitored containers.

| Container | Approximate Average CPU |
|---|---:|
| Django Backend | 85–91% |
| PubSub | 16–29% |
| PostgreSQL | 10–16% |
| Nginx | 0.7–1.3% |
| Locust | 3.3–5.9% |

These measurements make Django request processing and Gunicorn configuration important areas for further investigation.

However, CPU utilization alone does not identify the exact bottleneck.

Database query execution, connection waiting, application-level processing, and messaging operations still need to be investigated.

## 2.3 Baseline Limitations

- Locust and the backend shared the same physical machine.
- The environment used WSL2 and Docker.
- Background desktop applications were running.
- The initial Gunicorn configuration used default settings.
- Resource monitoring was not available for every test.
- Some stage-level Locust statistics were cumulative snapshots rather than independent measurements.
- The initial database dataset was relatively small.
- Some expected business responses were initially classified as Locust failures.

The results should therefore be considered a local development baseline, not a production capacity measurement.

---

# 3. Gunicorn Workers and Synchronous Django

## 3.1 Does Increasing Gunicorn Workers Make Django Asynchronous?

No.

Django does not automatically become asynchronous when the number of Gunicorn workers increases.

However, increasing the number of workers allows multiple requests to be processed simultaneously.

The important distinction is between concurrency inside one worker and concurrency across multiple workers.

With the default Gunicorn configuration:

- Worker class: `sync`
- Number of workers: `1`

A synchronous worker processes one request at a time.

For example, consider three incoming requests:

```text
Single Sync Worker

Request A ---- Processing ---- Completed
Request B                       ---- Processing ---- Completed
Request C                                              ---- Processing ---- Completed
```

The requests are processed sequentially by that worker.

Now consider two workers:

```text
Two Sync Workers

Worker 1: Request A ---- Processing ---- Completed

Worker 2: Request B ---- Processing ---- Completed
          Request C                       ---- Processing ---- Completed
```

Two requests can now be processed simultaneously.

Each worker is still synchronous, but the application can handle multiple requests concurrently through separate processes.

This is the main reason why increasing the worker count can improve throughput even when the Django application itself is synchronous.

## 3.2 Why Does This Matter?

Suppose a request takes one second to complete.

With one synchronous worker, that worker can complete approximately one such request per second under idealized conditions.

With two workers, the application can potentially complete approximately two such requests per second.

This is only an illustrative example. Actual throughput depends on CPU time, I/O waiting, database connections, request complexity, and other constraints.

Increasing workers does not guarantee a linear performance improvement.

It can also increase:

- Memory consumption.
- Database connection usage.
- CPU contention.
- Context switching.
- Pressure on shared resources.

## 3.3 Proposed Gunicorn Experiment

The current command is:

```bash
gunicorn dj_warelio.wsgi:application -b 0.0.0.0:8001
```

The default configuration uses one synchronous worker.

The first experiment will use two workers:

```bash
gunicorn dj_warelio.wsgi:application \
    -b 0.0.0.0:8001 \
    --workers 2
```

The experiment should change only the worker count.

The following metrics should be compared:

- Requests per second.
- Average response time.
- Median response time.
- P95 and P99 response times.
- Backend CPU utilization.
- Backend memory consumption.
- Unexpected failure rate.

If the results improve, additional worker configurations can be tested.

The optimal worker count must be determined experimentally rather than assumed.

**Important:** Multiple workers are independent processes. Each process may establish its own database connections. Database connection usage should therefore be monitored when increasing the worker count.

---

# 4. Application Profiling

The next step is to identify which parts of the Django application consume the most execution time.

Profiling should be performed before making code-level optimizations.

## 4.1 Recommended Profiling Tools

| Tool | Main Purpose | Recommended Usage |
|---|---|---|
| Pyinstrument | Python execution profiling | Inspect individual Django requests |
| Django Silk | Request and SQL query inspection | Investigate slow endpoints and database queries |
| Scalene | CPU and memory profiling | Investigate expensive Python code and memory allocation |

### Pyinstrument

Pyinstrument is a Python profiler that samples the execution stack and presents an execution-time breakdown.

It is a good starting point for investigating individual Django requests.

Documentation:

https://pyinstrument.readthedocs.io/

### Django Silk

Django Silk provides a Django interface for inspecting HTTP requests, execution time, and database queries.

It is especially useful for identifying:

- Slow SQL queries.
- Excessive query counts.
- Expensive request processing.
- Database time versus overall request time.

Documentation:

https://silk.readthedocs.io/

### Scalene

Scalene provides CPU and memory profiling information.

It can help identify:

- CPU-intensive Python functions.
- Expensive lines of code.
- Memory allocation patterns.
- Potential memory-related problems.

Documentation:

https://github.com/plasma-umass/scalene

## 4.2 Recommended First Tool: Pyinstrument

Install Pyinstrument in the backend environment:

```bash
pip install pyinstrument
```

Add its middleware to Django's `settings.py`:

```python
MIDDLEWARE = [
    # Existing middleware...

    "pyinstrument.middleware.ProfilerMiddleware",

    # Remaining middleware...
]
```

For the first experiment, use a dedicated local profiling environment.

Then add the following configuration:

```python
PYINSTRUMENT_PROFILE_DIR = "profiles"
```

This allows profiling output to be saved as HTML files.

Alternatively, profile an individual request by adding `?profile` to its URL.

For example:

```text
http://localhost:8001/productvs/?profile
```

The profiler will produce a report showing where execution time was spent.

For API endpoints that already have query parameters, use the appropriate URL with `&profile` instead.

## 4.3 How to Interpret a Profiling Report

Suppose a report shows:

```text
Request
|
+-- Authentication
|
+-- ViewSet
|   |
|   +-- Database Query
|   |
|   +-- Serializer
|   |   |
|   |   +-- Related Object Access
|   |   +-- Python Processing
|   |
|   +-- Response Construction
|
+-- Middleware
```

The purpose is to identify which parts contribute most to the total execution time.

For example:

- If serialization consumes significant time, inspect serializer methods and nested serializers.
- If database access consumes significant time, inspect query execution and query counts.
- If Python processing consumes significant CPU time, inspect loops and expensive operations.
- If a request spends a significant amount of time waiting for external services, investigate those dependencies.

A profiler result should guide the next investigation, not automatically dictate the optimization.

## 4.4 Using Django Silk

Install:

```bash
pip install django-silk
```

Add Silk to `INSTALLED_APPS`:

```python
INSTALLED_APPS = [
    # Existing applications...
    "silk",
]
```

Add its middleware:

```python
MIDDLEWARE = [
    # Existing middleware...

    "silk.middleware.SilkyMiddleware",

    # Remaining middleware...
]
```

Add the Silk URL configuration:

```python
from django.urls import include, path

urlpatterns = [
    # Existing URLs...

    path("silk/", include("silk.urls", namespace="silk")),
]
```

Run migrations:

```bash
python manage.py migrate
```

Open:

```text
http://localhost:8001/silk/
```

Silk provides information about recorded requests and database queries.

Use it to investigate query count, query duration, and individual SQL statements.

**Important:** Profiling middleware introduces additional overhead and may store request or query information. Use it in a local development environment with test data, and do not leave it enabled during normal baseline measurements.

## 4.5 Should All Four Performance Tests Be Repeated With Profiling Enabled?

No.

Profiling and benchmarking should be treated as separate activities.

Profilers introduce overhead, which can change response times and resource consumption.

The recommended workflow is:

1. Run the normal Load Test without profiling.
2. Identify slow endpoints from Locust statistics.
3. Enable profiling temporarily.
4. Send representative requests to the selected endpoints.
5. Inspect the profiling reports.
6. Identify potential optimization targets.
7. Disable profiling.
8. Implement one optimization.
9. Repeat the normal performance tests without profiling.

A profiling run is for understanding application behavior, not for establishing a new performance baseline.

---

# 5. RabbitMQ Publisher and Subscriber Testing

The initial performance tests primarily measured the application's HTTP request path.

The PubSub component also needs to be investigated, but it is important to distinguish between two different testing objectives.

## 5.1 End-to-End Application Testing

If an HTTP request triggers a RabbitMQ publish operation, the existing Locust workload may already exercise the publisher indirectly.

For example:

```text
Locust
   |
   v
Django API
   |
   v
Publisher
   |
   v
RabbitMQ
   |
   v
Subscriber
   |
   v
Business Processing
```

If a tested endpoint publishes a message, the existing API workload can generate messaging traffic.

However, this does not automatically prove that the subscriber is processing messages correctly or keeping up with the incoming message rate.

## 5.2 Dedicated Publisher Testing

A dedicated publisher test should measure:

- Messages published per second.
- Publishing success rate.
- Publishing latency.
- Message size.
- Publisher connection behavior.
- Broker resource utilization.

If the publisher is accessible through an HTTP endpoint, Locust can generate requests through that endpoint.

If the publisher is a Python component that communicates directly with RabbitMQ, a separate producer test may be more appropriate.

## 5.3 Dedicated Subscriber Testing

A subscriber is not an HTTP endpoint, so it cannot necessarily be tested directly with a normal Locust HTTP user.

Instead, generate messages and measure how the subscriber processes them.

Important metrics include:

- Messages Ready.
- Messages Unacknowledged.
- Messages Acknowledged per second.
- Message processing time.
- Consumer count.
- Failed message count.
- Retry count.
- Dead-letter queue size.
- Queue growth over time.

The most important question is whether the subscriber can process messages at least as quickly as the publisher produces them under the intended workload.

## 5.4 Recommended Testing Strategy

Use three separate perspectives:

| Test | Objective |
|---|---|
| API Load Test | Measure normal HTTP request performance |
| Publisher Load Test | Measure message publishing behavior |
| Consumer Processing Test | Measure message processing throughput and backlog |

Finally, perform an end-to-end test that verifies the complete business workflow.

For example, send a request that publishes a message and verify that the expected subscriber-side business operation eventually completes.

**Important:** Do not immediately create independent Locust users for every publisher and subscriber component. First inspect how the components communicate and where they are invoked in the application.

---

# 6. Windows vs. WSL2 Performance Differences

During development, the application initially ran directly on Windows.

The observed behavior changed after moving the backend and Locust into WSL2 and Docker.

Two important differences were noticed:

1. The application could run much longer under the same nominal 100-user workload.
2. P50, P95, and P99 response times became significantly higher.

These observations are important, but they do not prove that WSL2 is inherently slower or faster.

## 6.1 Why Did the WSL2 Environment Run Longer?

Several factors may explain the improved stability.

### Environment Isolation

Docker containers provide a more consistent runtime environment.

The backend and supporting services run inside a controlled Linux environment rather than relying on a collection of separate Windows processes.

### Process and Runtime Differences

The Linux and Windows environments may differ in:

- Process scheduling.
- Python execution environment.
- Database execution.
- Networking.
- File-system access.
- Resource allocation.

### Different Resource Competition

When the backend and Locust run together on Windows, they compete for the same host resources.

The Docker and WSL2 environment may change how those resources are used and scheduled.

This does not mean Docker automatically makes an application faster.

## 6.2 Why Did Response Times Increase?

A more stable test environment does not necessarily produce faster responses.

Possible explanations include:

- Different application or database configurations.
- Different database state.
- Different request workload.
- Different process concurrency.
- Different CPU scheduling behavior.
- Docker networking overhead.
- File-system performance differences.
- Resource contention between the load generator and backend.

One additional consideration is the location of project files.

For WSL2 workloads, keeping frequently accessed Linux project files inside the WSL Linux filesystem is generally preferable to running them directly from a Windows-mounted directory such as `/mnt/c`.

File-system access patterns can affect performance, particularly when applications perform many small file operations.

## 6.3 A Proper Windows vs. WSL2 Comparison

To understand the difference, run a controlled experiment.

Keep the following identical:

- Git commit.
- Python version.
- Django version.
- Database version.
- Database seed data.
- Gunicorn configuration.
- Locust version.
- Locust user count.
- Spawn rate.
- Test duration.
- Task weights.
- Wait-time configuration.
- Request sequence.

Run the same test in both environments.

Record:

| Metric | Windows | WSL2 |
|---|---:|---:|
| Average Response Time | | |
| P50 | | |
| P95 | | |
| P99 | | |
| RPS | | |
| Failure Rate | | |
| Backend CPU | | |
| Backend Memory | | |

Do not compare tests with different configurations and attribute every difference to the operating system.

## 6.4 Why Is JWT Creation Slow?

The endpoint:

```text
POST /auth/jwt/create/
```

deserves a separate investigation.

A common misconception is that JWT creation time is entirely spent generating and signing the token.

In a typical Django REST Framework Simple JWT authentication flow, the request also performs user authentication.

This includes password verification.

Django password verification is intentionally computationally expensive to make brute-force password attacks more difficult.

For example, with the PBKDF2 password hasher, password verification requires repeated cryptographic operations.

Consequently, a significant portion of the endpoint's execution time may come from password verification rather than JWT signing.

Using Simple JWT does not remove this password verification cost.

### Recommended Investigation

Measure these operations separately:

1. User lookup.
2. Password verification.
3. JWT generation and signing.
4. Complete authentication request.

Use Pyinstrument to inspect the authentication request.

Also compare the execution time of:

- JWT creation.
- JWT refresh.
- An authenticated endpoint that does not perform password verification.

If JWT creation is much slower than refresh, password verification becomes an important area to investigate.

Do not reduce the password hashing work factor merely to improve benchmark results. It is a security control, not an ordinary performance setting.

Also check the configured password hasher and the CPU resources available to the backend container.

The actual cause must be established through measurement.

---

# 7. Automating Locust Tests

The initial tests were controlled manually through the Locust Web UI.

For example:

1. Start the test with 100 users.
2. Wait for 20 minutes.
3. Edit the user count.
4. Increase concurrency to 300.
5. Wait for another period.
6. Repeat for subsequent stages.
7. Monitor Task Manager and manually record resource usage.

This is a valid exploratory testing method.

It is useful when learning Locust or investigating a system interactively.

However, it is not ideal for reproducible performance testing.

## 7.1 Why Automate the Tests?

Manual testing introduces several sources of measurement variation:

- Stage transitions may not occur at exactly the intended time.
- Manual observations may be delayed.
- CPU and memory samples may be missed.
- It is difficult to repeat the exact same workload.
- Cumulative statistics can make individual stages difficult to analyze.
- Human observation cannot reliably capture short resource spikes.

Professional performance testing generally uses automated workload execution and automated metric collection.

The goal is to make the experiment repeatable and its results measurable.

## 7.2 Locust Headless Mode

Locust can run without its Web UI.

For a fixed 100-user Load Test:

```bash
locust \
    -f locustfile.py \
    --headless \
    -u 100 \
    -r 1 \
    -t 2h \
    --csv performance-results/load-test \
    --csv-full-history \
    --html performance-results/load-test.html
```

Parameters:

| Argument | Meaning |
|---|---|
| `-f` | Locust test file |
| `--headless` | Run without the Web UI |
| `-u` | Target number of users |
| `-r` | Spawn rate |
| `-t` | Test duration |
| `--csv` | Output CSV file prefix |
| `--csv-full-history` | Save detailed history for individual request entries |
| `--html` | Generate an HTML report |

The test automatically starts, runs for the configured duration, and stops.

Locust produces statistics and history files that can be used for later analysis.

## 7.3 Automating Multi-Stage Tests With LoadTestShape

Locust provides a `LoadTestShape` class for defining custom load patterns.

It can automatically control:

- User count.
- Spawn rate.
- Stage duration.
- Ramp-up.
- Ramp-down.
- Test termination.

Example:

```python
from locust import LoadTestShape


class WarelioStressShape(LoadTestShape):

    stages = [
        {
            "duration": 120,
            "users": 100,
            "spawn_rate": 5,
        },
        {
            "duration": 300,
            "users": 150,
            "spawn_rate": 2,
        },
        {
            "duration": 480,
            "users": 200,
            "spawn_rate": 2,
        },
        {
            "duration": 660,
            "users": 250,
            "spawn_rate": 3,
        },
        {
            "duration": 840,
            "users": 300,
            "spawn_rate": 3,
        },
    ]

    def tick(self):

        run_time = self.get_run_time()

        for stage in self.stages:

            if run_time < stage["duration"]:

                return (
                    stage["users"],
                    stage["spawn_rate"],
                )

        return None
```

The durations in this example are cumulative elapsed times.

For example:

- First stage ends at 120 seconds.
- Second stage ends at 300 seconds.
- Third stage ends at 480 seconds.
- Fourth stage ends at 660 seconds.
- Fifth stage ends at 840 seconds.

The shape automatically advances through the stages and stops when the final duration is reached.

This example is illustrative. The final stages should be adjusted to match the intended experiment.

When a custom load shape is defined, Locust controls the user count and spawn rate through that class.

Run it using:

```bash
locust \
    -f locustfile.py \
    --headless \
    --csv performance-results/stress-test \
    --csv-full-history \
    --html performance-results/stress-test.html
```

A custom shape can also be created for Spike Tests.

For example:

```text
30 users
   |
   | Gradual baseline
   v
300 users
   |
   | Sudden increase
   v
300 users
   |
   | Sustained spike
   v
30 users
   |
   | Recovery observation
   v
Test completed
```

The advantage is that every stage transition is controlled by the test definition rather than a manual UI action.

## 7.4 Why Keep the Web UI?

Headless mode is not a replacement for the Web UI in every situation.

The Web UI is useful for:

- Exploratory tests.
- Debugging Locust scripts.
- Watching live request statistics.
- Investigating unexpected behavior.
- Trying different workloads interactively.

Headless mode is more appropriate for repeatable baseline tests and automated experiments.

Both methods are useful.

---

# 8. Automated Resource Monitoring

Resource measurements should also be automated.

Manually observing Task Manager and recording CPU and RAM values is useful for initial investigation, but it is not sufficiently precise for repeatable benchmarking.

The monitoring process should record metrics at fixed intervals.

## 8.1 Docker Container Monitoring

Docker provides the `docker stats` command.

Example:

```bash
docker stats
```

For a single snapshot:

```bash
docker stats --no-stream
```

To collect periodic measurements automatically, create:

`monitor-docker.sh`

```bash
#!/bin/bash

OUTPUT="docker-resource-usage.csv"

echo "timestamp,container,cpu,memory,memory_percent,network_io,block_io" > "$OUTPUT"

while true
do

    TIMESTAMP=$(date -Iseconds)

    docker stats --no-stream \
        --format '{{.Name}},{{.CPUPerc}},{{.MemUsage}},{{.MemPerc}},{{.NetIO}},{{.BlockIO}}' \
        | while IFS= read -r LINE
        do
            echo "$TIMESTAMP,$LINE" >> "$OUTPUT"
        done

    sleep 5

done
```

Run:

```bash
chmod +x monitor-docker.sh

./monitor-docker.sh
```

This records a resource snapshot approximately every five seconds.

Stop the monitoring process after the test.

The resulting CSV can be used to calculate:

- Average CPU usage.
- Maximum CPU usage.
- Average memory usage.
- Maximum memory usage.
- Resource changes during different load stages.

## 8.2 WSL Resource Monitoring

Useful Linux tools include:

| Tool | Purpose |
|---|---|
| `vmstat` | Memory, CPU, and system activity |
| `pidstat` | Process-level resource utilization |
| `mpstat` | CPU utilization by processor |
| `iostat` | Disk I/O statistics |

These tools are available through the `sysstat` package on Ubuntu.

Install:

```bash
sudo apt update

sudo apt install sysstat
```

Examples:

```bash
vmstat 5
```

```bash
pidstat -rud 5
```

```bash
mpstat -P ALL 5
```

```bash
iostat -xz 5
```

These commands provide periodic measurements rather than relying on manual snapshots.

For Windows host-level monitoring, Windows Performance Monitor can collect CPU, memory, disk, and process counters.

## 8.3 Prometheus, cAdvisor, and Grafana

For a more complete monitoring environment, consider:

- Prometheus: metrics collection and storage.
- cAdvisor: Docker container resource metrics.
- Grafana: dashboards and visualization.

Architecture:

```text
Docker Containers
       |
       v
    cAdvisor
       |
       v
   Prometheus
       |
       v
    Grafana
```

This provides time-series resource measurements that can be compared with Locust's request statistics.

For the initial optimization experiments, a simple CSV monitoring script is sufficient. A full monitoring stack can be introduced later.

---

# 9. Recommended Optimization Priorities

The following priorities are based on the observations from the initial tests.

They are investigation priorities, not confirmed root causes.

| Priority | Area | Reason |
|---|---|---|
| 1 | Gunicorn configuration | Default configuration uses one synchronous worker |
| 2 | Django request profiling | Backend container showed high CPU utilization |
| 3 | Database query analysis | Query time and query count have not been investigated sufficiently |
| 4 | RabbitMQ monitoring | Publisher and subscriber behavior needs separate measurement |
| 5 | Environment monitoring | Locust and backend share the same physical machine |

## 9.1 Gunicorn

Test two workers against the existing single-worker configuration.

Do not change other application settings during this experiment.

## 9.2 Django Views and Serializers

Investigate:

- Expensive serializer methods.
- Nested serializers.
- Repeated object access.
- N+1 query patterns.
- Unnecessary Python loops.
- Expensive business logic.
- Repeated calculations.

## 9.3 PostgreSQL

Investigate:

- Query execution time.
- Query count per endpoint.
- Missing or ineffective indexes.
- Connection usage.
- Locks and waiting.
- Slow queries.

`pg_stat_statements` can help identify frequently executed and expensive SQL statements.

## 9.4 RabbitMQ

Investigate:

- Queue depth.
- Consumer count.
- Publish rate.
- Acknowledgement rate.
- Unacknowledged messages.
- Message processing duration.
- Retry and dead-letter behavior.

---

# 10. Recommended Workflow

The optimization process should follow a controlled sequence.

| Step | Action | Purpose |
|---|---|---|
| 1 | Review Locust scripts | Verify workload and failure classification |
| 2 | Run a clean Load Test | Establish a reproducible baseline |
| 3 | Test Gunicorn with two workers | Measure the effect of worker concurrency |
| 4 | Compare results | Determine whether the change improved performance |
| 5 | Profile selected Django endpoints | Identify expensive execution paths |
| 6 | Inspect database queries | Investigate database-related delays |
| 7 | Test publisher and subscriber behavior | Understand messaging throughput |
| 8 | Optimize one component | Avoid changing several variables simultaneously |
| 9 | Repeat the relevant tests | Measure the impact of the change |
| 10 | Run all four tests | Validate the overall performance improvement |

## 10.1 Retesting Strategy

Not every optimization requires immediately repeating all four tests.

A more efficient approach is:

### After Gunicorn Changes

Run the Load Test first.

If the results are promising, continue with Capacity and Stress Tests.

### After Query or Serializer Optimization

Run the Load Test and compare endpoint-level statistics.

Then run the remaining tests to verify that the optimization does not introduce problems under higher concurrency.

### After RabbitMQ Changes

Run dedicated messaging tests and the relevant end-to-end API scenarios.

Then repeat the Spike Test if messaging behavior is part of the spike workload.

### Final Validation

After the optimization work is complete, repeat all four baseline tests using the same workload and configuration.

---

# 11. Metrics for Future Comparisons

Every performance experiment should record the following information.

## Application Metrics

- Total requests.
- Requests per second.
- Average response time.
- Median response time.
- P95 response time.
- P99 response time.
- Maximum response time.
- Unexpected failure count.
- Unexpected failure rate.

## Resource Metrics

- Backend CPU.
- Backend memory.
- PostgreSQL CPU and memory.
- RabbitMQ CPU and memory.
- Locust CPU and memory.
- Host CPU and memory.
- Disk I/O where relevant.

## Database Metrics

- Query count.
- Query execution time.
- Slow queries.
- Active connections.
- Lock waits.

## Messaging Metrics

- Published messages per second.
- Consumed messages per second.
- Queue depth.
- Unacknowledged messages.
- Processing latency.

---

# 12. Important Testing Principles

1. Change one major variable at a time.
2. Preserve the original baseline results.
3. Use the same database seed data when comparing runs.
4. Keep Locust task weights and wait times consistent.
5. Record the Git commit used for each experiment.
6. Record the Gunicorn configuration used for each experiment.
7. Separate expected business responses from unexpected failures.
8. Do not enable profiling during normal baseline measurements.
9. Automate stage transitions and resource monitoring.
10. Do not interpret maximum tested concurrency as sustainable capacity.
11. Do not identify a bottleneck from CPU utilization alone.
12. Compare repeated runs rather than relying on a single measurement.

## Final Objective

The goal is to understand the performance characteristics of Warelio, identify the actual causes of slow requests and throughput limitations, and improve the application through measurable, controlled optimizations.

The final result should be a documented comparison between the initial baseline and the optimized application, supported by repeatable Locust results and resource measurements.