-- ============================================================
-- 01_EXPLORE_DATA.SQL  — Novamart ecommerce_db
-- Purpose: understand schema, row counts, sample data
-- ============================================================

-- ── Row counts ────────────────────────────────────────────
SELECT 'dim_customers'       AS table_name, COUNT(*) AS row_count FROM dim_customers
UNION ALL SELECT 'dim_products',        COUNT(*) FROM dim_products
UNION ALL SELECT 'dim_channels',        COUNT(*) FROM dim_channels
UNION ALL SELECT 'fct_orders',          COUNT(*) FROM fct_orders
UNION ALL SELECT 'fct_marketing_spend', COUNT(*) FROM fct_marketing_spend
UNION ALL SELECT 'fct_reviews',         COUNT(*) FROM fct_reviews
ORDER BY table_name;

-- ── Sample rows ───────────────────────────────────────────
SELECT * FROM dim_customers         LIMIT 5;
SELECT * FROM dim_products          LIMIT 5;
SELECT * FROM dim_channels          LIMIT 10;
SELECT * FROM fct_orders            LIMIT 5;
SELECT * FROM fct_marketing_spend   LIMIT 5;
SELECT * FROM fct_reviews           LIMIT 5;

-- ── Column overview ───────────────────────────────────────
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   IN ('dim_customers','dim_products','dim_channels',
                        'fct_orders','fct_marketing_spend','fct_reviews')
ORDER BY table_name, ordinal_position;

-- ── fct_orders date range ─────────────────────────────────
SELECT
    MIN(order_date) AS earliest_date,
    MAX(order_date) AS latest_date
FROM fct_orders;

-- ── Order status distribution ─────────────────────────────
SELECT order_status, COUNT(*) AS cnt,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct
FROM fct_orders
GROUP BY order_status
ORDER BY cnt DESC;

-- ── Payment method distribution ───────────────────────────
SELECT payment_method, COUNT(*) AS cnt
FROM fct_orders
GROUP BY payment_method
ORDER BY cnt DESC;

-- ── Shipping method distribution ──────────────────────────
SELECT shipping_method, COUNT(*) AS cnt
FROM fct_orders
GROUP BY shipping_method
ORDER BY cnt DESC;

-- ── Top 10 products by revenue ────────────────────────────
SELECT product_name, SUM(net_amount) AS total_revenue
FROM fct_orders
GROUP BY product_name
ORDER BY total_revenue DESC
LIMIT 10;

-- ── Customer segment distribution ────────────────────────
SELECT customer_segment, COUNT(*) AS cnt
FROM dim_customers
GROUP BY customer_segment
ORDER BY cnt DESC;

-- ── Regional distribution of customers ───────────────────
SELECT region, COUNT(*) AS cnt
FROM dim_customers
GROUP BY region
ORDER BY cnt DESC;
