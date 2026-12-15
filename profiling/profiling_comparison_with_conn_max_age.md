# Warelio – Performance Comparison Before and After Enabling Persistent Database Connections

## 1. Overview

This document compares the endpoint profiling results before and after enabling persistent database connections in Django.

The main objective is to investigate whether configuring `CONN_MAX_AGE=60` reduces request execution time by avoiding unnecessary database connection establishment.

Two profiling stages were performed:

- **Before:** Django's default database connection behavior, with no explicit `CONN_MAX_AGE` configuration.
- **After:** Persistent database connections enabled using `CONN_MAX_AGE=60`.

The comparison focuses on:

- Total profiling duration.
- Database connection establishment overhead.
- SQL execution time.
- Authentication overhead.
- QuerySet evaluation and serialization.
- Whether the observed performance changes can reasonably be attributed to connection reuse.

The results also help identify which endpoints may benefit from further optimization beyond database connection management.

## 2. Configuration Change

Before the change, `CONN_MAX_AGE` was not explicitly configured in Django's database settings.

The configuration was updated to:

```python
DATABASES = {
    "default": {
        # Existing database configuration
        "CONN_MAX_AGE": 60,
    }
}
```

This allows Django to keep database connections open for reuse for up to 60 seconds, subject to Django's connection lifecycle and the request-handling model.

**Important:** Persistent connections are maintained per thread. This does not mean that all application requests share one global database connection. Requests handled by different threads or workers may use different connections.

## 3. Comparison of Profiling Results

### 3.1. Endpoint Overview

The following table summarizes the profiling results before and after enabling persistent connections.

| Endpoint | Before (s) | After (s) | Main Observation |
|---|---:|---:|---|
| JWT Create | 1.534 | 6.021 / 1.027 / 0.982 | Warm runs were faster than the original report, but the first new run included substantial initialization overhead. |
| JWT Refresh | 0.0594 | 0.004 / 0.048 | A substantial reduction occurred when an existing connection was reused. |
| Inventory List | 0.0729 / 0.0684 | 0.211 / 0.0729 / 0.0684 | No measurable improvement in the recurring runs; new connection establishment remained present. |
| StockEntry List | 0.547 / 0.549 | 0.547 / 0.549 | No meaningful change; nested serialization remained the main bottleneck. |
| Inventory Retrieve | 0.073 / 0.085 | 0.073 / 0.085 | No measurable improvement; both new requests established separate database connections. |
| Product List | Not available | 0.0226 / 0.0342 | No previous baseline is available for comparison. |
| StockEntry Retrieve | 0.082 / 0.099 | 0.080 / 0.021 | The second run reused an existing connection and was considerably faster. |

**Note:** These are Pyinstrument profiling durations, not Locust response-time measurements. They should not be interpreted as production latency or throughput measurements.

The results also have different sample counts. In particular, some short-running endpoints have relatively few samples, so small timing differences should be treated cautiously.

### 3.2. JWT Create

**Endpoint:** `/auth/jwt/create/`

Before the configuration change, the total profiling duration was approximately **1.534 seconds**.

The main costs identified in the original report were:

- Password verification using `pbkdf2_hmac()`: approximately 1.148 seconds.
- SimpleJWT backend lazy import and initialization: approximately 0.325 seconds.
- Refresh token string conversion: approximately 0.327 seconds.

After enabling `CONN_MAX_AGE=60`, three profiling sessions produced:

| Run | Duration | Sample Count |
|---|---:|---:|
| 1 | 6.021 s | 117 |
| 2 | 1.027 s | 5 |
| 3 | 0.982 s | 4 |

The first run included approximately 4.938 seconds in the SimpleJWT token backend import and initialization path.

In the second and third runs, password verification through `pbkdf2_hmac()` remained the dominant cost, taking approximately 1.023 and 0.978 seconds respectively.

**Analysis:**

The first new profiling run demonstrates that initialization costs can significantly affect the measured duration.

The subsequent runs were faster than the original report, but there is no evidence that this reduction was caused by `CONN_MAX_AGE`. Database connection establishment was not identified as a significant bottleneck in the original JWT Create report.

Password verification remains an intentional security-related cost and should not be weakened merely to improve performance.

**Conclusion:** Persistent database connections do not appear to be the primary optimization opportunity for this endpoint.

### 3.3. JWT Refresh

**Endpoint:** `/auth/jwt/refresh/`

Before the configuration change:

- Total duration: approximately 59.4 ms.
- Database connection establishment: approximately 48.1 ms.
- SQL execution: approximately 3.54 ms.

After enabling persistent connections:

| Run | Duration | Sample Count | Connection Behavior |
|---|---:|---:|---|
| 1 | 4.04 ms | 3 | Existing connection reused |
| 2 | 48.26 ms | 5 | New connection established |

**Analysis:**

The first run completed in approximately 4 ms, and its call stack did not show a new database connection being established.

The second run took approximately 48 ms. Most of the time was spent in the database connection establishment path.

This demonstrates the potential benefit of reusing an existing database connection. However, the two runs represent different connection states, so their durations should not be averaged and treated as a typical request time.

**Conclusion:** Connection reuse can significantly reduce the execution time of this endpoint when an existing connection is available. More profiling sessions are needed to determine how frequently this benefit occurs under the actual request-handling model.

### 3.4. Inventory List

**Endpoint:** `/inventoryvs/?warehouse=<warehouse_id>`

Before the configuration change, the recurring profiling results were:

- 72.9 ms
- 68.4 ms

After enabling persistent connections:

| Run | Duration | Sample Count |
|---|---:|---:|
| 1 | 211.03 ms | 120 |
| 2 | 72.90 ms | 19 |
| 3 | 68.42 ms | 17 |

The first run included additional initialization overhead.

The subsequent runs showed approximately:

- Authentication: 50–53 ms.
- Database connection establishment: 46–48 ms.
- SQL execution during authentication: approximately 1.5–1.7 ms.

**Analysis:**

The recurring profiling results are practically identical to the original results.

The new reports still show database connection establishment during authentication. Therefore, connection reuse was not observed in these requests.

The queryset evaluation and serialization stages also remain relatively small compared with the authentication and connection establishment overhead.

**Conclusion:** No measurable performance improvement was observed for Inventory List in these profiling sessions. The connection lifecycle and request-thread behavior should be investigated further.

### 3.5. StockEntry List

**Endpoint:** `/stockentryvs/`

Before enabling persistent connections, the endpoint took approximately:

- 547.4 ms
- 549.3 ms

After the configuration change:

| Run | Duration | Sample Count |
|---|---:|---:|
| 1 | 547.43 ms | 456 |
| 2 | 549.29 ms | 467 |

**Analysis:**

The total execution time remained practically unchanged.

The main bottleneck is still nested serialization:

- Nested serializer representation: approximately 471–481 ms.
- QuerySet evaluation: approximately 13–16 ms.
- Authentication: approximately 51–56 ms.

Nested serialization accounts for approximately 86–87% of the total request duration.

The profiling reports also show repeated ORM-related operations during nested serialization. These may indicate inefficient related-object loading, but Pyinstrument alone cannot confirm an N+1 query problem or provide an exact SQL query count.

**Conclusion:** Persistent database connections did not produce a meaningful improvement for this endpoint. The next optimization effort should focus on nested serializers, related-object loading, and measuring the actual SQL query count.

### 3.6. Inventory Retrieve

**Endpoint:** `/inventoryvs/<id>/`

Before enabling persistent connections:

- 73.07 ms
- 85.05 ms

After enabling persistent connections:

| Run | Duration | Sample Count | Request Thread |
|---|---:|---:|---|
| 1 | 73.07 ms | 21 | Thread-4 |
| 2 | 85.05 ms | 22 | Thread-5 |

**Analysis:**

Both requests established new database connections during authentication.

The connection establishment path took approximately:

- 47.2 ms in the first run.
- 59.4 ms in the second run.

The requests were handled by different threads. Since Django maintains persistent connections per thread, these results are consistent with each thread establishing its own connection instead of reusing a connection from the other thread.

The retrieve and serialization stages remained relatively small compared with authentication and connection establishment.

**Conclusion:** No measurable improvement was observed in these two runs. This does not mean persistent connections are ineffective; rather, connection reuse did not occur in these particular requests.

### 3.7. Product List

**Endpoint:** `/productvs/`

After enabling persistent connections:

| Run | Duration | Sample Count |
|---|---:|---:|
| 1 | 22.63 ms | 20 |
| 2 | 34.18 ms | 32 |

The main execution costs were:

- QuerySet evaluation: approximately 6–8 ms.
- Serializer representation: approximately 10–21 ms.
- Authentication: approximately 2–2.5 ms.

No significant new database connection establishment path was identified in these reports.

**Analysis:**

The endpoint has relatively low profiling durations compared with the other list endpoints.

However, the original profiling results do not contain a directly comparable Product List baseline. Therefore, the impact of enabling persistent connections cannot be quantified for this endpoint.

**Conclusion:** The endpoint appears relatively lightweight in the current profiling results, but a before-and-after performance comparison is not possible without an original baseline.

### 3.8. StockEntry Retrieve

**Endpoint:** `/stockentryvs/<id>/`

Before enabling persistent connections:

- 81.89 ms
- 99.36 ms

After enabling persistent connections:

| Run | Duration | Sample Count | Connection Behavior |
|---|---:|---:|---|
| 1 | 80.34 ms | 20 | New connection established |
| 2 | 20.70 ms | 19 | Existing connection reused |

**Analysis:**

In the first run, approximately 52.3 ms was spent establishing a new database connection.

In the second run, the request did not show a new connection establishment path. It reused the existing connection and completed in approximately 20.7 ms.

Compared with the first run, the second run was approximately 74% faster.

The retrieve and serialization stages remained present in both reports, but the reduction in total duration is primarily consistent with avoiding the connection establishment overhead.

**Conclusion:** This endpoint provides a clear example of the potential benefit of persistent connections when consecutive requests are handled by the same thread and an existing connection is available.

## 4. Overall Findings

The comparison shows that enabling `CONN_MAX_AGE=60` does not automatically reduce the execution time of every endpoint.

The benefit depends on whether a request can reuse an existing connection.

### 4.1. Where Connection Reuse Helped

The clearest improvements were observed in:

- **JWT Refresh:** approximately 4 ms when an existing connection was reused, compared with approximately 48 ms when a new connection was established.
- **StockEntry Retrieve:** approximately 20.7 ms with connection reuse, compared with approximately 80.3 ms when a new connection was established.

These results demonstrate that database connection establishment can represent a considerable part of request execution time.

### 4.2. Where No Measurable Improvement Was Observed

For the following endpoints, the recurring profiling results remained practically unchanged:

- Inventory List
- StockEntry List
- Inventory Retrieve

In Inventory List and Inventory Retrieve, new database connections were still visible in the profiling reports.

For Inventory Retrieve, the requests were handled by different threads, which is relevant because persistent connections are maintained per thread.

For StockEntry List, the main bottleneck was nested serialization rather than connection establishment.

### 4.3. Other Performance Bottlenecks

The profiling results also show that database connection establishment is not the only performance concern.

The most important remaining optimization opportunities are:

1. **StockEntry List:** Nested serialization is the dominant cost and should be investigated first.
2. **Inventory Retrieve:** Lazy loading of related objects during serialization may be reduced through appropriate relationship loading strategies.
3. **Inventory List:** Authentication and database connection establishment remain significant recurring costs.
4. **JWT Create:** Password verification remains computationally expensive by design. SimpleJWT initialization also affects cold-start measurements.

## 5. Recommended Next Steps

Based on the comparison, the following actions are recommended.

### 5.1. Investigate Database Connection Lifecycle

- Understand how Django's development server handles request threads.
- Check whether consecutive requests are handled by the same thread.
- Observe database connection reuse across multiple requests.
- Repeat the connection PID test with persistent connections enabled.
- Monitor the number of open PostgreSQL connections when testing multiple threads or workers.
- Consider the deployment model and database connection limits before changing the connection lifetime.

### 5.2. Optimize StockEntry List

- Inspect the main StockEntry serializer and its nested serializers.
- Identify all related objects accessed during serialization.
- Measure the exact SQL query count using Django Debug Toolbar or `CaptureQueriesContext`.
- Investigate suitable uses of `select_related()` and `prefetch_related()`.
- Compare serialization time and query count after each change.

### 5.3. Improve Profiling Reliability

- Collect more samples for short-running endpoints.
- Repeat measurements under consistent conditions.
- Separate cold-start initialization from recurring request execution.
- Compare requests with the same connection state whenever possible.
- Keep the profiling environment and configuration consistent between comparisons.

### 5.4. Keep Profiling and Load Testing Separate

Pyinstrument profiling was performed locally on Windows using Development Settings.

Locust load testing was performed separately using Docker Compose and WSL.

These environments have different configurations and execution conditions. Therefore, Pyinstrument profiling durations should not be directly compared with Locust response times.

Profiling helps identify expensive execution paths inside individual requests, while load testing helps evaluate system behavior under concurrent traffic.

## 6. Final Conclusion

Enabling `CONN_MAX_AGE=60` demonstrated a measurable benefit in requests where Django reused an existing database connection.

However, the improvement was not consistent across all endpoints because connection reuse depends on Django's per-thread connection lifecycle and how requests are distributed across threads or workers.

The comparison also revealed that some endpoints have performance bottlenecks unrelated to database connection establishment. In particular, nested serialization remains the main optimization target for StockEntry List.

Therefore, persistent connections should be considered one part of the performance optimization process, not a complete solution.

Further optimization should be guided by repeated profiling, exact SQL query measurements, and load testing under consistent conditions.