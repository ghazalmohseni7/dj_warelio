# Warelio - Performance Testing

This directory contains performance testing configurations, test results, and documentation for the Warelio application.

The purpose of these tests is to evaluate application performance, identify potential bottlenecks, understand system limitations, and measure the impact of future optimizations.

## Testing Objectives

- Evaluate application behavior under different workloads.
- Measure response times and request throughput.
- Identify performance bottlenecks.
- Examine application stability under sustained and sudden load.
- Determine system capacity and scalability limitations.
- Compare performance across different application versions and configurations.

## Testing Types

The following testing approaches are used to evaluate different aspects of application performance.

| Test Type | Description |
|---|---|
| Load Testing | Evaluates application performance under expected and sustained workloads. |
| Stress Testing | Gradually increases workload beyond expected limits to identify system breaking points and failure behavior. |
| Spike Testing | Evaluates application behavior when workload increases or decreases suddenly. |
| Capacity Testing | Determines the maximum workload the application can handle while meeting defined performance requirements. |

## Directory Structure

```text
performance-testing/
│
├── README.md
│
├── test-environment/
│   └── environment.md
│
├── baseline/
│   └── v1.0/
│       ├── README.md
│       ├── results.csv
│       ├── failures.csv
│       ├── history.csv
│       └── screenshots/
│
├── load-tests/
├── stress-tests/
├── spike-tests/
└── capacity-tests/
```

Each test directory contains its corresponding test reports and raw results.

## Testing Environment

Performance tests are conducted using the following technologies:

- **Application:** Django
- **Application Server:** Gunicorn
- **Reverse Proxy:** Nginx
- **Database:** PostgreSQL
- **Message Broker:** RabbitMQ
- **Containerization:** Docker and Docker Compose
- **Load Testing Tool:** Locust

Detailed hardware, software, and environment configurations are documented in `test-environment/environment.md`.

## Performance Metrics

The following metrics are collected and analyzed during testing:

| Metric | Description |
|---|---|
| Total Requests | Total number of requests sent during the test. |
| Requests Per Second (RPS) | Number of requests processed per second. |
| Average Response Time | Average time required to process requests. |
| Median Response Time | Response time below which 50% of requests are completed. |
| P95 Response Time | Response time below which 95% of requests are completed. |
| P99 Response Time | Response time below which 99% of requests are completed. |
| Failure Rate | Percentage of requests that fail. |
| Resource Utilization | CPU, memory, and other system resource consumption. |

## Test Documentation

Each test report should include:

- Application version and Git commit hash.
- Test date and duration.
- Test type and workload configuration.
- Number of concurrent users and spawn rate.
- Tested endpoints and task distribution.
- Test environment and hardware specifications.
- Collected performance metrics.
- Analysis of results and observed bottlenecks.
- Test conclusions and potential improvements.

Raw CSV files and relevant screenshots should be retained alongside each test report.

## Benchmarking and Comparison

Baseline test results are used as reference points for evaluating future application versions.

When comparing test results, the following conditions should be considered:

- Application versions and code changes.
- Hardware and resource configurations.
- Database state and dataset size.
- Test scenarios and workload distribution.
- Gunicorn and database connection configurations.

Comparisons should be performed under equivalent testing conditions whenever possible.

## Important Notes

- A zero failure rate does not necessarily indicate good application performance.
- High throughput alone does not guarantee acceptable response times.
- Response time percentiles should be considered alongside average response time.
- Test results are specific to the environment and configuration in which they were collected.
- Performance conclusions should be based on measurable requirements rather than arbitrary thresholds.