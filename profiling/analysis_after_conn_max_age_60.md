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

# 6. Overall Findings

*This section will be completed after analyzing all profiled endpoints.*

The final analysis will summarize:

- Which endpoints benefited from persistent database connections.
- Which endpoints showed little or no observable difference.
- Whether database connection establishment remains a recurring bottleneck.
- Which other operations represent the main performance costs.
- Which optimization steps should be investigated next.
---
