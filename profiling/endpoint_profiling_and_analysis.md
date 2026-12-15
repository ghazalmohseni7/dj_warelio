# Warelio – Performance Profiling

## 1. Overview

This directory contains profiling reports and their analysis for the Warelio project.

The purpose of profiling is to identify where execution time is spent inside individual endpoints, understand potential bottlenecks, and decide which parts of the application may need optimization.

Profiling is performed separately from load testing:

- **Profiling:** Windows, local virtual environment, Development Settings.
- **Load Testing:** Docker Compose, WSL, production-like settings, Locust.

Because these environments are different, profiling results should not be directly compared with load-testing response times.

## 2. Profiling Environment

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

## 3. How to Read a Pyinstrument Report

When opening a profiling HTML report, focus on these sections:

### 3.1. Session Information

At the beginning of the report, check:

- **Total profiling duration:** How long the profiling session lasted.
- **Sample count:** Number of samples collected by the profiler.
- **CPU time:** CPU time reported by the profiler.

A low sample count means the report has limited detail. For short-running endpoints, repeat the profiling session or profile multiple requests to collect more samples.

Remember that profiling duration is not necessarily identical to the actual HTTP response time measured by a load-testing tool.

### 3.2. Call Stack

The Call Stack displays the execution path of the application.

Start from the endpoint and follow the nested functions to understand which operations consume time.

For example:

`TokenObtainPairView.post()`
→ `TokenObtainPairSerializer.validate()`
→ `authenticate()`
→ `User.check_password()`
→ `pbkdf2_hmac()`

This path helps identify which part of the request is responsible for the observed execution time.

### 3.3. Inclusive Time vs. Self Time

**Inclusive Time**

The total time spent inside a function, including the time spent in its child functions.

For example, if `validate()` calls `authenticate()`, and `authenticate()` calls `check_password()`, the inclusive time of `validate()` includes the execution time of all these nested functions.

**Self Time**

The time spent directly inside a function, excluding the time spent in its child functions.

Use these values differently:

- High Inclusive Time helps identify expensive execution paths.
- High Self Time helps identify functions that directly consume execution time.

Do not add the Inclusive Time of a parent function to the Inclusive Time of its children. Their execution times overlap.

### 3.4. Timeline

The timeline provides a sampled view of execution over time.

It is useful for understanding when certain functions were executed, but it is not an exact trace of every Python instruction.

### 3.5. What to Look For

Pay particular attention to:

- Database queries and connection establishment.
- Password hashing and verification.
- Serialization and validation.
- External API or network operations.
- Imports and lazy initialization.
- Repeated function calls.
- Expensive loops and data processing.
- Functions with high Self Time or Inclusive Time.

A function taking a long time is not automatically a performance problem. Some operations, such as password hashing, are intentionally computationally expensive for security reasons.

---

## 4. Profiling Analysis Checklist

Use this checklist for every endpoint you profile. Record the answers in the endpoint's analysis section.

### 4.1. Session Information

| Question | What to check |
|---|---|
| What is the total profiling duration? | Session duration |
| How many samples were collected? | Sample count |
| What is the CPU time? | CPU time |

### 4.2. Expensive Functions

| Question | What to check |
|---|---|
| What are the three most expensive functions? | Functions with the highest relevant execution times |
| Which function has the highest Self Time? | Direct execution cost |
| Which execution path has the highest Inclusive Time? | Expensive nested call path |

### 4.3. Database Operations

| Question | What to check |
|---|---|
| Are there database operations? | ORM calls, QuerySet evaluation, SQL execution |
| Was a new database connection established? | `connect()`, `get_new_connection()`, `psycopg2.connect()` |

### 4.4. Initialization and Repeated Execution

| Question | What to check |
|---|---|
| Did an Import or Initialization happen? | Import-related functions, module loading, lazy initialization |
| Does this cost also exist during the second execution? | Compare the first request with subsequent requests |

To answer the last question, profile multiple consecutive requests rather than relying on a single execution.

### 4.5. Optimization Decision

| Question | What to consider |
|---|---|
| Is the bottleneck actually optimizable? | Is the cost avoidable, unnecessary, or caused by inefficient implementation? |
| Is the cost intentional? | Security-related operations may be expensive by design. |
| Is there enough evidence? | Repeat the measurement and compare results before changing code. |

Not every expensive function should be optimized. First understand why the operation exists and whether reducing its execution time would introduce other problems.

---

# 5. Endpoint Profiling Reports

## 5.1. JWT Create

**Endpoint:** `/auth/jwt/create/`

**Report:** `1.534s _auth_jwt_create_ 1797173669.html`

### Session Information

| Metric | Result |
|---|---:|
| Total profiling duration | 1.534 s |
| Sample count | 85 |
| CPU time | 1.406 s |

### Main Execution Path

`TokenObtainPairView.post()`
→ `TokenObtainPairSerializer.is_valid()`
→ `run_validation()`
→ `validate()`
→ `authenticate()`
→ `ModelBackend.authenticate()`
→ `User.check_password()`
→ `pbkdf2_hmac()`

### Main Findings

#### 1. Password Verification

`pbkdf2_hmac()` consumed approximately **1.148 seconds**, which is about **74.8%** of the total profiling duration.

This is the most significant direct execution cost in this report.

Password hashing is intentionally computationally expensive. Its purpose is to make password guessing attacks more difficult.

**What to check:**

- Django's `PASSWORD_HASHERS` setting.
- The password hasher used by the user model.
- The configured number of iterations for the password hasher.
- Whether password verification is being performed more than once per request.

**Possible action:**

- Make sure password verification is not accidentally repeated.
- Do not reduce PBKDF2 iterations just to improve endpoint performance.
- If the cost is expected, document it as an intentional security-related cost rather than treating it as an ordinary optimization target.

#### 2. Lazy Import of SimpleJWT Backend

The report shows approximately **0.325 seconds** spent in the import and initialization path associated with SimpleJWT's token backend.

The relevant functions include:

- `get_token_backend()`
- `token_backend`
- `import_string()`
- `cached_import()`
- `import_module()`

This suggests that loading the token backend for the first time contributes a noticeable amount of execution time.

**What to check:**

- Whether the cost appears only on the first request.
- Whether subsequent requests reuse the already-loaded module and backend.
- Whether application startup and module initialization are being included in the measured request.

**Possible action:**

- Profile multiple consecutive requests.
- Compare the first request with the second and later requests.
- If this is only a first-use cost, consider whether initialization should happen during application startup instead of during the first user request.

Do not introduce eager initialization without measuring its effect on startup time and actual request latency.

#### 3. RefreshToken String Conversion

`RefreshToken.__str__()` consumed approximately **0.327 seconds** in the report's call tree.

This is another expensive section worth inspecting, particularly because token generation and serialization should not be assumed to be free.

**What to check:**

- The call path that leads to `RefreshToken.__str__()`.
- Whether the token backend initialization is included in this time.
- Whether this cost remains after the first request.
- Whether token generation or encoding is being performed unnecessarily more than once.

**Possible action:**

- Compare repeated requests.
- Inspect the token creation flow before changing anything.
- Avoid changing token behavior or security settings without understanding the underlying cost.

### JWT Create – Checklist Results

| Question | Finding |
|---|---|
| Total profiling duration | 1.534 s |
| Sample count | 85 |
| CPU time | 1.406 s |
| Three expensive functions / sections | `pbkdf2_hmac()`, SimpleJWT backend import path, `RefreshToken.__str__()` |
| Highest Self Time | `pbkdf2_hmac()` |
| Highest Inclusive Time | Authentication and password-verification execution path |
| Database operations? | Authentication involves user lookup; the report does not establish a separate database timing breakdown. |
| New database connection? | Not established as a significant cost in this report. |
| Import or Initialization? | Yes, SimpleJWT backend lazy import and initialization. |
| Does the cost exist in the second execution? | Not tested yet. |
| Is the bottleneck optimizable? | Some initialization overhead may be avoidable; password verification is intentional and should not be weakened for performance. |

### Next Steps for JWT Create

1. Profile the endpoint several times in the same application process.
2. Compare the first request with subsequent requests.
3. Check whether SimpleJWT import and initialization disappear from the later reports.
4. Check whether `pbkdf2_hmac()` remains the dominant cost.
5. Confirm that password verification happens only once.
6. Do not change password hashing parameters merely to reduce response time.

---

## 5.2. JWT Refresh

**Endpoint:** `/auth/jwt/refresh/`

**Report:** `0.059s _auth_jwt_refresh_ 1797175607.html`

### Session Information

| Metric | Result |
|---|---:|
| Total profiling duration | 0.0594 s |
| Sample count | 9 |
| CPU time | 0.0156 s |

**Important:** This report contains only 9 samples. Its results are preliminary and should be confirmed with repeated profiling.

### Main Execution Path

`TokenRefreshView.post()`
→ `TokenRefreshSerializer.is_valid()`
→ `run_validation()`
→ `validate()`
→ `UserManager.get()`
→ `QuerySet.get()`
→ QuerySet evaluation
→ Database connection and SQL execution

### Main Findings

#### 1. Database Connection Establishment

The report shows approximately **0.0481 seconds (48.1 ms)** spent in the database connection path:

- `ensure_connection()`
- `connect()`
- `get_new_connection()`
- `psycopg2.connect()`

This is approximately 81% of the total profiling duration.

The connection establishment cost is significantly higher than the SQL execution time in this report.

**What to check:**

- Django's `DATABASES` configuration.
- The `CONN_MAX_AGE` setting.
- Whether persistent database connections are enabled.
- Whether each request is establishing a new database connection.
- Whether the profiling process is reusing an existing connection.

**Possible action:**

- Test the endpoint with repeated requests in the same process.
- Compare the first request with subsequent requests.
- If a new connection is being created for every request, investigate whether persistent connections are appropriate for the deployment setup.
- Review Django's connection lifecycle and database configuration before changing anything.

Do not assume that increasing `CONN_MAX_AGE` is automatically the correct solution. Its suitability depends on the deployment model and connection management strategy.

#### 2. SQL Execution

The report shows approximately **0.00354 seconds (3.54 ms)** spent in SQL execution.

This is a relatively small part of the total profiling duration.

**What to check:**

- The actual SQL query generated by the ORM.
- Whether the query retrieves only the required data.
- Whether unnecessary fields are being loaded.
- Whether the query uses appropriate indexes.
- The database query plan using PostgreSQL's `EXPLAIN` or `EXPLAIN ANALYZE`, when appropriate.

**Possible action:**

At this stage, there is no strong evidence that SQL execution itself is the main bottleneck.

Do not add indexes or rewrite the query without evidence from the generated SQL and query plan.

#### 3. ORM Query Evaluation

The report includes:

- `UserManager.get()`
- `QuerySet.get()`
- `_fetch_all()`
- SQL compiler functions

These functions are part of Django ORM's query evaluation process.

**What to check:**

- Which user lookup is performed during token refresh.
- Whether the lookup is necessary for the current token configuration.
- Whether the ORM query is retrieving more information than required.
- Whether the same user is queried multiple times during one request.

**Possible action:**

Only consider changing the query if repeated profiling or SQL inspection reveals unnecessary database work.

### JWT Refresh – Checklist Results

| Question | Finding |
|---|---|
| Total profiling duration | 0.0594 s |
| Sample count | 9 |
| CPU time | 0.0156 s |
| Three expensive functions / sections | `psycopg2.connect()`, database connection initialization path, ORM QuerySet evaluation |
| Highest Self Time | `psycopg2.connect()` is the most prominent direct cost in the reported tree. |
| Highest Inclusive Time | Database connection establishment path (`ensure_connection()` → `connect()` → `get_new_connection()` → `psycopg2.connect()`) |
| Database operations? | Yes, the user lookup triggers ORM query evaluation and SQL execution. |
| New database connection? | Yes, the report shows `psycopg2.connect()`. |
| Import or Initialization? | No significant import or module initialization cost was identified in the reported findings. |
| Does the cost exist in the second execution? | Not tested yet. |
| Is the bottleneck optimizable? | Potentially. Connection reuse and connection lifecycle should be investigated first. SQL optimization is not currently supported by the measurements. |

### Next Steps for JWT Refresh

1. Repeat the profiling session to collect more samples.
2. Send multiple consecutive refresh requests in the same process.
3. Compare the first request with subsequent requests.
4. Check whether `psycopg2.connect()` still appears in subsequent requests.
5. Inspect `CONN_MAX_AGE` and Django's database connection lifecycle.
6. Inspect the generated SQL only if database query execution becomes a significant cost.
7. Avoid premature query or index optimization based on this report.

---


## 5.3. Inventory List by Warehouse

**Endpoint:** `/inventoryvs/?warehouse=<warehouse_id>`

**Reports:**
- `0.211s _inventoryvs__warehouse__id_1.html`
- `0.0729s _inventoryvs__warehouse__id_27.html`
- `0.0684s _inventoryvs__warehouse__id_76.html`

### Session Information

| Metric | Result |
|---|---:|
| Number of profiling sessions | 3 |
| First profiling duration | 0.2110 s |
| Second profiling duration | 0.0729 s |
| Third profiling duration | 0.0684 s |

**Important:** The first report includes a significant first-use initialization cost in the JWT authentication backend. The second and third reports were collected afterward and provide a better view of the recurring execution cost.

### Main Execution Path

`ListAPIView.dispatch()`
→ `initial()`
→ `perform_authentication()`
→ `request.user`
→ `JWTAuthentication.authenticate()`
→ `get_user()`
→ `list()`
→ `filter_queryset()`
→ `get_queryset()`
→ QuerySet evaluation
→ `serializer.data`
→ Nested serializers

### Main Findings

#### 1. JWT Authentication

Authentication is the most expensive part of the endpoint across all three reports.

In the first report, authentication consumed approximately **182.47 ms**. A significant part of this time was spent loading and initializing the SimpleJWT token backend for the first time.

The report shows the following functions in the initialization path:

- `get_token_backend()`
- `import_string()`
- `cached_import()`
- `import_module()`

This initialization cost was not observed in the second and third reports.

In the subsequent reports, authentication still consumed approximately:

- **52.63 ms** in the second report.
- **50.37 ms** in the third report.

The call stack shows that database connection establishment accounts for most of this recurring authentication cost.

The second report shows approximately **47.69 ms**, and the third report shows approximately **46.21 ms** spent in the connection establishment path.

Relevant functions include:

- `ensure_connection()`
- `connect()`
- `get_new_connection()`
- `_connect()`

The actual SQL execution time is much smaller, approximately 1.52–1.67 ms in these reports.

**What to check:**

- Django's `DATABASES` configuration.
- The `CONN_MAX_AGE` setting.
- Whether persistent database connections are enabled.
- Whether a new database connection is established for every request.
- Whether the profiling process reuses an existing database connection.
- Whether the connection lifecycle differs between the profiling environment and the actual deployment setup.

**Possible action:**

- Profile multiple consecutive requests in the same application process.
- Compare the first request with subsequent requests.
- Check whether database connection establishment still appears in later requests.
- Investigate Django's database connection lifecycle before changing `CONN_MAX_AGE`.

Do not assume that increasing `CONN_MAX_AGE` is automatically the correct solution. Its suitability depends on the deployment model and connection management strategy.

#### 2. QuerySet Evaluation and SQL Execution

The inventory queryset is evaluated during the execution of the `list()` method.

The reports show approximately:

- **6.29 ms** spent in queryset evaluation in the first report.
- **6.42 ms** in the second report.
- **5.87 ms** in the third report.

SQL execution itself is a relatively small part of the total execution time in the subsequent reports.

**What to check:**

- The SQL query generated by the inventory queryset.
- Whether the queryset retrieves only the required records.
- Whether the filtering by warehouse uses appropriate indexes.
- The database query plan using PostgreSQL's `EXPLAIN` or `EXPLAIN ANALYZE`, when appropriate.

**Possible action:**

At this stage, the reports do not provide strong evidence that SQL execution is the main bottleneck.

Do not add indexes or rewrite the queryset without inspecting the generated SQL and query plan.

#### 3. Serialization and Related Object Access

The `serializer.data` execution path consumed approximately:

- **19.97 ms** in the first report.
- **17.16 ms** in the second report.
- **14.53 ms** in the third report.

The reports also show nested serializer execution and related-object access through functions such as:

- `get_attribute()`
- `get_object()`
- `QuerySet.get()`
- `CategorySerializer`
- `UserSerializer`
- `ProjectSerializer`

These calls indicate that related objects are accessed during serialization.

Depending on how the relationships are accessed, this may result in additional database queries.

**What to check:**

- The number of SQL queries executed while serializing the inventory records.
- Whether related objects are queried repeatedly.
- Whether the current queryset uses `select_related()` or `prefetch_related()` where appropriate.
- Whether nested serializers access relationships that could be loaded together with the main queryset.

**Possible action:**

- Inspect the SQL query count for this endpoint.
- Check whether repeated queries are being generated for related objects.
- If unnecessary repeated queries are confirmed, consider using `select_related()` or `prefetch_related()` depending on the relationship type.
- Profile the endpoint again after any changes.

The current reports alone are not sufficient to conclude that an N+1 query problem exists.

### Inventory List by Warehouse – Checklist Results

| Question | Finding |
|---|---|
| Total profiling duration | 0.2110 s, 0.0729 s, and 0.0684 s across three reports. |
| Sample count | 19 samples in the second report and 17 samples in the third report. |
| CPU time | 0.0156 s in the second report and 0.03125 s in the third report. |
| Three expensive functions / sections | JWT authentication and database connection establishment, QuerySet evaluation, and serializer execution. |
| Highest Self Time | Database connection establishment is the most prominent recurring direct cost in the subsequent reports. |
| Highest Inclusive Time | Authentication execution path (`dispatch()` → `initial()` → `perform_authentication()` → `JWTAuthentication.authenticate()`). |
| Database operations? | Yes. User lookup, inventory QuerySet evaluation, and related-object access involve database operations. |
| New database connection? | Yes. The second and third reports show the database connection establishment path. |
| Import or Initialization? | Yes. The first report shows SimpleJWT backend lazy import and initialization. This cost was not observed in the subsequent reports. |
| Does the cost exist in the second execution? | The SimpleJWT initialization cost was not observed in the subsequent reports. However, database connection establishment remained present. |
| Is the bottleneck optimizable? | Potentially. Database connection reuse should be investigated first. Serialization and related-object queries also deserve further inspection, but query optimization should be based on SQL query counts and measurements. |

### Next Steps for Inventory List by Warehouse

1. Profile multiple consecutive requests in the same application process.
2. Investigate database connection establishment and inspect `CONN_MAX_AGE`.
3. Check whether database connections are reused between requests.
4. Measure the number of SQL queries executed by the endpoint.
5. Inspect the queries generated during nested serializer execution.
6. Check whether `select_related()` or `prefetch_related()` can reduce unnecessary related-object queries.
7. Repeat profiling after any optimization and compare the results with the current baseline.
8. Avoid premature query or index optimization without sufficient evidence.

---

## 5.4. Stock Entry List

**Endpoint:** `/stockentryvs/`

**Reports:**
- `20261214_193521_GET_0.5474345684051514_stockentryvs_.html`
- `20261214_193623_GET_0.5492854118347168_stockentryvs_.html`

### Session Information

| Metric | Report 1 | Report 2 |
|---|---:|---:|
| Total profiling duration | 0.5474 s | 0.5493 s |
| Sample count | 456 | 467 |
| CPU time | 0.4688 s | 0.3906 s |

Both reports have a similar total profiling duration and a relatively high sample count. This makes the observed execution pattern more useful for identifying potential bottlenecks than a report with only a few samples.

### Main Execution Path

The main execution path for this endpoint is:

`APIView.dispatch()`
→ `ListModelMixin.list()`
→ `get_queryset()`
→ `filter_queryset()`
→ `get_serializer()`
→ `serializer.data`
→ `to_representation()`
→ Nested serializer representation
→ Response rendering

Authentication is performed before the list operation:

`APIView.initial()`
→ `perform_authentication()`
→ `request.user`
→ `JWTAuthentication.authenticate()`
→ `get_user()`

### Main Findings

#### 1. Nested Serialization

The `list()` operation consumed approximately:

- **0.4878 seconds** in Report 1.
- **0.4938 seconds** in Report 2.

Most of this time was spent inside `serializer.data` and nested `to_representation()` calls.

The nested serialization path alone accounts for approximately:

- **0.4714 seconds** in Report 1.
- **0.4805 seconds** in Report 2.

This indicates that serialization is the main performance bottleneck in the current reports.

The endpoint does not appear to spend most of its time simply retrieving the initial StockEntry QuerySet. A considerable amount of execution time is spent converting the retrieved objects and their related data into the response representation.

**What to check:**

- The main StockEntry serializer.
- All nested serializers used by the StockEntry serializer.
- The number of nested serializer fields and relationships.
- Whether related objects are accessed repeatedly during serialization.
- Whether serializer methods or custom fields perform additional database operations.
- Whether the same related object is accessed more than once while serializing a record.

**Possible action:**

- Inspect the nested serializers and identify which relationships are accessed during serialization.
- Check whether all nested fields are actually required by the API response.
- Avoid unnecessary serializer method calls and repeated computations.
- Review how related objects are loaded by the original queryset.
- Do not remove response fields or change the API structure just to reduce serialization time without checking the actual requirements.

#### 2. Related Object Access and Possible N+1 Queries

The profiling reports show repeated ORM-related calls inside the nested serialization path, including:

- `get_attribute()`
- `get_object()`
- `get()`
- `filter()`
- `__len__()`
- `_fetch_all()`

These calls suggest that nested serializers access related objects while processing StockEntry records.

If these relationships are not loaded efficiently by the original queryset, accessing them during serialization can trigger additional database queries.

This may result in an N+1 query problem, particularly when a nested serializer accesses foreign-key, reverse, or many-to-many relationships for each StockEntry record.

However, Pyinstrument alone does not establish the exact number of SQL queries executed. The repeated ORM calls are an indication that related-object loading should be investigated, not proof that every call results in a separate SQL query.

**What to check:**

- Which related models are accessed by the nested serializers.
- Whether those relationships are foreign keys, one-to-one, reverse relations, or many-to-many relations.
- Whether the queryset uses `select_related()` for foreign-key and one-to-one relationships.
- Whether `prefetch_related()` is appropriate for reverse and many-to-many relationships.
- The actual number of SQL queries executed during one request.
- Whether the same related data is queried repeatedly for different StockEntry records.

**Possible action:**

- Inspect the generated SQL queries and measure the query count for this endpoint.
- Use `select_related()` for suitable single-valued relationships.
- Use `prefetch_related()` for suitable multi-valued relationships.
- Compare the query count and execution time before and after changing the queryset.
- Profile the endpoint again to determine whether the serialization time decreases.

Do not assume that adding `select_related()` or `prefetch_related()` will automatically solve the problem. First identify the relationships that are actually accessed and choose the appropriate loading strategy.

#### 3. QuerySet Evaluation

The initial QuerySet iteration and evaluation path accounts for approximately:

- **0.0164 seconds** in Report 1.
- **0.0133 seconds** in Report 2.

Compared with the time spent in nested serialization, this is a relatively small part of the request.

This suggests that evaluating the initial StockEntry QuerySet is not the primary bottleneck identified by these reports.

However, this timing should not be interpreted as the total time spent on all database operations during the request. Additional ORM access can occur inside nested serializers, so those operations need to be investigated separately.

**What to check:**

- The queryset returned by `get_queryset()`.
- Whether unnecessary records or fields are being retrieved.
- Whether filtering and ordering introduce expensive database operations.
- Whether related-object queries are executed later during serialization.
- The actual SQL queries and their execution times.

**Possible action:**

- Inspect the queryset and generated SQL.
- Check the query plan if a particular SQL query appears expensive.
- Avoid adding indexes or rewriting the initial queryset unless measurements show that it is necessary.
- Prioritize investigating related-object loading before treating the initial QuerySet evaluation as the main optimization target.

#### 4. Authentication Overhead

Authentication takes approximately:

- **0.0555 seconds** in Report 1.
- **0.0513 seconds** in Report 2.

The execution path is:

`perform_authentication()`
→ `request.user`
→ `_authenticate()`
→ `JWTAuthentication.authenticate()`
→ `get_user()`

Authentication is a noticeable part of the total request duration, but it is considerably smaller than the time spent in the list and serialization operations.

**What to check:**

- The user lookup performed by `JWTAuthentication`.
- Whether a new database connection is established during authentication.
- Whether the authentication overhead remains similar across repeated requests.
- Whether the user lookup is responsible for most of the authentication time.

**Possible action:**

- Compare authentication timing across multiple requests.
- Inspect the database connection behavior and user lookup.
- Investigate connection reuse if repeated profiling shows that connection establishment is a recurring cost.
- Avoid changing authentication behavior or security settings without understanding the underlying cause.

#### 5. Response Rendering

Response rendering takes approximately **1.7 ms** in both reports.

This is a very small part of the total request duration.

Therefore, response rendering does not appear to be a significant performance bottleneck for this endpoint.

**Possible action:**

No optimization is currently necessary in this area.

### Stock Entry List – Checklist Results

| Question | Finding |
|---|---|
| Total profiling duration | 0.5474 s and 0.5493 s |
| Sample count | 456 and 467 |
| CPU time | 0.4688 s and 0.3906 s |
| Three expensive functions / sections | Nested serializer representation, related-object access during serialization, and authentication |
| Highest Self Time | Should be confirmed directly from the Self Time column in the Pyinstrument reports; the main timing figures above describe execution paths and inclusive time. |
| Highest Inclusive Time | The `list()` → `serializer.data` → nested `to_representation()` execution path |
| Database operations? | Yes. QuerySet evaluation and ORM-related access are visible in the reports. |
| New database connection? | No separate recurring connection-establishment cost has been established as a main bottleneck in these reports. |
| Import or Initialization? | No significant import or initialization cost was identified in the main execution path. |
| Does the cost exist in the second execution? | Yes. Both reports show a similar total duration and serialization bottleneck. |
| Is the bottleneck optimizable? | Potentially. Nested serializer work and related-object loading should be investigated first. |

### Next Steps for Stock Entry List

1. Inspect the main StockEntry serializer and all nested serializers.
2. Identify every relationship accessed during serialization.
3. Inspect the queryset used by the list endpoint.
4. Measure the actual SQL query count for the endpoint to confirm or rule out an N+1 query problem.
5. Review the use of `select_related()` and `prefetch_related()` based on the relationships identified.
6. Check whether unnecessary nested fields or repeated serializer computations can be avoided.
7. Profile the endpoint again after each optimization.
8. Compare total profiling duration, serialization time, and SQL query count with the current baseline.

---

## 5.5. Inventory Retrieve

**Endpoint:** `/inventoryvs/<id>/`

**Reports:**
- `20261214_204552_GET_0.07306694984436035_inventoryvs_2_.html`
- `20261214_204714_GET_0.08504605293273926_inventoryvs_3_.html`

### Session Information

| Metric | Report 1 | Report 2 |
|---|---:|---:|
| Total profiling duration | 0.0731 s | 0.0850 s |
| Sample count | 21 | 22 |
| CPU time | 0.0313 s | 0.0313 s |

**Important:** Both reports contain a relatively low number of samples. Although they show similar execution patterns, the results should be confirmed with additional profiling sessions.

### Main Execution Path

The main execution path for this endpoint is:

`InventoryViewSets.dispatch()`
→ `initial()`
→ `perform_authentication()`
→ `JWTAuthentication.authenticate()`
→ `get_user()`

After authentication, the retrieve operation is executed:

`InventoryViewSets.retrieve()`
→ `get_object()`
→ `filter_queryset()`
→ `serializer.data`
→ `InventorySerializer.to_representation()`
→ `WareHouseSerializer.to_representation()`
→ Nested serializer representation

### Main Findings

#### 1. Database Connection Establishment During Authentication

The authentication path consumes approximately:

- **0.0512 seconds** in Report 1.
- **0.0639 seconds** in Report 2.

A considerable part of this time is spent establishing a database connection.

The relevant execution path is:

`JWTAuthentication.authenticate()`
→ `get_user()`
→ `UserManager.get()`
→ `QuerySet.get()`
→ `QuerySet._fetch_all()`
→ `SQLCompiler.execute_sql()`
→ `DatabaseWrapper.ensure_connection()`
→ `DatabaseWrapper.connect()`
→ `DatabaseWrapper.get_new_connection()`
→ `psycopg2.connect()`

The connection establishment path accounts for approximately:

- **0.0472 seconds (47.2 ms)** in Report 1.
- **0.0594 seconds (59.4 ms)** in Report 2.

This is a significant part of the total profiling duration.

The actual SQL execution time for the user lookup is comparatively small:

- Approximately **1.93 ms** in Report 1.
- Approximately **1.36 ms** in Report 2.

Therefore, the main observed cost in this authentication path is establishing the database connection rather than executing the user lookup query itself.

**What to check:**

- Django's `DATABASES` configuration.
- The `CONN_MAX_AGE` setting.
- Whether persistent database connections are enabled.
- Whether a new database connection is established for each request.
- How the development server handles database connections across request threads.
- Whether the application is reusing existing database connections.

**Possible action:**

- Profile multiple consecutive requests.
- Compare the first request with subsequent requests.
- Check whether `psycopg2.connect()` appears in every report.
- Inspect Django's database connection lifecycle.
- Investigate whether persistent connections are appropriate for the deployment environment.

Do not assume that increasing `CONN_MAX_AGE` is automatically the correct solution. First determine why a new connection is being established and how the application manages connections across requests.

#### 2. Inventory Object Retrieval and QuerySet Evaluation

The `get_object()` operation takes approximately:

- **9.67 ms** in Report 1.
- **7.09 ms** in Report 2.

The corresponding QuerySet evaluation takes approximately:

- **7.66 ms** in Report 1.
- **6.09 ms** in Report 2.

The execution path includes:

- `get_object()`
- `get_object_or_404()`
- `QuerySet.get()`
- `QuerySet.__len__()`
- `QuerySet._fetch_all()`
- `ModelIterable.__iter__()`
- `SQLCompiler.execute_sql()`

The actual SQL execution is relatively small compared with the connection establishment cost observed during authentication.

In Report 1, approximately 4.63 ms is spent executing the query, while Report 2 shows approximately 4.08 ms.

This suggests that retrieving the Inventory object is not the main performance bottleneck in these reports.

**What to check:**

- The queryset returned by `get_queryset()`.
- Whether the object lookup uses the expected primary key.
- Whether additional filters are applied unnecessarily.
- The generated SQL query.
- Whether the query uses appropriate indexes.
- Whether the queryset loads related objects that are not required.

**Possible action:**

- Inspect the generated SQL and query plan if the retrieval query becomes a significant cost.
- Avoid unnecessary filtering or additional database operations.
- Do not add indexes or rewrite the lookup without evidence that the query itself is expensive.

At this stage, there is no strong evidence that the initial Inventory object lookup needs optimization.

#### 3. Nested Serialization and Related Object Access

The serialization stage takes approximately:

- **9.35 ms** in Report 1.
- **13.07 ms** in Report 2.

The main execution path is:

`InventorySerializer.to_representation()`
→ `WareHouseSerializer.to_representation()`
→ Nested serializer fields

The reports show that related objects are accessed during serialization through Django ORM relationship descriptors.

In Report 1, the following relationship accesses are visible:

- `ProjectSerializer`: approximately 3.12 ms.
- `SupplierSerializer`: approximately 2.23 ms.

In Report 2:

- `SupplierSerializer`: approximately 4.82 ms.
- `ProjectSerializer`: approximately 4.27 ms.

The corresponding call paths include:

- `get_attribute()`
- `ForwardManyToOneDescriptor.__get__()`
- `ForwardManyToOneDescriptor.get_object()`
- `QuerySet.get()`
- `QuerySet._fetch_all()`
- `SQLCompiler.execute_sql()`

This indicates that accessing related objects during serialization can trigger additional database queries.

Since these accesses are performed while serializing a single Inventory object, this is not evidence of a list-style N+1 problem across multiple Inventory records. However, it does indicate that some related objects are being loaded lazily instead of being retrieved together with the original object.

**What to check:**

- The `InventorySerializer`.
- The nested `WareHouseSerializer`.
- The `ProjectSerializer` and `SupplierSerializer`.
- Which relationships are accessed during serialization.
- Whether `Project` and `Supplier` are foreign-key relationships.
- Whether the original queryset uses `select_related()` for these relationships.
- Whether nested serializers access additional relationships that are not immediately visible in the main serializer.

**Possible action:**

- Inspect the queryset used by the retrieve endpoint.
- Consider using `select_related()` for the foreign-key relationships accessed during serialization.
- Check whether other nested relationships require additional loading optimizations.
- Measure the SQL query count before and after changing the queryset.
- Run Pyinstrument again and compare serialization time.

For this endpoint, `select_related()` is worth investigating because the reports show lazy access to single-valued relationships during nested serialization.

Do not add relationships to `select_related()` without checking the actual serializer fields and model relationships.

#### 4. Authentication vs. Retrieve and Serialization

Comparing the two main execution stages:

| Operation | Report 1 | Report 2 |
|---|---:|---:|
| Authentication (`initial()`) | 51.17 ms | 63.89 ms |
| Retrieve (`retrieve()`) | 20.03 ms | 20.16 ms |
| Serialization | 9.35 ms | 13.07 ms |
| Object retrieval (`get_object()`) | 9.67 ms | 7.09 ms |

Authentication takes considerably more time than the actual retrieve operation.

This means that optimizing the serializer or the object lookup alone is unlikely to produce a large reduction in total request duration while the connection establishment overhead remains.

The authentication and retrieve timings are inclusive execution times. Nested operations are already included in their parent timings and must not be added together.

**Possible action:**

- Investigate database connection reuse first.
- Then review related-object loading during serialization.
- Re-profile the endpoint after each change to measure the actual impact.

#### 5. Import and Initialization

No significant import or lazy module initialization cost was identified in these two reports.

The most noticeable initialization-related cost is database connection establishment.

However, these reports alone cannot establish whether the connection cost is present for every request or depends on the request thread and connection lifecycle.

**What to check:**

- Whether the application establishes a new connection during every request.
- Whether subsequent requests reuse an existing connection.
- Whether the same behavior occurs when using the production-like application server instead of Django's development server.

**Possible action:**

- Profile several consecutive requests.
- Compare the connection establishment path across reports.
- Keep cold-start and warm-request measurements separate.

#### 6. Response Rendering

No significant response-rendering cost is visible in these reports.

The main execution time is spent inside authentication and the retrieve operation.

Therefore, response rendering does not currently appear to be a significant optimization target.

### Inventory Retrieve – Checklist Results

| Question | Finding |
|---|---|
| Total profiling duration | 0.0731 s and 0.0850 s |
| Sample count | 21 and 22 |
| CPU time | 0.0313 s in both reports |
| Three expensive functions / sections | Database connection establishment, authentication user lookup, and retrieve/serialization operations |
| Highest Self Time | The underlying database connection operation (`_connect()` / `psycopg2.connect()` path) |
| Highest Inclusive Time | Authentication path, particularly `perform_authentication()` and the user lookup |
| Database operations? | Yes. User lookup, Inventory retrieval, and related-object access during serialization. |
| New database connection? | Yes. Both reports show `get_new_connection()` and the underlying connection operation. |
| Import or Initialization? | No significant module import or lazy initialization cost was identified. Database connection establishment is the main initialization-related cost. |
| Does the cost exist in the second execution? | Yes. Both reports show database connection establishment, although they are separate request sessions and do not establish the behavior of every subsequent request. |
| Is the bottleneck optimizable? | Potentially. Database connection reuse should be investigated first. Related-object loading during serialization is another optimization opportunity. |

### Next Steps for Inventory Retrieve

1. Profile multiple consecutive requests to determine whether database connection establishment occurs repeatedly.
2. Inspect Django's database connection configuration and connection lifecycle.
3. Compare behavior between the development server and the production-like application server.
4. Inspect the Inventory queryset and its related-object loading strategy.
5. Review `InventorySerializer` and `WareHouseSerializer`, particularly the nested `Project` and `Supplier` fields.
6. Consider using `select_related()` for the relationships accessed during serialization.
7. Measure SQL query count before and after queryset changes.
8. Run Pyinstrument again after each optimization.
9. Compare total profiling duration, authentication time, object retrieval time, and serialization time with the current baseline.
---
## 5.6. Product List

**Endpoint:** `/productvs/`

**Reports:**
- `20261214_210038_GET_0.0769960880279541_productvs_.html`
- `20261214_210106_GET_0.10530948638916016_productvs_.html`

### Session Information

| Metric | Report 1 | Report 2 |
|---|---:|---:|
| Total profiling duration | 0.0770 s | 0.1053 s |
| Sample count | 23 | 26 |
| CPU time | 0.0313 s | 0.0625 s |

**Important:** Both reports contain a relatively low number of samples. Although they show a similar execution pattern, additional profiling sessions are recommended to confirm the results.

### Main Execution Path

The main execution path for this endpoint is:

`ProductViewSets.dispatch()`
→ `initial()`
→ `perform_authentication()`
→ `JWTAuthentication.authenticate()`
→ `get_user()`
→ `UserManager.get()`
→ Database connection and user lookup

After authentication, the list operation is executed:

`ProductViewSets.list()`
→ `ListSerializer.data`
→ `ListSerializer.to_representation()`
→ `ProductSerializer.to_representation()`
→ Nested serializers (`SupplierSerializer`, `CategorySerializer`)
→ Response rendering

### Main Findings

#### 1. Database Connection Establishment During Authentication

Authentication is the most expensive part of the endpoint in both reports.

The authentication path consumes approximately:

- **54.66 ms** in Report 1.
- **77.74 ms** in Report 2.

This accounts for approximately 71.0% and 73.8% of the respective total profiling durations.

The relevant execution path is:

`APIView.initial()`
→ `perform_authentication()`
→ `request.user`
→ `_authenticate()`
→ `JWTAuthentication.authenticate()`
→ `get_user()`
→ `UserManager.get()`
→ `QuerySet.get()`
→ `QuerySet._fetch_all()`
→ `SQLCompiler.execute_sql()`
→ `DatabaseWrapper.ensure_connection()`
→ `DatabaseWrapper.connect()`
→ `DatabaseWrapper.get_new_connection()`
→ `psycopg2.connect()`

The database connection establishment path accounts for approximately:

- **51.14 ms** in Report 1.
- **73.20 ms** in Report 2.

The actual SQL execution time for the user lookup is comparatively small:

- Approximately **4.37 ms** in Report 1.
- Approximately **3.54 ms** in Report 2.

Therefore, most of the observed authentication overhead comes from establishing a database connection rather than executing the user lookup query itself.

**What to check:**

- Django's `DATABASES` configuration.
- The `CONN_MAX_AGE` setting.
- Whether persistent database connections are enabled.
- Whether a new database connection is established for each request.
- How the Django Development Server manages database connections across requests.
- Whether the application reuses existing database connections.
- Whether the connection lifecycle differs between the profiling environment and the production-like deployment environment.

**Possible action:**

- Profile multiple consecutive requests in the same application process.
- Compare the first request with subsequent requests.
- Check whether `psycopg2.connect()` appears in every report.
- Inspect Django's database connection lifecycle.
- Investigate whether persistent connections are appropriate for the deployment environment.
- Compare connection behavior between the development server and the production-like application server.

Do not assume that increasing `CONN_MAX_AGE` is automatically the correct solution. First determine why new connections are being established and how the application manages connections across requests.

#### 2. Product QuerySet Evaluation and SQL Execution

The Product QuerySet evaluation path takes approximately:

- **7.38 ms** in Report 1.
- **10.39 ms** in Report 2.

The corresponding SQL execution path takes approximately:

- **5.39 ms** in Report 1.
- **6.40 ms** in Report 2.

The execution path includes:

- `QuerySet.__iter__()`
- `QuerySet._fetch_all()`
- `ModelIterable.__iter__()`
- `SQLCompiler.execute_sql()`
- `CursorDebugWrapper.execute()`
- `SQLCompiler.as_sql()`

The SQL execution time is relatively small compared with the authentication and database connection establishment overhead.

The second report also shows `get_related_selections()` during SQL query preparation, indicating that related-object selections are included in the query.

**What to check:**

- The queryset returned by `get_queryset()`.
- The generated SQL query.
- Whether the queryset retrieves only the required records and fields.
- Whether related objects are already loaded using `select_related()`.
- Whether filtering and ordering introduce unnecessary database operations.
- The query plan using PostgreSQL's `EXPLAIN` or `EXPLAIN ANALYZE`, when appropriate.

**Possible action:**

- Inspect the generated SQL and the current queryset.
- Verify that the existing related-object loading strategy matches the serializer requirements.
- Check the query plan if SQL execution becomes a significant cost.
- Avoid adding indexes or rewriting the queryset without evidence that the query itself is expensive.

At this stage, there is no strong evidence that the initial Product QuerySet is the main performance bottleneck.

#### 3. Serialization and Nested Serializers

The `list()` operation consumes approximately:

- **19.45 ms** in Report 1.
- **24.59 ms** in Report 2.

The nested serialization path accounts for approximately:

- **12.07 ms** in Report 1.
- **14.20 ms** in Report 2.

The main execution path is:

`ListSerializer.to_representation()`
→ `ProductSerializer.to_representation()`
→ `SupplierSerializer.to_representation()`
→ `CategorySerializer.to_representation()`

The reports also show calls to:

- `get_attribute()`
- `to_representation()`
- `_readable_fields`
- `get_fields()`

These functions are part of Django REST Framework's field resolution and serialization process.

This indicates that nested serializers contribute to the execution time of the endpoint.

However, their execution time is relatively small compared with authentication.

**What to check:**

- The `ProductSerializer`.
- The nested `SupplierSerializer` and `CategorySerializer`.
- Whether all nested fields are required by the API response.
- Whether related objects are loaded efficiently by the original queryset.
- Whether serializer methods perform unnecessary computations.
- Whether repeated field access introduces avoidable overhead.

**Possible action:**

- Inspect the nested serializers and their fields.
- Verify that the queryset loads the required related objects.
- Avoid unnecessary serializer computations.
- Do not remove response fields or change the API structure without checking the actual requirements.
- Profile the endpoint again after any changes.

The current reports do not provide strong evidence that serialization needs immediate optimization.

#### 4. Authentication vs. Product List

Comparing the two main execution stages:

| Operation | Report 1 | Report 2 |
|---|---:|---:|
| Authentication (`initial()`) | 54.66 ms | 77.74 ms |
| Product list (`list()`) | 19.45 ms | 24.59 ms |
| Product QuerySet evaluation | 7.38 ms | 10.39 ms |
| Product serialization | 12.07 ms | 14.20 ms |
| Response rendering | 0.98 ms | Negligible |

Authentication takes considerably more time than the actual Product list operation.

The main performance bottleneck is database connection establishment during JWT authentication.

This means that optimizing the Product serializer or queryset alone is unlikely to produce a significant reduction in total request duration while the connection establishment overhead remains.

The authentication and list timings are inclusive execution times. Nested operations are already included in their parent timings and must not be added together.

**Possible action:**

- Investigate database connection reuse first.
- Then review the Product queryset and serialization if necessary.
- Re-profile the endpoint after each change to measure the actual impact.

#### 5. Import and Initialization

No significant module import or lazy initialization cost was identified in these two reports.

The most noticeable initialization-related cost is database connection establishment through:

- `ensure_connection()`
- `connect()`
- `get_new_connection()`
- `psycopg2.connect()`

Both reports show this connection establishment path during authentication.

However, these reports alone cannot establish whether a new connection is created for every request or whether the behavior depends on the request thread and connection lifecycle.

**What to check:**

- Whether the application establishes a new connection during every request.
- Whether subsequent requests reuse an existing connection.
- Whether the same behavior occurs when using the production-like application server.

**Possible action:**

- Profile several consecutive requests.
- Compare the connection establishment path across reports.
- Keep cold-request and warm-request measurements separate.

#### 6. Response Rendering

Response rendering takes approximately **0.98 ms** in Report 1.

No significant response-rendering cost was identified in either report.

Therefore, response rendering does not currently appear to be a significant optimization target.

### Product List – Checklist Results

| Question | Finding |
|---|---|
| Total profiling duration | 0.0770 s and 0.1053 s |
| Sample count | 23 and 26 |
| CPU time | 0.0313 s and 0.0625 s |
| Three expensive functions / sections | Database connection establishment during authentication, Product QuerySet evaluation, and nested serialization |
| Highest Self Time | The underlying database connection operation (`_connect()` / `psycopg2.connect()` path) is the most prominent direct cost. |
| Highest Inclusive Time | Authentication execution path (`initial()` → `perform_authentication()` → `JWTAuthentication.authenticate()` → `get_user()`). |
| Database operations? | Yes. User lookup and Product QuerySet evaluation involve database operations. |
| New database connection? | Yes. Both reports show `get_new_connection()` and the underlying `psycopg2.connect()` operation. |
| Import or Initialization? | No significant module import or lazy initialization cost was identified. Database connection establishment is the main initialization-related cost. |
| Does the cost exist in the second execution? | Yes. Both reports show database connection establishment during authentication. However, additional testing is required to establish whether it occurs in every subsequent request. |
| Is the bottleneck optimizable? | Potentially. Database connection reuse should be investigated first. Product QuerySet and serialization optimization are lower priorities based on the current measurements. |

### Next Steps for Product List

1. Profile multiple consecutive requests in the same application process.
2. Compare the first request with subsequent requests.
3. Check whether `psycopg2.connect()` still appears in subsequent reports.
4. Inspect Django's database connection configuration and connection lifecycle.
5. Investigate `CONN_MAX_AGE` and persistent connection behavior.
6. Compare connection behavior between the development server and the production-like application server.
7. Inspect the Product queryset and generated SQL if further optimization is necessary.
8. Review the Product serializer and its nested serializers.
9. Run Pyinstrument again after any optimization.
10. Compare total profiling duration, authentication time, QuerySet evaluation, and serialization time with the current baseline.

---

### 5.7. StockEntry Retrieve

Two profiling reports were collected for the StockEntry retrieve endpoint using two different object IDs (`10` and `15`) to compare their execution paths and identify potential bottlenecks.

#### Session Information

| Metric | Request 1 (`10`) | Request 2 (`15`) |
|---|---:|---:|
| Total profiling duration | 81.89 ms | 99.36 ms |
| CPU time | 31.25 ms | 62.50 ms |
| Sample count | 25 | 29 |
| Authentication | 56.02 ms | 70.30 ms |
| Retrieve | 22.16 ms | 26.33 ms |
| Serializer | 15.85 ms | 17.98 ms |

#### Main Execution Path

The main execution path in both reports follows the same structure:

```text
DRF dispatch
├── initial()
│   └── perform_authentication()
│       └── JWTAuthentication.authenticate()
│           └── get_user()
│               └── Database connection
│
└── retrieve()
    ├── get_object()
    │   └── get_object_or_404()
    │       └── Database query
    │
    └── serializer.data
        └── to_representation()
            └── Related object access
                └── Additional database queries
```

#### Main Findings

##### 1. Database Connection During Authentication

Authentication is the most expensive part of both requests.

| Operation | Request 1 | Request 2 |
|---|---:|---:|
| Total authentication | 56.02 ms | 70.30 ms |
| Database connection establishment | 50.99 ms | 65.95 ms |
| User lookup SQL execution | 3.03 ms | 2.35 ms |

Most of the authentication time is spent establishing a PostgreSQL connection rather than executing the user lookup query.

The connection path includes:

```text
get_user()
└── execute_sql()
    └── cursor()
        └── ensure_connection()
            └── connect()
                └── get_new_connection()
                    └── psycopg2.connect()
```

The actual SQL execution takes only a few milliseconds, while connection establishment accounts for most of the time.

This behavior is consistent with the results observed in other profiled endpoints and should be investigated at the database connection configuration and lifecycle level.

##### 2. StockEntry Retrieval Query

The `get_object()` operation takes approximately:

- Request 1: 6.31 ms
- Request 2: 8.35 ms

The actual SQL execution takes approximately 4–5 ms in both reports.

No significant bottleneck was identified in the main StockEntry retrieval query.

##### 3. Serializer and Related Object Queries

Serialization takes a noticeable amount of time, even though the endpoint retrieves only one StockEntry instance.

| Operation | Request 1 | Request 2 |
|---|---:|---:|
| Total serialization | 15.85 ms | 17.98 ms |

The profiler shows multiple calls following this pattern:

```text
to_representation()
└── get_attribute()
    └── Related descriptor
        └── get_object()
            └── QuerySet evaluation
                └── execute_sql()
```

This indicates that accessing some related fields during serialization triggers additional database queries.

These queries are likely caused by lazy loading of related objects.

Potential optimization:

- Review the related fields accessed by the serializer.
- Use `select_related()` for appropriate ForeignKey and OneToOne relationships.
- Use `prefetch_related()` for appropriate ManyToMany and reverse ForeignKey relationships.
- Compare the number of executed queries before and after the changes.

The exact relationships responsible for these queries should be identified by inspecting the serializer and queryset implementation.

##### 4. Serializer Field Initialization

Some profiling time is also spent in DRF serializer internals, including:

- `_readable_fields`
- `get_fields()`
- `build_field()`
- `get_field_info()`

These operations are related to preparing serializer fields and accessing their metadata.

They contribute to the serialization overhead, but the additional related-object queries should be investigated first.

##### 5. Response Rendering

No significant response-rendering cost was observed in either report.

#### Summary

The profiling results identify two main areas worth investigating:

| Priority | Area | Observation |
|---|---|---|
| High | Database connection | Connection establishment dominates authentication time. |
| Medium | Related object queries | Serializer accesses trigger additional database queries. |
| Low | Serializer internals | Some time is spent preparing serializer fields. |
| Low | Main retrieve query | The primary StockEntry query takes only a few milliseconds. |

#### Next Steps

- [ ] Investigate database connection lifecycle and persistent connection settings.
- [ ] Review the StockEntry serializer and identify related fields that trigger additional queries.
- [ ] Evaluate `select_related()` and `prefetch_related()` where appropriate.
- [ ] Profile the endpoint again after applying optimizations.
- [ ] Compare execution time and database query count before and after changes.

**Note:** These reports were collected from individual requests and contain a relatively small number of profiler samples. They are useful for identifying expensive execution paths, but further testing under repeated requests and concurrent load is required for reliable performance conclusions.
# 6. Comparing Profiling Results

When profiling an endpoint before and after an optimization, keep the following conditions as consistent as possible:

- Same machine.
- Same Python version.
- Same Django settings.
- Same database configuration.
- Same database state and similar data volume.
- Same request payload.
- Same authentication state.
- Same profiling method.
- Similar application warm-up conditions.

For more reliable comparisons:

1. Run the endpoint multiple times.
2. Separate cold-start measurements from warm-request measurements.
3. Collect enough samples.
4. Compare the same metrics across runs.
5. Record the code changes between measurements.

A single profiling report is useful for discovering possible bottlenecks, but repeated measurements are necessary before concluding that a bottleneck is persistent.

## 7. Important Notes

- Pyinstrument is a sampling profiler. It does not record every Python instruction.
- Profiler overhead can affect measured execution time.
- Inclusive Time includes child function execution time.
- Do not add parent and child Inclusive Times together.
- A high Self Time does not automatically mean that a function should be optimized.
- Security-related operations such as password hashing may be intentionally expensive.
- Database connection establishment and SQL query execution are different costs.
- Profiling individual requests does not measure concurrent-user behavior. Use Locust for load, spike, stress, and capacity testing.

## 8. Current Conclusion

The first profiling results suggest two different areas worth investigating:

- **JWT Create:** Password verification is the dominant cost, while SimpleJWT lazy initialization may contribute additional first-request overhead.
- **JWT Refresh:** Database connection establishment is the dominant observed cost, while SQL execution is comparatively small.

The next step is to repeat both profiling sessions and distinguish first-request overhead from recurring request costs before implementing optimizations.