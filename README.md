# NovaMart E-Commerce Data Analysis

End-to-end data analysis project for a fictional e-commerce company (NovaMart) with 348K+ order records. Covers data exploration, quality auditing, cleaning, and business intelligence queries — all in PostgreSQL.

## 📊 Project Overview

| Metric | Value |
|--------|-------|
| Total Orders | 348,018 line items |
| Customers | 8,000 |
| Products | 105 |
| Date Range | 2022–2024 |
| Database | PostgreSQL 18.1 |

## 🗂️ Project Structure

```
novamart-ecommerce-analysis/
├── sql/
│   ├── 01_explore_data.sql      # Schema overview, row counts, distributions
│   ├── 02_data_quality.sql      # 8 quality checks (duplicates, nulls, formats)
│   ├── 03_clean_data.sql        # 7 fixes in a single transaction
│   └── 04_powerbi_source.sql    # Production-ready query for Power BI
├── queries/
│   └── run_business_queries.sql  # 11 business queries with CSV export
├── results/                      # CSV output from business queries
├── reports/
│   └── data_quality_report.md    # Full data quality audit report
└── README.md
```

## 🔍 Analysis Pipeline

```
Restore DB → Explore Schema → Audit Quality → Clean Data → Build BI Query → Run Business Analysis
```

### Step 1: Data Exploration (`01_explore_data.sql`)
- Row counts across 6 tables (fact + dimension)
- Column types and nullable checks
- Date range, status/payment/shipping distributions
- Top products by revenue, customer segments, regional breakdown

### Step 2: Data Quality Audit (`02_data_quality.sql`)
Identified **7 data quality issues**:

| # | Issue | Severity | Rows Affected |
|---|-------|----------|---------------|
| 1 | Mixed date formats (MM/DD/YYYY vs YYYY-MM-DD) | High | 17,400 |
| 2 | Duplicate marketing channel names | High | 2 pairs |
| 3 | Negative quantity values | High | 25 |
| 4 | NULL customer_id | Medium | 3,480 (1%) |
| 5 | Inconsistent category names | Medium | 10 products |
| 6 | Multi-line orders (expected) | Low | 99,131 order_ids |
| 7 | Orphan foreign keys | None | 0 |

### Step 3: Data Cleaning (`03_clean_data.sql`)
All fixes run inside a `BEGIN...COMMIT` transaction:
- Standardized date formats → cast to `DATE` type
- Unified product categories (`electronics` → `Electronics`)
- Merged duplicate channels (`Meta Ads` → `Facebook Ads`)
- Removed exact duplicate rows
- Corrected negative quantities
- Flagged missing customer_id records

### Step 4: Power BI Source Query (`04_powerbi_source.sql`)
- Joins fact and dimension tables
- Calculates gross margin per unit/line
- Excludes cancelled/refunded orders
- Adds time dimensions (year, quarter, month)
- Includes marketing spend with de-duplicated channels

### Step 5: Business Analysis (`run_business_queries.sql`)
11 analytical queries covering:

1. **Revenue by Year** — total orders, revenue, AOV
2. **Top 10 Products** — by net revenue with category
3. **Revenue by Region & Year** — geographic trends
4. **Revenue by Customer Segment** — with AOV and per-customer metrics
5. **Monthly Trend 2024** — with MoM % change (window functions)
6. **Return & Cancel Rate** — by product category
7. **Marketing ROI 2024** — CPC, cost per conversion, conversion rate
8. **Product Ratings** — by category (verified purchases only)
9. **Top 5 Customers by LTV** — lifetime value analysis
10. **Running Total 2024** — cumulative revenue (window functions)
11. **Churned Customers** — purchased in 2023 but not 2024

## 🛠️ Technologies

- **PostgreSQL** — database and all SQL queries
- **Power BI** — dashboard visualization (connected via DirectQuery)
- **SQL Techniques** — CTEs, window functions (LAG, ROW_NUMBER, running SUM), FILTER clause, pivoting, date functions

## 🚀 Setup

```bash
# 1. Create database
createdb ecommerce_db

# 2. Restore backup
psql ecommerce_db < data/novamart_backup.sql

# 3. Run analysis pipeline in order
psql ecommerce_db < sql/01_explore_data.sql
psql ecommerce_db < sql/02_data_quality.sql
psql ecommerce_db < sql/03_clean_data.sql

# 4. Run business queries
psql ecommerce_db < queries/run_business_queries.sql
```

## 📈 Key Findings

- Revenue grew consistently from 2022 to 2024
- West region leads in total revenue
- Enterprise segment has highest AOV
- Google Ads is the most effective marketing channel by spend
- ~1% of orders have missing customer data (flagged, not deleted)

## 👤 Author

**Hosilbek Xotamov** — Economics Student & Data Analyst
TIQXMMI National Research University, Tashkent
