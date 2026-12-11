# Locust Profiling Comparison

> Screening report generated from Locust `*_requests.csv` files. It identifies candidates; it does not establish root causes.

## Test-level summary

| Test | Requests | Failures | Failure rate | Aggregate P95 | Aggregate P99 | Throughput |
|---|---:|---:|---:|---:|---:|---:|
| Load | 216,228 | 0 | 0.00% | 890 ms | 1200 ms | 30.19 req/s |
| Spike | 10,701 | 428 | 4.00% | 23000 ms | 60000 ms | 13.07 req/s |
| Stress | 324,967 | 0 | 0.00% | 9500 ms | 11000 ms | 33.92 req/s |
| Capacity | 236,101 | 0 | 0.00% | 2900 ms | 3700 ms | 37.52 req/s |

## Inputs

- **Load:** `Locust_2026-12-08-13h51_locustfile.py_http___nginx-dj-warelio_requests.csv`
- **Spike:** `Locust_2026-12-10-08h28_locustfile.py_http___nginx-dj-warelio_requests.csv`
- **Stress:** `Locust_2026-12-09-15h58_locustfile.py_http___nginx-dj-warelio_requests.csv`
- **Capacity:** `Locust_2026-12-08-16h54_locustfile.py_http___nginx-dj-warelio_requests.csv`

## Endpoint comparison

All values are kept separate by test. Percentiles from small samples should be treated cautiously.

| Endpoint | Load n / P95 / P99 | Spike n / P95 / P99 / failures | Stress n / P95 / P99 | Capacity n / P95 / P99 |
|---|---:|---:|---:|---:|
| `/auth/jwt/create/` | 11,268 / 1300 / 1700 | 917 / 60000 / 60000 / 9 fail | 19,649 / 10000 / 15000 | 11,635 / 3400 / 4400 |
| `/stock_requstvs/[id]` | 1,116 / 830 / 1100 | 58 / 48000 / 60000 / 2 fail | 1,714 / 9600 / 11000 | 1,260 / 2800 / 3500 |
| `/projectvs/delete` | 1,549 / 820 / 1100 | 64 / 39000 / 60000 / 3 fail | 2,444 / 9500 / 10000 | 1,782 / 2800 / 3400 |
| `/warehouevs/delete` | 1,607 / 840 / 1200 | 75 / 36000 / 60000 / 2 fail | 2,383 / 9600 / 11000 | 1,686 / 2900 / 3700 |
| `/suppliervs/create/invalid` | 3,234 / 810 / 1100 | 147 / 28000 / 60000 / 4 fail | 4,723 / 9400 / 11000 | 3,351 / 2800 / 3400 |
| `/categoryvs/delete` | 1,630 / 810 / 1100 | 86 / 27000 / 60000 / 1 fail | 2,487 / 9500 / 10000 | 1,752 / 2800 / 3500 |
| `/stock_requstvs/create/invalid` | 693 / 870 / 1300 | 37 / 26000 / 60000 / 1 fail | 1,190 / 9500 / 11000 | 804 / 2800 / 3400 |
| `/productvs/create/invalid` | 3,128 / 820 / 1100 | 143 / 26000 / 60000 / 3 fail | 4,870 / 9500 / 11000 | 3,583 / 2800 / 3600 |
| `/stock_requstvs/` | 1,018 / 820 / 1000 | 46 / 26000 / 60000 / 1 fail | 1,803 / 9500 / 12000 | 1,228 / 2800 / 3600 |
| `/stock_requstvs/{id}/complete/invalid` | 1,777 / 790 / 1100 | 94 / 26000 / 60000 / 2 fail | 2,945 / 9500 / 10000 | 2,010 / 2800 / 3600 |
| `/suppliervs/create` | 3,187 / 840 / 1100 | 149 / 25000 / 60000 / 3 fail | 4,700 / 9500 / 11000 | 3,436 / 2800 / 3600 |
| `/productvs/` | 4,858 / 840 / 1100 | 233 / 19000 / 60000 / 4 fail | 7,336 / 9500 / 12000 | 5,407 / 2800 / 3600 |
| `/projectvs/create` | 3,157 / 810 / 1100 | 154 / 19000 / 55000 / 1 fail | 4,891 / 9500 / 13000 | 3,527 / 2800 / 3600 |
| `/stock_requstvs_item/create/invalid` | 2,060 / 820 / 1100 | 77 / 19000 / 60000 / 1 fail | 2,933 / 9400 / 10000 | 2,041 / 2800 / 3500 |
| `/stock_requstvs/{id}/complete/` | 1,746 / 800 / 1100 | 78 / 18000 / 60000 / 1 fail | 2,923 / 9500 / 11000 | 2,068 / 2900 / 3500 |
| `/stockentryvs/create/` | 4,721 / 810 / 1100 | 225 / 18000 / 56000 / 1 fail | 7,138 / 9500 / 11000 | 5,266 / 2800 / 3600 |
| `/warehouevs/[id]` | 4,855 / 830 / 1100 | 222 / 16000 / 60000 / 2 fail | 7,276 / 9500 / 12000 | 5,133 / 2800 / 3600 |
| `/inventoryvs/warehouse/[id]` | 15,803 / 810 / 1100 | 853 / 9700 / 60000 / 11 fail | 24,317 / 9500 / 11000 | 17,649 / 2800 / 3600 |
| `/stock_requstvs_item/delete` | 1,010 / 820 / 1100 | 29 / 9300 / 48000 / 0 fail | 1,485 / 9500 / 10000 | 1,001 / 2700 / 3200 |
| `/productvs/[id]` | 4,723 / 860 / 1100 | 196 / 9200 / 60000 / 2 fail | 7,275 / 9500 / 11000 | 5,335 / 2800 / 3700 |
| `/productvs/delete` | 1,675 / 860 / 1200 | 65 / 9100 / 54000 / 0 fail | 2,396 / 9500 / 12000 | 1,753 / 2800 / 3700 |
| `/projectvs/update` | 3,201 / 840 / 1200 | 145 / 8800 / 55000 / 0 fail | 4,773 / 9500 / 10000 | 3,346 / 2900 / 3600 |
| `/suppliervs/update/invalid` | 3,292 / 830 / 1100 | 164 / 8100 / 60000 / 2 fail | 4,787 / 9500 / 11000 | 3,472 / 2900 / 3500 |
| `/stockentryvs/` | 7,265 / 870 / 1200 | 325 / 8100 / 60000 / 4 fail | 10,915 / 9500 / 11000 | 7,840 / 2800 / 3600 |
| `/categoryvs/[id]` | 4,753 / 820 / 1200 | 276 / 8100 / 60000 / 3 fail | 7,246 / 9500 / 11000 | 5,382 / 2800 / 3600 |
| `/suppliervs/update` | 3,177 / 830 / 1100 | 141 / 8100 / 60000 / 2 fail | 4,781 / 9400 / 11000 | 3,456 / 2800 / 3800 |
| `/productvs/create/` | 3,177 / 840 / 1200 | 153 / 7700 / 26000 / 0 fail | 4,758 / 9500 / 11000 | 3,443 / 2800 / 3600 |
| `/categoryvs/update` | 3,135 / 830 / 1100 | 193 / 7700 / 50000 / 1 fail | 4,919 / 9500 / 11000 | 3,585 / 2800 / 3600 |
| `/suppliervs/[id]` | 4,717 / 830 / 1100 | 209 / 7700 / 26000 / 1 fail | 7,191 / 9500 / 12000 | 5,171 / 2800 / 3700 |
| `/projectvs/` | 4,862 / 820 / 1100 | 201 / 7700 / 32000 / 0 fail | 7,198 / 9500 / 11000 | 5,196 / 2800 / 3700 |
| `/stock_requstvs/{id}/approve/` | 1,733 / 820 / 1100 | 100 / 7700 / 60000 / 1 fail | 2,910 / 9500 / 10000 | 2,103 / 2800 / 3600 |
| `/stockentryvs/[id]` | 7,158 / 820 / 1100 | 355 / 7700 / 60000 / 4 fail | 10,859 / 9500 / 11000 | 7,882 / 2800 / 3500 |
| `/categoryvs/update/invalid` | 3,230 / 840 / 1100 | 171 / 7700 / 60000 / 2 fail | 4,871 / 9400 / 11000 | 3,503 / 2800 / 3600 |
| `/categoryvs/create/` | 3,277 / 830 / 1200 | 160 / 7600 / 60000 / 2 fail | 4,914 / 9500 / 12000 | 3,561 / 2800 / 3600 |
| `/warehouevs/` | 4,907 / 830 / 1100 | 217 / 7600 / 36000 / 1 fail | 7,074 / 9500 / 11000 | 5,211 / 2800 / 3500 |
| `/warehouevs/create/invalid` | 3,193 / 830 / 1200 | 136 / 7600 / 45000 / 1 fail | 4,669 / 9500 / 11000 | 3,401 / 2800 / 3500 |
| `/auth/jwt/refresh/` | 13,099 / 820 / 1100 | 628 / 7600 / 48000 / 339 fail | 16,396 / 9500 / 11000 | 14,376 / 2800 / 3600 |
| `/stock_requstvs_item/[id]` | 3,117 / 820 / 1100 | 126 / 7600 / 26000 / 0 fail | 4,252 / 9500 / 12000 | 3,247 / 2800 / 3800 |
| `/projectvs/create/invalid` | 3,242 / 790 / 1100 | 165 / 7600 / 55000 / 1 fail | 4,693 / 9500 / 12000 | 3,515 / 2800 / 3700 |
| `/stock_requstvs_item/update/invalid` | 2,001 / 810 / 1100 | 87 / 7600 / 60000 / 1 fail | 2,793 / 9400 / 11000 | 2,128 / 2800 / 3700 |
| `/inventoryvs/[id]` | 8,164 / 820 / 1100 | 438 / 7500 / 19000 / 1 fail | 12,074 / 9500 / 11000 | 8,861 / 2800 / 3600 |
| `/projectvs/[id]` | 4,747 / 820 / 1100 | 231 / 7500 / 31000 / 1 fail | 7,418 / 9500 / 11000 | 5,273 / 2800 / 3600 |
| `/suppliervs/delete` | 1,607 / 820 / 1100 | 59 / 7500 / 36000 / 0 fail | 2,394 / 9500 / 11000 | 1,760 / 2800 / 3500 |
| `/warehouevs/create/` | 3,098 / 820 / 1100 | 151 / 7500 / 57000 / 1 fail | 4,793 / 9500 / 12000 | 3,445 / 2800 / 3800 |
| `/stockentryvs/create/invalid` | 4,823 / 800 / 1100 | 194 / 7500 / 35000 / 0 fail | 7,185 / 9500 / 12000 | 5,333 / 2800 / 3600 |
| `/warehouevs/update/invalid` | 3,144 / 800 / 1100 | 152 / 7500 / 56000 / 1 fail | 4,746 / 9500 / 11000 | 3,361 / 2800 / 3400 |
| `/productvs/update` | 3,163 / 830 / 1100 | 144 / 7500 / 49000 / 1 fail | 4,841 / 9400 / 11000 | 3,555 / 2800 / 3600 |
| `/stock_requstvs/create` | 672 / 850 / 1100 | 42 / 7400 / 23000 / 0 fail | 1,153 / 9600 / 11000 | 768 / 2800 / 3700 |
| `/categoryvs/` | 4,789 / 830 / 1100 | 263 / 7400 / 42000 / 0 fail | 7,300 / 9500 / 12000 | 5,338 / 2800 / 3700 |
| `/projectvs/update/invalid` | 3,261 / 830 / 1100 | 135 / 7400 / 52000 / 1 fail | 4,777 / 9500 / 12000 | 3,582 / 2800 / 3400 |
| `/productvs/update/invalid` | 3,190 / 830 / 1200 | 153 / 7300 / 52000 / 1 fail | 4,821 / 9600 / 11000 | 3,490 / 2800 / 3500 |
| `/suppliervs/` | 4,777 / 830 / 1200 | 231 / 7300 / 26000 / 0 fail | 7,177 / 9500 / 11000 | 5,275 / 2900 / 3600 |
| `/stock_requstvs_item/update` | 1,998 / 860 / 1200 | 82 / 7300 / 56000 / 0 fail | 2,706 / 9500 / 12000 | 2,098 / 2800 / 3900 |
| `/warehouevs/update` | 3,120 / 820 / 1100 | 153 / 7300 / 54000 / 1 fail | 4,728 / 9500 / 11000 | 3,492 / 2800 / 3400 |
| `/categoryvs/create/invalid` | 3,242 / 810 / 1100 | 160 / 7300 / 57000 / 0 fail | 4,848 / 9500 / 11000 | 3,618 / 2800 / 3500 |
| `/stock_requstvs_item/list` | 3,054 / 860 / 1200 | 120 / 7300 / 26000 / 1 fail | 4,294 / 9400 / 11000 | 3,269 / 2800 / 3500 |
| `/stock_requstvs_item/create` | 2,028 / 810 / 1100 | 93 / 7300 / 48000 / 0 fail | 2,835 / 9400 / 10000 | 2,058 / 2800 / 3600 |

## Screening flags

- Review endpoints with repeated high P95/P99 under more than one test.
- Review failure rates separately from latency; inspect failure types and Locust task-flow validity before treating them as server failures.
- Treat percentiles based on fewer than 100 requests as weak evidence; prefer a rerun with more samples.
- Compare P95 degradation ratios only when test conditions are comparable and both samples are sufficiently large.
