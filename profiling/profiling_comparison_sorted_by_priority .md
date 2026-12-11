# Profiling Candidates — Warelio

## 1. Purpose

This document defines how Warelio API endpoints are selected for profiling.

The goal is **not to profile every endpoint**. Use the four performance-test results — Load, Spike, Stress, and Capacity — to identify endpoints with high latency, failures, high request volume, or significant degradation under load.

The thresholds below are initial screening guidelines for this development environment. They are not universal performance standards or production SLAs.

## 2. Test Environment

- CPU: Intel Core i7-6700HQ, 4 cores / 8 logical processors
- Host RAM: approximately 12 GB
- Operating system: Windows 10 with WSL
- Application environment: Warelio running in Docker containers inside WSL

The application, database, and load generator share a resource-constrained machine. Results describe this test environment and should not be interpreted as production capacity.

## 3. Initial Latency Thresholds

For ordinary CRUD endpoints (list, retrieve, create, update), use these as initial screening thresholds.

### 3.1 P95

| P95 response time | Initial assessment |
|---|---|
| Below 500 ms | Good; normally no immediate profiling required |
| 500 ms – 1 s | Monitor; compare across test types |
| 1 s – 2 s | Investigate |
| Above 2 s | High-priority profiling candidate |

### 3.2 P99

| P99 response time | Initial assessment |
|---|---|
| Below 1 s | Good; normally no immediate profiling required |
| 1 s – 3 s | Monitor / investigate if repeated |
| 3 s – 5 s | Suspicious; investigate |
| Above 5 s | High-priority profiling candidate |

These thresholds are intended for ordinary CRUD endpoints under reasonably stable load. Authentication, complex reports, or intentionally expensive processing may need separate expectations.

Always consider request count alongside percentiles. With very few samples, P95/P99 can be unstable and may be dominated by one or two slow requests.

## 4. How to Interpret the Four Test Types

| Test type | What to look for |
|---|---|
| Load Test | Under expected and sustained load, investigate P95 above 1 s and P99 above 3 s. |
| Spike Test | Look for a sharp increase in P95/P99 compared with Load Test, even if absolute latency remains below the thresholds. |
| Stress Test | Focus on the latency trend and the point where the system becomes unstable or starts producing substantial failures. |
| Capacity Test | Identify the highest tested user load at which the system still maintains acceptable latency and a manageable failure rate. |

The same endpoint may behave well during Load Test but degrade sharply during Spike or Stress Test. That change matters and should not be hidden by looking only at absolute latency.

## 5. Latency Degradation

Use the Load Test as the reference point when comparing P95 across test types:

`Latency Degradation = P95 of the test / P95 of the Load Test`

| Load Test P95 | Other test P95 | Degradation |
|---:|---:|---:|
| 400 ms | 800 ms | 2× |
| 400 ms | 2 s | 5× |
| 400 ms | 8 s | 20× |

As an initial rule, degradation greater than **3×** should trigger investigation, provided test conditions and request mix are sufficiently comparable.

The ratio is not meaningful when the baseline P95 is zero, missing, or based on too few requests. Record absolute values and sample counts in those cases.

## 6. Failure-Rate Screening

| Failure rate | Initial assessment |
|---|---|
| Up to 1% | Review failure types; may be acceptable depending on cause |
| Above 1% | Investigate |
| Above 5% | High-priority investigation |

Do not classify every failure as a capacity problem. Before interpreting the failure rate:

- Separate expected application responses used by the Locust scenario from unexpected failures.
- Identify malformed requests or invalid test data.
- Separate authentication/test-flow errors from genuine server-side failures.
- Distinguish HTTP 4xx responses from server or infrastructure errors such as 5xx and gateway timeouts.
- Record raw failure count as well as percentage.

For example, a JWT Refresh request sent with an empty refresh token because the preceding JWT Create request did not return a usable token should be investigated as a test-flow issue first. It should not automatically be counted as evidence that the Refresh endpoint reached its capacity limit.

## 7. Endpoint Selection Criteria

### High-priority candidates

- P95 is above 2 seconds under a representative test.
- P99 is above 5 seconds and the endpoint has enough samples for the percentile to be meaningful.
- Failure rate is above 5% after test-flow and expected-response errors have been excluded.
- Latency degrades by more than 3× compared with Load Test under comparable conditions.
- The endpoint has both high request volume and elevated latency or failures.

### Candidates requiring further investigation

- P95 is above 1 second or P99 is above 3 seconds.
- The endpoint is fast during Load Test but degrades significantly during Spike, Stress, or Capacity testing.
- A low-volume endpoint has unusually high latency. Verify it with additional samples before assigning high priority.
- Failures appear concentrated on a particular endpoint or operation.

### Lower-priority endpoints

Endpoints can be left out of the initial profiling scope when they are consistently fast, stable, have sufficient sample counts, and do not show meaningful failures across the available tests. Reconsider them if later tests reveal a problem.

## 8. Results from the Four Locust Tests

The following results were read from the four uploaded Locust `*_requests.csv` files. The final `Aggregated` row was used for test-level totals; endpoint rows were used for endpoint-level comparisons.

### 8.1 Test-level summary

| Test | Total requests | Failures | Failure rate | Aggregate P95 | Aggregate P99 | Throughput |
|---|---:|---:|---:|---:|---:|---:|
| Load | 216,228 | 0 | 0.00% | 890 ms | 1,200 ms | 30.19 req/s |
| Spike | 10,701 | 428 | 4.00% | 23,000 ms | 60,000 ms | 13.07 req/s |
| Stress | 324,967 | 0 | 0.00% | 9,500 ms | 11,000 ms | 33.92 req/s |
| Capacity | 236,101 | 0 | 0.00% | 2,900 ms | 3,700 ms | 37.52 req/s |

**Interpretation:**

- **Load:** The baseline test completed with no recorded failures. Aggregate P95 was 890 ms.
- **Capacity:** Aggregate P95 increased to 2.9 seconds and P99 to 3.7 seconds, while throughput reached 37.52 requests/second. This indicates measurable latency degradation at the tested capacity level.
- **Stress:** Aggregate P95 reached 9.5 seconds and P99 reached 11 seconds, with no recorded failures. The broad degradation across many endpoints suggests system-wide contention or saturation under this test, rather than proving that every endpoint has an independent code-level bottleneck.
- **Spike:** The aggregate failure rate was 4%. Aggregate P95 was 23 seconds and P99 reached 60 seconds. Several endpoints reached the 60-second response-time ceiling. The Spike run also had a much smaller request sample and lower aggregate throughput than the other tests, so its percentiles should not be compared as if all test conditions were identical.

The CSVs do not contain the user count, spawn rate, test duration, or failure exception details. Those values must be taken from the Locust run configuration/UI and failure CSVs if they are needed for a complete test record.

### 8.2 Endpoint profiling priorities

Priorities below are based on the combined evidence from latency, request volume, failures, and sample count. They are profiling order recommendations, not proof of the underlying cause.

#### Priority 1 — Profile first

| Endpoint | Load P95 / n | Capacity P95 / n | Stress P95 / n | Spike P95 / n | Reason |
|---|---:|---:|---:|---:|---|
| `POST /auth/jwt/create/` | 1,300 ms / 11,268 | 3,400 ms / 11,635 | 10,000 ms / 19,649 | 60,000 ms / 917 | Highest latency across tests; high sample counts; P95 reaches the 60-second ceiling in Spike. |
| `POST /auth/jwt/refresh/` | 820 ms / 13,099 | 2,800 ms / 14,376 | 9,500 ms / 16,396 | 7,600 ms / 628 | Spike recorded 339 failures out of 628 requests (53.98%). Validate the Locust JWT flow and inspect failure details before attributing this to the endpoint implementation. |
| `GET /inventoryvs/warehouse/[id]` | 810 ms / 15,803 | 2,800 ms / 17,649 | 9,500 ms / 24,317 | 9,700 ms / 853 | Very high request volume in Load, Capacity, and Stress; 11 Spike failures; latency degrades substantially under higher pressure. |

**Important JWT prerequisite:** Before profiling Refresh, verify that JWT Create reliably returns a usable refresh token and that the Locust task passes that token to Refresh. The requests CSV shows counts and timings, but not failure response bodies or exception details. Therefore the 339 Refresh failures cannot yet be classified as application failures, invalid test data, or a broken test flow.

#### Priority 2 — Profile after Priority 1

| Endpoint | Load P95 / n | Capacity P95 / n | Stress P95 / n | Spike P95 / n | Reason |
|---|---:|---:|---:|---:|---|
| `GET /stockentryvs/` | 870 ms / 7,265 | 2,800 ms / 7,840 | 9,500 ms / 10,915 | 8,100 ms / 325 | High-volume list endpoint; latency rises substantially under Stress; 4 Spike failures. Inspect queryset evaluation, pagination, serialization, and query count. |
| `GET /inventoryvs/[id]` | 820 ms / 8,164 | 2,800 ms / 8,861 | 9,500 ms / 12,074 | 7,500 ms / 438 | High request volume and clear Stress degradation; useful comparison with the warehouse-specific inventory endpoint. |
| `GET /productvs/` | 840 ms / 4,858 | 2,800 ms / 5,407 | 9,500 ms / 7,336 | 19,000 ms / 233 | List endpoint with elevated Spike P95 and 4 Spike failures; Spike sample is smaller, so validate with a repeat run. |
| `GET /stockentryvs/[id]` | 820 ms / 7,158 | 2,800 ms / 7,882 | 9,500 ms / 10,859 | 7,700 ms / 355 | High volume and degradation under Stress; inspect retrieve-path queries and related-object access. |

For list and retrieve endpoints, inspect ORM query count, N+1 patterns, `select_related` / `prefetch_related`, pagination, serializer work, and response payload size. These are investigation targets, not assumed causes.

#### Priority 3 — Do not profile individually yet; validate with targeted reruns

Several other endpoints show high P95 values during Stress, and some show high Spike percentiles. However, many have low Spike sample counts (for example, fewer than 100 requests), making P95/P99 unstable. In addition, Stress degradation is broad across the endpoint set.

The complete Priority 3 endpoint list and its order are shown in Section 8.3. Do not select these for immediate code-level profiling based only on their Spike percentiles. Repeat the relevant scenario with enough requests, inspect failure details, and compare the same endpoint under equivalent conditions first.

### 8.3 Complete endpoint order (same order as the sorted Excel/CSV)

The table below lists **all 57 endpoints** in the exact profiling-priority order used in `profiling_comparison_sorted_by_priority.xlsx` and `profiling_comparison_sorted_by_priority.csv`. Start at the top and move down only after completing or explicitly deferring the earlier candidates. Priority 3 is a validation/defer group, not a recommendation to profile all of those endpoints immediately.

| Overall order | Priority | Endpoint |
|---:|---|---|
| 1 | P1 — Profile first | `/auth/jwt/create/` |
| 2 | P1 — Profile first | `/auth/jwt/refresh/` |
| 3 | P1 — Profile first | `/inventoryvs/warehouse/[id]` |
| 4 | P2 — Profile after P1 | `/stockentryvs/` |
| 5 | P2 — Profile after P1 | `/inventoryvs/[id]` |
| 6 | P2 — Profile after P1 | `/productvs/` |
| 7 | P2 — Profile after P1 | `/stockentryvs/[id]` |
| 8 | P3 — Validate / defer | `/suppliervs/create/invalid` |
| 9 | P3 — Validate / defer | `/projectvs/delete` |
| 10 | P3 — Validate / defer | `/productvs/create/invalid` |
| 11 | P3 — Validate / defer | `/suppliervs/create` |
| 12 | P3 — Validate / defer | `/categoryvs/[id]` |
| 13 | P3 — Validate / defer | `/stock_requstvs/[id]` |
| 14 | P3 — Validate / defer | `/warehouevs/delete` |
| 15 | P3 — Validate / defer | `/stock_requstvs/{id}/complete/invalid` |
| 16 | P3 — Validate / defer | `/suppliervs/update` |
| 17 | P3 — Validate / defer | `/categoryvs/create/` |
| 18 | P3 — Validate / defer | `/suppliervs/update/invalid` |
| 19 | P3 — Validate / defer | `/categoryvs/update/invalid` |
| 20 | P3 — Validate / defer | `/productvs/[id]` |
| 21 | P3 — Validate / defer | `/warehouevs/[id]` |
| 22 | P3 — Validate / defer | `/stock_requstvs/create/invalid` |
| 23 | P3 — Validate / defer | `/stock_requstvs/` |
| 24 | P3 — Validate / defer | `/stock_requstvs_item/create/invalid` |
| 25 | P3 — Validate / defer | `/stock_requstvs/{id}/complete/` |
| 26 | P3 — Validate / defer | `/categoryvs/delete` |
| 27 | P3 — Validate / defer | `/stock_requstvs_item/update/invalid` |
| 28 | P3 — Validate / defer | `/stock_requstvs/{id}/approve/` |
| 29 | P3 — Validate / defer | `/stock_requstvs_item/list` |
| 30 | P3 — Validate / defer | `/projectvs/update/invalid` |
| 31 | P3 — Validate / defer | `/warehouevs/create/invalid` |
| 32 | P3 — Validate / defer | `/productvs/update` |
| 33 | P3 — Validate / defer | `/warehouevs/create/` |
| 34 | P3 — Validate / defer | `/warehouevs/update/invalid` |
| 35 | P3 — Validate / defer | `/productvs/update/invalid` |
| 36 | P3 — Validate / defer | `/warehouevs/update` |
| 37 | P3 — Validate / defer | `/projectvs/create` |
| 38 | P3 — Validate / defer | `/projectvs/create/invalid` |
| 39 | P3 — Validate / defer | `/categoryvs/update` |
| 40 | P3 — Validate / defer | `/suppliervs/[id]` |
| 41 | P3 — Validate / defer | `/warehouevs/` |
| 42 | P3 — Validate / defer | `/stockentryvs/create/` |
| 43 | P3 — Validate / defer | `/projectvs/[id]` |
| 44 | P3 — Validate / defer | `/stock_requstvs_item/delete` |
| 45 | P3 — Validate / defer | `/productvs/delete` |
| 46 | P3 — Validate / defer | `/projectvs/update` |
| 47 | P3 — Validate / defer | `/projectvs/` |
| 48 | P3 — Validate / defer | `/productvs/create/` |
| 49 | P3 — Validate / defer | `/stock_requstvs_item/[id]` |
| 50 | P3 — Validate / defer | `/stockentryvs/create/invalid` |
| 51 | P3 — Validate / defer | `/suppliervs/delete` |
| 52 | P3 — Validate / defer | `/stock_requstvs/create` |
| 53 | P3 — Validate / defer | `/categoryvs/` |
| 54 | P3 — Validate / defer | `/suppliervs/` |
| 55 | P3 — Validate / defer | `/categoryvs/create/invalid` |
| 56 | P3 — Validate / defer | `/stock_requstvs_item/update` |
| 57 | P3 — Validate / defer | `/stock_requstvs_item/create` |

### 8.4 Main findings and interpretation

1. **JWT Create is the clearest first profiling target.** Its P95 increases from 1.3 seconds in Load to 3.4 seconds in Capacity, 10 seconds in Stress, and 60 seconds in Spike.
2. **JWT Refresh needs a test-flow investigation before code profiling.** Its Spike failure rate is 53.98% (339/628). This is a strong signal to investigate, but the requests CSV alone cannot identify why those requests failed.
3. **Inventory by warehouse is a high-volume candidate.** It receives 15,803 Load requests, 17,649 Capacity requests, and 24,317 Stress requests. It also records 11 Spike failures.
4. **Stress results indicate a broad system-level problem.** Many unrelated endpoints have P95 around 9.4–10 seconds and P99 around 10–13 seconds, with zero recorded failures. Investigate shared bottlenecks (application workers, database connections, CPU, memory, and the load generator) alongside endpoint profiling.
5. **Do not treat every 60-second Spike percentile as an endpoint-specific defect.** The 60-second ceiling appears across many low-volume endpoints and may reflect timeout/saturation behavior. Confirm using Locust failure details and a controlled rerun.

## 9. Consolidated Candidate Matrix

The complete endpoint-by-endpoint comparison is generated by `analyze_profiling.py`. Use the sorted file `profiling_comparison_sorted_by_priority.xlsx` (or its CSV equivalent) as the ranked working list. The order in Section 8.3 matches those files. Keep each test's measurements separate; do not combine them into one average.

For every endpoint, record request count, failure count, failure rate, P95, P99, and throughput for each test. The script also calculates P95 degradation ratios against Load when the sample count is at least 100.

## 10. Profiling Workflow

1. Validate the Locust JWT Create / Refresh flow. Refresh must not be called with an empty, missing, or unusable token.
2. Inspect the Spike failure CSV/details to classify the 428 failures, especially the 339 Refresh failures.
3. Start profiling with `POST /auth/jwt/create/`.
4. Investigate `POST /auth/jwt/refresh/` after validating its test flow.
5. Profile `GET /inventoryvs/warehouse/[id]`.
6. Continue with Priority 2 endpoints: `GET /stockentryvs/`, `GET /inventoryvs/[id]`, `GET /productvs/`, and `GET /stockentryvs/[id]`.
7. For each selected endpoint, inspect application execution, ORM query count, serialization, and database queries. For concurrency-only degradation, also inspect shared application/database resources while the test is running.
8. Make one optimization at a time and repeat the relevant test.
9. Compare new results with the original baseline under equivalent test conditions.

## 11. Profiling Checklist

For each selected endpoint:

- [ ] Confirm the exact URL, HTTP method, request payload, authentication state, and expected response.
- [ ] Reproduce the request outside Locust to establish a single-request baseline.
- [ ] Profile application execution time and identify expensive functions.
- [ ] Count SQL queries and inspect query duration.
- [ ] Check for N+1 queries and unnecessary related-object loading.
- [ ] Inspect serializer fields, nested serializers, and response payload size.
- [ ] Check pagination and whether the endpoint loads more rows than required.
- [ ] Check indexes and query plans for slow database queries.
- [ ] During concurrent tests, observe CPU, RAM, database connections, worker utilization, and connection-pool limits.
- [ ] Change one thing at a time and rerun the same test scenario.

## 12. Interpretation Notes and Limitations

- These thresholds are initial project-specific screening values, not universal definitions of good or bad API performance.
- Hardware limits, WSL, Docker resource sharing, database state, dataset size, request mix, and Locust load-generator capacity can all affect results.
- Compare tests only when environment, dataset, request mix, user count, spawn rate, duration, and measurement method are sufficiently similar.
- P95 and P99 describe observed response-time distributions; they do not explain why a request was slow.
- A high percentile on a low request count needs additional validation.
- Profiling adds overhead. Do not compare profiled response times directly with ordinary benchmark results as if measurement conditions were identical.
- A slow endpoint is a profiling candidate, not proof of a specific code or database problem.
- The uploaded request-statistics CSVs do not expose failure exception details. Use Locust failure exports/logs to classify failures.
- Aggregate throughput and latency do not establish the exact number of concurrent users or the machine's theoretical capacity.

## 13. Current Next Steps

1. Fix or validate the JWT Create / Refresh Locust task flow.
2. Inspect the 428 Spike failures and identify their actual response/error types.
3. Profile JWT Create first.
4. Profile JWT Refresh only after confirming valid refresh-token handling.
5. Profile the warehouse inventory endpoint.
6. Continue through the Priority 2 list.
7. Investigate shared system resource saturation during Stress Test.

The objective is to identify real Warelio bottlenecks using evidence, rather than profiling every endpoint without prioritization.
