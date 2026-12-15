# Warelio – Performance Analysis After Enabling Persistent Database Connections

## 1. Overview

This document contains the performance profiling analysis of the Warelio project after enabling persistent database connections in Django.

The main objective is to investigate how changing the database connection configuration affects the execution time of individual API endpoints and to determine whether database connection establishment was a significant performance bottleneck in the previous profiling results.

In the previous profiling phase, Pyinstrument was used to analyze the execution flow of individual endpoints and identify expensive operations, including database queries, connection establishment, serialization, authentication, and initialization.

Based on those results, database connection overhead was identified as a potential optimization target for some endpoints.

To investigate this further, Django's `CONN_MAX_AGE` setting was changed to `60`, allowing database connections to be reused for a limited period instead of being closed at the end of every request.

The endpoints were then profiled again under the updated configuration. The new results are compared with the previous profiling reports to identify changes in execution time and understand which operations remain the primary performance costs.

**This analysis focuses on individual endpoint execution and database connection behavior. It is separate from the Locust load-testing experiments.**

### Objectives

- Investigate the effect of enabling persistent database connections.
- Compare endpoint profiling results before and after the configuration change.
- Identify whether database connection establishment still represents a significant execution cost.
- Identify other performance bottlenecks that may become more visible after the configuration change.
- Determine which endpoints may benefit from further optimization.

## 2. Configuration Change

The following setting was added to Django's database configuration:

```python
'CONN_MAX_AGE': 60,
```

This configures Django to maintain database connections for up to 60 seconds, allowing subsequent requests handled by the same thread to reuse an existing connection when possible.

The purpose of this change is to reduce the overhead associated with repeatedly establishing database connections.

## 3. Profiling Environment

The profiling environment remained the same as the previous profiling phase.

| Component | Configuration |
|---|---|
| Operating System | Windows |
| Python | 3.13 |
| Framework | Django |
| API Framework | Django REST Framework |
| Database | PostgreSQL |
| Database Driver | psycopg2 |
| Profiler | Pyinstrument |
| Environment | Local virtual environment |
| Django Settings | Development Settings |
| CONN_MAX_AGE | 60 seconds |

**Note:** Profiling is performed separately from load testing. The profiling environment uses Windows and a local virtual environment, whereas load testing uses Docker Compose, WSL, and Locust. Their execution times should not be directly compared.

## 4. Analysis Methodology

Each endpoint was profiled multiple times under the updated database configuration.

The profiling reports were examined to identify:

- Total profiling duration and sample count.
- Main execution paths and expensive functions.
- Database connection establishment and reuse.
- Database query execution time.
- Serialization, authentication, and other application-level operations.
- Differences between the first execution and subsequent executions.

The new results are compared with the corresponding results from the previous profiling phase.

### Important Considerations

- Cold initialization and warm execution are analyzed separately.
- A lower execution time does not necessarily mean that `CONN_MAX_AGE` caused the improvement.
- Pyinstrument sample counts affect the reliability of detailed timing estimates.
- Inclusive times of parent and child functions overlap and must not be added together.
- Profiling results help identify potential bottlenecks, but further measurements may be necessary before making optimization decisions.

---

# 5. Endpoint Analysis

## 5.1. JWT Create

**Endpoint:** `POST /auth/jwt/create/`

### 5.1.1. Profiling Results

Three profiling runs were performed.

| Run | Execution Time | Sample Count |
|---|---:|---:|
| Run 1 | 6.0213 s | 117 |
| Run 2 | 1.0275 s | 5 |
| Run 3 | 0.9817 s | 4 |

The first run took significantly longer than the other two runs. Its call stack indicates that most of the additional time was spent loading and initializing the SimpleJWT token backend and its dependencies.

The second and third runs were considerably faster and showed a more consistent execution pattern.

The average execution time of the second and third runs was approximately **1.0046 seconds**.

The first run is treated separately because its initialization overhead makes it unsuitable for representing the recurring execution cost of this endpoint.

### 5.1.2. Main Performance Costs

#### Run 1 – Cold Initialization

The first profiling run took approximately **6.02 seconds**.

The most significant cost appeared in the following call path:

```text
get_token_backend
    └── token_backend
        └── import_string
            └── cached_import
                └── import_module
                    └── Python module loading
```

Approximately **4.94 seconds** were spent in this import and initialization path.

This indicates that the first request encountered a substantial lazy-loading cost while initializing the SimpleJWT token backend.

This behavior should be distinguished from the recurring cost of processing subsequent authentication requests.

#### Run 2 – Warm Execution

The second run completed in approximately **1.03 seconds**.

The dominant execution path was password verification:

```text
authenticate
    └── check_password
        └── verify_password
            └── encode
                └── pbkdf2
                    └── pbkdf2_hmac
```

Password hashing and verification accounted for nearly all the sampled execution time.

The database user lookup was comparatively inexpensive:

```text
get_by_natural_key
    └── get
        └── _fetch_all
            └── execute_sql
```

The SQL execution path took approximately **2 ms**.

#### Run 3 – Warm Execution

The third run completed in approximately **0.98 seconds**.

Its call stack showed the same dominant execution path as the second run.

The database user lookup again represented a very small portion of the execution time, approximately **1.4 ms**.

The consistency between the second and third runs suggests that password verification is the primary recurring cost of this endpoint.

### 5.1.3. Comparison with Previous Profiling Results

Before setting `CONN_MAX_AGE=60`, the JWT Create endpoint had the following approximate profiling results:

| Component | Previous Profiling |
|---|---:|
| Total execution time | 1.534 s |
| PBKDF2 password verification | 1.148 s |
| SimpleJWT lazy import and initialization | 0.325 s |
| RefreshToken string conversion | 0.327 s |

After enabling persistent connections, the two warm profiling runs produced the following results:

| Metric | Previous Profiling | New Warm Runs |
|---|---:|---:|
| Execution time | 1.534 s | 1.0046 s (average) |
| Dominant operation | PBKDF2 | PBKDF2 |
| Database user lookup | Not identified as a major cost | Approximately 1–2 ms |
| SimpleJWT initialization | Observed | Not a significant recurring cost in these runs |

The new warm runs show a lower total execution time compared with the previous profiling result.

However, this difference should not automatically be attributed to `CONN_MAX_AGE=60`.

The profiling runs may differ in initialization state and other runtime conditions. In addition, the sample counts of the second and third runs were low (5 and 4 samples), which limits the precision of detailed time estimates.

Therefore, the comparison indicates a difference in observed execution time, but it does not establish that persistent database connections caused the improvement.

### 5.1.4. Analysis and Observations

#### 1. Password Verification Is the Main Recurring Cost

The second and third profiling runs consistently identified PBKDF2 password verification as the dominant operation.

This is expected because password hashing algorithms are intentionally computationally expensive to make password attacks more difficult.

Reducing the PBKDF2 work factor solely to improve endpoint response time is not recommended.

#### 2. Database User Lookup Is Not a Significant Bottleneck

The database lookup required to retrieve the user during authentication took approximately 1–2 ms in the two warm runs.

Based on these profiling results, database query execution does not appear to be a major contributor to the recurring execution time of this endpoint.

Consequently, enabling persistent database connections is not expected to produce a substantial improvement in this endpoint compared with the cost of password verification.

#### 3. Cold Initialization Has a Significant Impact on the First Run

The first run showed approximately 4.94 seconds of overhead in the SimpleJWT token backend's lazy-loading and initialization path.

This demonstrates why cold and warm execution results should be considered separately during profiling.

A first request after starting the application may include initialization costs that are not representative of normal subsequent requests.

### 5.1.5. Conclusion

After setting `CONN_MAX_AGE=60`, the JWT Create endpoint showed an average execution time of approximately **1.0046 seconds** across its two warm profiling runs.

The profiling results indicate that:

- PBKDF2 password verification is the dominant recurring performance cost.
- Database user lookup takes only a small portion of the execution time.
- The first request has a significant SimpleJWT initialization overhead.
- The observed reduction in execution time compared with the previous profiling result cannot be conclusively attributed to persistent database connections.

**No optimization related to database connection reuse is currently justified for this endpoint based on these results.**

The next optimization step should focus on investigating other endpoints where database connection overhead represents a larger proportion of total execution time.

### 5.1.6. Profiling Files

The following Pyinstrument HTML reports were used for this analysis:

1. `20261215_192631_POST_6.021329402923584_auth_jwt_create_.html`
2. `20261215_192638_POST_1.0274631977081299_auth_jwt_create_.html`
3. `20261215_192643_POST_0.9816789627075195_auth_jwt_create_.html`

**Note:** Pyinstrument sample counts are relatively low in the second and third runs. Their results are useful for identifying the dominant execution path, but detailed timing estimates should be interpreted with caution.

---

## 5.2. JWT Refresh

**Endpoint:** `POST /auth/jwt/refresh/`

### 5.2.1. Profiling Results

Two profiling runs were performed under the updated database configuration.

| Run | Execution Time | Sample Count |
|---|---:|---:|
| Run 1 | 4.04 ms | 3 |
| Run 2 | 48.26 ms | 5 |

A considerable difference can be observed between the two runs.

The first run completed in approximately **4 ms**, while the second took approximately **48 ms**.

The call stacks indicate that the primary difference between these executions is database connection establishment.

### 5.2.2. Main Performance Costs

#### Run 1 – Existing Database Connection

The first run completed in approximately **4.04 ms**.

The call stack shows that the request performed serializer validation and a database user lookup.

However, no new database connection was established during this request.

The database-related execution path was approximately 2 ms, with the remaining sampled time distributed across request processing and serializer validation.

This execution is consistent with the reuse of an existing database connection.

#### Run 2 – New Database Connection

The second run completed in approximately **48.26 ms**.

The main cost appeared in the following call path:

```text
validate
    └── get
        └── _fetch_all
            └── execute_sql
                └── cursor
                    └── _cursor
                        └── ensure_connection
                            └── connect
                                └── get_new_connection
                                    └── connect
                                        └── _connect
```

Approximately **42.5 ms** were spent establishing a new database connection.

Other notable costs included:

| Operation | Approximate Time |
|---|---:|
| New database connection | 42.5 ms |
| Connection initialization | 1.3 ms |
| SQL execution | 1.5 ms |

The connection establishment path accounts for most of the sampled execution time in this run.

### 5.2.3. Comparison with Previous Profiling Results

Before setting `CONN_MAX_AGE=60`, the JWT Refresh endpoint had the following approximate profiling results:

| Metric | Previous Profiling |
|---|---:|
| Total execution time | 59.4 ms |
| Database connection path | 48.1 ms |
| SQL execution | 3.54 ms |

After enabling persistent connections, the new profiling results were:

| Metric | Previous Profiling | New Profiling |
|---|---:|---:|
| Execution time | 59.4 ms | 4.04–48.26 ms |
| Database connection establishment | 48.1 ms | 0 ms in Run 1; approximately 42.5 ms in Run 2 |
| SQL execution | 3.54 ms | Approximately 1–1.5 ms |

The first new run completed in approximately 4 ms, showing a substantial reduction compared with the previous result.

The second run, however, still included a new database connection and took approximately 48 ms.

These results suggest that persistent connection reuse can significantly reduce the execution time of this endpoint when an existing connection is available. However, the second run demonstrates that connection establishment can still occur under the updated configuration.

### 5.2.4. Analysis and Observations

#### 1. Persistent Connection Reuse Can Reduce Endpoint Execution Time

The first run did not show a new connection being established during request processing.

Its execution time was approximately 4 ms, compared with the previous profiling result of 59.4 ms.

This is consistent with the expected behavior of `CONN_MAX_AGE=60`: Django can reuse an existing database connection instead of establishing a new one for every request.

#### 2. Connection Establishment Remains a Significant Cost When a New Connection Is Required

The second run spent approximately 42.5 ms establishing a new database connection.

This indicates that enabling persistent connections does not guarantee that every request will reuse the same connection.

Connection reuse depends on factors such as the lifetime of the connection and the thread or worker handling the request.

For example, different request-handling threads may have separate database connections.

#### 3. SQL Execution Is Relatively Inexpensive

The SQL execution time was approximately 1–1.5 ms in the new profiling runs.

Compared with the connection establishment overhead, query execution represents a relatively small portion of the endpoint's execution time.

Therefore, database connection establishment appears to be a more relevant optimization target than the query itself for this endpoint.

### 5.2.5. Conclusion

The JWT Refresh endpoint shows evidence of a benefit from enabling persistent database connections.

One profiling run completed in approximately **4 ms** without establishing a new database connection, while another took approximately **48 ms**, including approximately **42.5 ms** of connection establishment overhead.

The results indicate that:

- Reusing an existing database connection can substantially reduce endpoint execution time.
- Establishing a new database connection remains relatively expensive.
- SQL execution itself is not the primary performance bottleneck in these runs.
- `CONN_MAX_AGE=60` allows connection reuse, but does not guarantee that every request will use an existing connection.

**Persistent database connections appear beneficial for this endpoint, particularly when requests are handled by a thread that already has an available connection.**

Further investigation of connection reuse across request-handling threads and workers may help explain the variation between the two runs.

### 5.2.6. Profiling Files

The following Pyinstrument HTML reports were used for this analysis:

1. `20261215_193157_POST_0.004035234451293945_auth_jwt_refresh_.html`
2. `20261215_193207_POST_0.04826021194458008_auth_jwt_refresh_.html`

**Note:** Both profiling runs have low sample counts (3 and 5 samples). The results are useful for identifying the difference in connection behavior, but the exact timing estimates should be interpreted with caution.

---

### 5.3. Inventory List

**Endpoint:** `GET /inventoryvs/`

This endpoint was profiled three times after setting `CONN_MAX_AGE=60`.

#### Profiling Results

| Run | Duration | Sample Count |
|---|---:|---:|
| 1 | 211.03 ms | 120 |
| 2 | 72.90 ms | 19 |
| 3 | 68.42 ms | 17 |

The first run took significantly longer than the other two. Its call stack includes additional initialization and import-related work, so it should not be treated as representative of the endpoint's normal execution time.

The second and third runs are more useful for understanding the recurring costs.

#### Main Performance Costs

**1. Authentication and database connection**

Authentication was the largest recurring cost:

| Operation | Run 2 | Run 3 |
|---|---:|---:|
| Authentication (`initial`) | 52.63 ms | 50.37 ms |
| Database connection establishment | 47.69 ms | 46.21 ms |
| SQL execution during authentication | 1.52 ms | 1.67 ms |

Most of the authentication time was spent establishing a new PostgreSQL connection while retrieving the authenticated user.

The actual SQL execution took approximately 1.5–1.7 ms. Therefore, the main cost in this part of the request was connection establishment rather than query execution.

**2. Inventory list processing and serialization**

| Operation | Run 2 | Run 3 |
|---|---:|---:|
| List action | 18.16 ms | 15.53 ms |
| Queryset evaluation | 6.42 ms | 5.87 ms |
| Serializer representation | 10.74 ms | 8.65 ms |

The inventory queryset evaluation took approximately 5.9–6.4 ms.

Serialization took approximately 8.7–10.7 ms, making it another area worth investigating.

The profiler also shows additional database queries being triggered while serializer fields access related objects. These operations are relatively small in the current profiles, but they should be investigated further.

#### Comparison with the Previous Profiling Results

Before setting `CONN_MAX_AGE=60`, the two warm profiling runs were approximately:

- 72.90 ms
- 68.42 ms

The new results are effectively in the same range:

- 72.90 ms
- 68.42 ms

There is no measurable improvement in these runs.

Although persistent database connections were enabled, the profiler still shows a new database connection being established during authentication in both warm runs. This means that enabling `CONN_MAX_AGE` alone did not eliminate connection establishment overhead in this particular profiling setup.

Connection reuse depends on the request-handling thread and the lifecycle of its database connection. Therefore, further investigation is needed before concluding that persistent connections provide no benefit in other deployment configurations.

#### Analysis and Potential Optimization Areas

Based on these profiling results, the following areas deserve further investigation:

1. **Database connection management:** Investigate why a new database connection is established during authentication despite `CONN_MAX_AGE=60`.
2. **Serializer optimization:** Review the inventory serializer and identify unnecessary work during field representation.
3. **Related-object loading:** Inspect serializer fields that access related models. Consider whether `select_related()` or `prefetch_related()` can reduce additional database queries.
4. **Query count verification:** Use Django Debug Toolbar or `CaptureQueriesContext` to measure the exact number of queries generated by the endpoint. The Pyinstrument profile alone is not sufficient to establish an N+1 query problem.

#### Conclusion

After setting `CONN_MAX_AGE=60`, the warm profiling results did not show a measurable reduction in the Inventory List endpoint's response time.

Database connection establishment during authentication remains the dominant cost, accounting for approximately 46–48 ms in the two warm runs. The inventory query and serialization together take approximately 15–17 ms.

Further investigation should focus on database connection reuse and serializer-related queries before making optimization changes.

**Profiling files:**

- `20261214_191545_GET_0.21103429794311523_inventoryvs__warehouse__id_1.html`
- `20261214_192452_GET_0.07290387153625488_inventoryvs__warehouse__id_27.html`
- `20261214_192502_GET_0.06842255592346191_inventoryvs__warehouse__id_76.html`

**Note:** These results come from a small number of profiling runs in a local development environment. They are useful for identifying potential bottlenecks, but should not be considered production performance benchmarks.

---
### 5.4. StockEntry List

**Endpoint:** `GET /stockentryvs/`

#### Profiling Results

Two profiling runs were performed with `CONN_MAX_AGE=60`.

| Run | Total Duration | Sample Count |
|---|---:|---:|
| 1 | 547.43 ms | 456 |
| 2 | 549.29 ms | 467 |

The response time remained almost identical across both runs.

#### Main Execution Costs

| Operation | Run 1 | Run 2 |
|---|---:|---:|
| Authentication | 55.5 ms | 51.3 ms |
| List action and serialization | 487.8 ms | 493.8 ms |
| QuerySet evaluation | 16.4 ms | 13.3 ms |
| Serializer representation | 471.4 ms | 480.5 ms |

The most significant cost is the serialization process. It accounts for approximately 86%–87% of the total request duration.

#### Detailed Analysis

**1. Authentication**

Authentication takes approximately 51–56 ms in both runs. This is a relatively small portion of the total response time.

**2. QuerySet Evaluation**

The initial QuerySet evaluation takes approximately 13–16 ms. This includes database query execution and loading the resulting objects into memory.

Compared with the overall request duration, the initial list query is not the primary bottleneck.

**3. Serialization**

Serialization is responsible for approximately 471–481 ms of execution time.

The profiler shows repeated calls to `get_attribute()`, model field access, and related-object retrieval throughout nested serializer representations.

There are also repeated SQL execution paths during serialization. This suggests that accessing related objects through serializer fields may be triggering additional database queries.

This behavior is worth investigating as a potential N+1 query problem. However, Pyinstrument does not provide an exact SQL query count, so the presence and extent of N+1 queries must be verified separately.

#### Comparison with Previous Profiling

The previous profiling results were approximately:

- Run 1: 547 ms
- Run 2: 549 ms

The new results are effectively identical:

- Run 1: 547.43 ms
- Run 2: 549.29 ms

Therefore, changing `CONN_MAX_AGE` to `60` did not produce a measurable improvement for this endpoint.

The dominant cost remains nested serialization rather than the initial database connection or QuerySet evaluation.

#### Conclusion and Next Steps

The main optimization target for this endpoint is the serializer layer.

Further investigation should focus on:

1. Inspecting nested serializers and identifying fields that access related models.
2. Measuring the actual number of SQL queries using Django Debug Toolbar or `CaptureQueriesContext`.
3. Investigating whether `select_related()` or `prefetch_related()` can reduce repeated database queries.
4. Reprofiling the endpoint after serializer and query optimizations.

**Conclusion:** Persistent database connections did not meaningfully improve the StockEntry List endpoint. Nested serialization remains the primary performance bottleneck.

#### Profiling Files

- `20261214_193521_GET_0.5474345684051514_stockentryvs_.html`
- `20261214_193623_GET_0.5492854118347168_stockentryvs_.html`

**Note:** These results describe the current implementation and profiling environment. They should be treated as a baseline for subsequent optimization comparisons.

---
### 5.5. Inventory Retrieve

#### Profiling Results

Two profiling runs were performed after setting `CONN_MAX_AGE = 60`.

| Run | Total Duration | Sample Count |
|---|---:|---:|
| 1 | 73.07 ms | 21 |
| 2 | 85.05 ms | 22 |

#### Execution Breakdown

| Operation | Run 1 | Run 2 |
|---|---:|---:|
| Authentication (`perform_authentication`) | 51.17 ms | 63.89 ms |
| New database connection (`get_new_connection`) | 47.19 ms | 59.39 ms |
| Main retrieve action | 20.03 ms | 20.16 ms |
| Object retrieval (`get_object`) | 9.67 ms | 7.09 ms |
| Serialization (`data`) | 9.35 ms | 13.07 ms |
| Main SQL execution during object retrieval | 4.63 ms | 4.08 ms |

*Note: These are inclusive timings from the Pyinstrument call tree. Parent and child timings overlap and should not be added together.*

#### Authentication and Database Connection

Authentication remains the largest contributor to the total request duration.

In both runs, the authentication process established a new PostgreSQL connection:

- Run 1: approximately 47.19 ms spent establishing the connection.
- Run 2: approximately 59.39 ms spent establishing the connection.

The two requests were handled by different request threads (`Thread-4` and `Thread-5`). Django's persistent database connections are maintained per thread, so enabling `CONN_MAX_AGE = 60` does not guarantee that a request handled by a different thread will reuse an existing connection.

The SQL execution itself was relatively inexpensive compared with the connection-establishment overhead.

#### Object Retrieval and Serialization

The main retrieve action took approximately 20 ms in both runs.

Object retrieval accounted for:

- Run 1: 9.67 ms
- Run 2: 7.09 ms

Serialization accounted for:

- Run 1: 9.35 ms
- Run 2: 13.07 ms

The serializer call tree shows additional database queries triggered while accessing related objects through serializer fields. These queries contribute to serialization time.

This suggests that related-object loading could be investigated further. However, these profiles alone are not sufficient to confirm an N+1 query problem.

#### Comparison with Previous Profiling Results

The previous profiling results, before enabling `CONN_MAX_AGE = 60`, were approximately:

| Metric | Previous Results | After `CONN_MAX_AGE = 60` |
|---|---:|---:|
| Total duration (Run 1) | 73 ms | 73.07 ms |
| Total duration (Run 2) | 85 ms | 85.05 ms |
| Authentication | 51–64 ms | 51.17–63.89 ms |
| Database connection | 47–59 ms | 47.19–59.39 ms |

The results are practically unchanged. Both new profiling runs still established new database connections, so this endpoint did not demonstrate a measurable improvement from the configuration change.

#### Conclusion and Potential Improvements

The main performance bottleneck remains database connection establishment during authentication, rather than the inventory retrieval query itself.

Potential areas for further investigation:

1. **Database connection management:** Investigate why requests are handled by different threads and evaluate connection reuse under the actual deployment configuration.
2. **Related-object loading:** Review the serializer's related fields and consider using `select_related()` or `prefetch_related()` where appropriate.
3. **Query count:** Use Django Debug Toolbar or `CaptureQueriesContext` to measure the exact number of SQL queries and determine whether an N+1 issue exists.

No optimization has been applied yet. These results represent the current profiling baseline after setting `CONN_MAX_AGE = 60`.

#### Profiling Files

- `20261214_204552_GET_0.07306694984436035_inventoryvs_2_.html`
- `20261214_204714_GET_0.08504605293273926_inventoryvs_3_.html`

**Profiling limitation:** Both runs have relatively low sample counts (21 and 22). The results are useful for identifying dominant execution paths, but repeated measurements are recommended before drawing conclusions about small timing differences.

---

## 5.6. Product List

**Endpoint:** `/productvs/`

**Reports:**
- `20261215_193121_GET_0.022634029388427734_productvs_.html`
- `20261215_193127_GET_0.03417563438415527_productvs_.html`

### Session Information

| Metric | Report 1 | Report 2 |
|---|---:|---:|
| Total profiling duration | 22.63 ms | 34.18 ms |
| Sample count | 20 | 32 |

Both reports show a relatively short execution time. However, the sample counts are limited, so small differences between the two runs should not be treated as definitive performance changes.

### Main Execution Path

The main execution path is:

`APIView.dispatch()`
→ `ListModelMixin.list()`
→ `get_serializer()`
→ `serializer.data`
→ `ListSerializer.to_representation()`
→ QuerySet evaluation and object serialization

Authentication is performed before the list operation.

### Main Findings

#### 1. Authentication

Authentication consumed approximately:

- **2.00 ms** in Report 1.
- **2.42 ms** in Report 2.

No significant database connection establishment path appeared in either report. This suggests that authentication was relatively inexpensive in these executions.

#### 2. QuerySet Evaluation

QuerySet evaluation (`__iter__()` → `_fetch_all()`) consumed approximately:

- **7.73 ms** in Report 1.
- **6.38 ms** in Report 2.

This is the time attributed to QuerySet evaluation in the profiler. The reports do not provide enough information to determine the exact SQL query count or evaluate the database query plan.

#### 3. Serialization

The serializer representation path consumed approximately:

- **10.00 ms** in Report 1.
- **21.04 ms** in Report 2.

Serialization took a larger portion of the request in the second report. The call tree includes nested `to_representation()` and `get_attribute()` calls, but the available profiling data does not establish that an N+1 query problem exists.

#### 4. Response Rendering

In Report 2, response rendering (`render()` → `rendered_content` → JSON encoding) consumed approximately **1.60 ms**.

This is a small portion of the total request duration and does not appear to be a significant bottleneck.

### Comparison Between Runs

The second run was approximately 11.54 ms slower than the first.

The main observed difference is in serializer execution:

- QuerySet evaluation remained relatively similar between the two runs.
- Authentication remained inexpensive.
- Serialization increased from approximately 10 ms to 21 ms.

Given the relatively low sample counts, this difference needs further investigation before drawing a firm conclusion.

### Analysis

The Product List endpoint has a relatively low execution time compared with the previously analyzed list endpoints.

Unlike Inventory List and StockEntry List, neither report shows a significant database connection establishment cost.

Serialization is the main area worth investigating, particularly if the endpoint is expected to return larger product collections or more nested related data.

The current reports do not provide sufficient evidence to conclude that the endpoint has an N+1 query problem or that database query optimization is necessary.

### Recommended Next Steps

1. Measure the exact number of SQL queries executed by the endpoint.
2. Inspect the Product serializer and identify any nested serializers or related-object accesses.
3. Check whether `select_related()` or `prefetch_related()` is necessary based on the actual SQL queries.
4. Repeat profiling with a larger and consistent dataset.
5. Compare the results before and after any optimization.

### Conclusion

The Product List endpoint completed in approximately **22.63–34.18 ms** across the two profiling runs.

The main execution costs were QuerySet evaluation and serializer representation. No significant database connection establishment overhead was observed in these reports.

At this stage, there is no strong evidence of a major performance bottleneck. Further optimization should be based on query-count measurements and repeated profiling rather than assumptions.

**Note:** A directly comparable pre-`CONN_MAX_AGE=60` Product List baseline was not available in the previous profiling results, so the impact of the connection configuration change cannot be quantified for this endpoint.

---

### 5.7 StockEntry Retrieve

**Endpoint:** `GET /stockentryvs/{id}/`

Two profiling runs were performed after setting `CONN_MAX_AGE=60`.

#### Profiling Results

| Run | Total Duration | Sample Count |
|---|---:|---:|
| 1 | 80.34 ms | 20 |
| 2 | 20.70 ms | 19 |

#### Main Observations

**Run 1 – New Database Connection**

- Total request duration: **80.34 ms**
- Authentication: approximately 3 ms.
- Database connection establishment: approximately 52.28 ms.
- `retrieve()` action: approximately 23.47 ms.
- `get_object()`: approximately 9.83 ms.
- Serializer representation: approximately 13.63 ms.

The database connection establishment was the most significant source of overhead in this run. The connection path includes `ensure_connection()`, `connect()`, and `get_new_connection()`.

**Run 2 – Reused Database Connection**

- Total request duration: **20.70 ms**
- Authentication: approximately 3.07 ms.
- `retrieve()` action: approximately 16.37 ms.
- `get_object()`: approximately 4.13 ms.
- Serializer representation: approximately 12.24 ms.

No significant new database connection establishment path appeared in this profile. The request reused an existing connection.

#### Comparison with Previous Profiling

Before setting `CONN_MAX_AGE=60`, the StockEntry Retrieve endpoint had the following results:

| Metric | Previous Results | After `CONN_MAX_AGE=60` |
|---|---:|---:|
| Request duration | 81.89 / 99.36 ms | 80.34 / 20.70 ms |
| Authentication | 56 / 70 ms | ~3 ms |
| Connection establishment | ~51 / 66 ms | ~52 ms in Run 1; not observed in Run 2 |
| Serializer representation | ~16 / 18 ms | ~13 / 12 ms |

The second run demonstrates a substantial reduction in request duration when an existing database connection is reused.

The first run still required a new connection, so its duration remained close to the previous baseline.

#### Analysis

The most important observation is the difference between the two runs:

- Run 1 established a new PostgreSQL connection, which added approximately 52 ms to the request.
- Run 2 reused the existing connection and completed in approximately 20.70 ms.
- Authentication itself was inexpensive in these runs, taking approximately 3 ms.
- Object retrieval and serializer representation account for the remaining application-level processing time.

These results are consistent with the expected behavior of persistent database connections.

However, connection reuse depends on the request being handled by a thread that already has an available connection. `CONN_MAX_AGE=60` does not create a global connection pool shared by all threads.

#### Conclusion

`CONN_MAX_AGE=60` can significantly reduce the response time of this endpoint when an existing database connection is reused.

The second profiling run was approximately **74% faster** than the first run, mainly because it avoided establishing a new database connection.

No major serializer bottleneck is apparent in these two runs. Further optimization of the retrieval or serialization logic is not the first priority based on the current results.

**Profiling files:**
- `20261215_192839_GET_0.08034300804138184_stockentryvs_10_.html`
- `20261215_192842_GET_0.020696163177490234_stockentryvs_15_.html`

**Note:** These are profiling samples rather than statistically robust benchmarks. More repeated runs would be needed for a reliable estimate of typical response time.

# 6. Overall Findings

*This section will be completed after analyzing all profiled endpoints.*

The final analysis will summarize:

- Which endpoints benefited from persistent database connections.
- Which endpoints showed little or no observable difference.
- Whether database connection establishment remains a recurring bottleneck.
- Which other operations represent the main performance costs.
- Which optimization steps should be investigated next.

