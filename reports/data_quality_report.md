# Data Quality Report — Novamart ecommerce_db
**Generated:** 2026-05-15  
**Database:** ecommerce_db (restored from novamart_backup.sql)  
**PostgreSQL version:** 18.1

---

## 1. Row Counts

| Table | Row Count |
|---|---|
| dim_customers | 8,000 |
| dim_products | 105 |
| dim_channels | 10 |
| fct_orders | 348,018 |
| fct_marketing_spend | 288 |
| fct_reviews | 1,731 |

---

## 2. Duplicate order_id in fct_orders

**Finding:** `order_id` is **not unique** in `fct_orders` — 99,131 distinct `order_id` values appear on more than one row.

This is **expected behaviour**: `fct_orders` is a line-item table. Each `order_id` can contain multiple products (up to 6 lines per order). The true primary key is `order_line_id` (SERIAL).

**Recommendation:** Do not treat `order_id` as unique. To count orders, use `COUNT(DISTINCT order_id)`. Watch for exact row duplicates (same `order_id` + `product_id` + `quantity` + `unit_price`) which represent real duplicates — see fix in `03_clean_data.sql`.

| Metric | Value |
|---|---|
| Total rows in fct_orders | 348,018 |
| order_id values with >1 line | 99,131 |
| Max line items per order | 6 |

---

## 3. Mixed Date Formats in order_date

**Finding:** `order_date` is stored as `VARCHAR(20)`. 17,400 rows use `MM/DD/YYYY` format instead of the standard `YYYY-MM-DD`.

| Date Format | Row Count |
|---|---|
| YYYY-MM-DD (standard) | 330,618 |
| MM/DD/YYYY (non-standard) | 17,400 |

**Sample non-standard values:**
```
01/01/2022
01/02/2023
01/15/2024
```

**Fix (`03_clean_data.sql`):**
- Convert `MM/DD/YYYY` rows using `TO_DATE(order_date, 'MM/DD/YYYY')`
- Cast the column to proper `DATE` type via `ALTER COLUMN ... TYPE DATE`

---

## 4. NULL customer_id

**Finding:** 3,480 orders have no `customer_id` — these cannot be joined to `dim_customers` and will be excluded from customer-level analysis.

| Metric | Value |
|---|---|
| Rows with NULL customer_id | 3,480 |
| Percentage of total | 1.00% |

**Fix (`03_clean_data.sql`):** Tagged with `data_quality_flag = 'missing_customer_id'`. Excluded from the Power BI source query in `04_powerbi_source.sql`.

---

## 5. Negative Quantity Values

**Finding:** 25 rows have a negative `quantity` value — likely caused by return/reversal entries entered incorrectly.

| Metric | Value |
|---|---|
| Rows with quantity < 0 | 25 |

**Fix (`03_clean_data.sql`):** Set `quantity = ABS(quantity)`, recalculate `line_total` and `net_amount`, and set `order_status = 'Corrected'` for visibility.

---

## 6. Inconsistent Product Categories

**Finding:** Two category name variants exist for the same logical groups.

| Stored Category | Products | Issue |
|---|---|---|
| Electronics | 20 | Correct canonical name |
| electronics | 5 | Lowercase — should be `Electronics` |
| Home & Kitchen | 15 | Correct canonical name |
| Home and Kitchen | 5 | Variant spelling — should be `Home & Kitchen` |
| Books & Stationery | 15 | Clean |
| Clothing & Accessories | 15 | Clean |
| Health & Beauty | 15 | Clean |
| Sports & Outdoors | 15 | Clean |

**Fix (`03_clean_data.sql`):**
```sql
UPDATE dim_products SET category = 'Electronics'    WHERE category = 'electronics';
UPDATE dim_products SET category = 'Home & Kitchen'  WHERE category = 'Home and Kitchen';
```

---

## 7. Marketing Channel Name Duplicates

**Finding:** Two pairs of channel names represent the same channel, causing spend to be split across duplicate entries.

| Channel Name (raw) | Total Spend (USD) | Issue |
|---|---|---|
| Google Ads | $481,751.59 | Duplicate of Google Search Ads |
| Google Search Ads | $41,795.68 | Same channel — rename to Google Ads |
| Facebook Ads | $322,046.73 | Duplicate of Meta Ads |
| Meta Ads | $39,822.77 | Same channel — rename to Facebook Ads |
| Instagram Ads | $258,559.12 | Clean |
| TikTok Ads | $171,215.47 | Clean |
| Affiliate | $146,578.08 | Clean |
| Email Marketing | $88,834.82 | Clean |
| Organic Search | $0.00 | Clean |
| Direct | $0.00 | Clean |

**Combined spend after standardisation:**

| Canonical Channel | Combined Spend (USD) |
|---|---|
| Google Ads | $523,547.27 |
| Facebook Ads | $361,869.50 |
| Instagram Ads | $258,559.12 |
| TikTok Ads | $171,215.47 |
| Affiliate | $146,578.08 |
| Email Marketing | $88,834.82 |

**Fix (`03_clean_data.sql`):** Rename `Meta Ads` → `Facebook Ads` and `Google Search Ads` → `Google Ads` in both `fct_marketing_spend` and `dim_channels`.

---

## 8. Orphan Foreign Keys

**Finding:** No referential integrity violations detected.

| Check | Orphan Count |
|---|---|
| fct_orders.product_id not in dim_products | 0 |
| fct_orders.customer_id not in dim_customers | 0 |

All non-NULL foreign key values in `fct_orders` have matching records in the corresponding dimension tables.

---

## Summary of Issues & Fixes

| # | Issue | Severity | Rows Affected | Fix File |
|---|---|---|---|---|
| 1 | Multi-line orders mistaken for duplicate order_id | Low (expected) | 99,131 order_ids | 03_clean_data.sql |
| 2 | Mixed date formats (MM/DD/YYYY) | High | 17,400 | 03_clean_data.sql |
| 3 | NULL customer_id | Medium | 3,480 (1.00%) | 03_clean_data.sql |
| 4 | Negative quantity values | High | 25 | 03_clean_data.sql |
| 5 | Inconsistent category names | Medium | 10 products | 03_clean_data.sql |
| 6 | Duplicate marketing channel names | High | 2 channel pairs | 03_clean_data.sql |
| 7 | Orphan foreign keys | None | 0 | No fix needed |

---

## Files in this folder

| File | Purpose |
|---|---|
| `01_explore_data.sql` | Schema overview, row counts, sample data, distributions |
| `02_data_quality.sql` | All quality checks — reproduces findings in this report |
| `03_clean_data.sql` | Fixes for all issues (run in a transaction) |
| `04_powerbi_source.sql` | Clean joined query for Power BI (excludes cancelled/refunded, proper types) |
| `data_quality_report.md` | This report |
