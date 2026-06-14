-- ============================================================
-- 02_DATA_QUALITY.SQL  — Novamart ecommerce_db
-- Purpose: identify all data quality issues
-- ============================================================

-- ── 1. Duplicate order_id in fct_orders ──────────────────
-- Note: order_id is shared across line items (same order, multiple products).
-- True duplicates would be same order_id AND same product_id.
SELECT
    order_id,
    COUNT(*) AS line_count
FROM fct_orders
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY line_count DESC
LIMIT 20;

-- Total order_ids with more than one line item
SELECT COUNT(*) AS order_ids_with_multiple_lines
FROM (
    SELECT order_id
    FROM fct_orders
    GROUP BY order_id
    HAVING COUNT(*) > 1
) t;

-- Exact duplicate rows (same order_id AND same product_id AND same quantity)
SELECT order_id, product_id, quantity, unit_price, COUNT(*) AS dup_count
FROM fct_orders
GROUP BY order_id, product_id, quantity, unit_price
HAVING COUNT(*) > 1
ORDER BY dup_count DESC
LIMIT 20;

-- ── 2. Mixed date formats in order_date ──────────────────
-- Non-standard (not YYYY-MM-DD)
SELECT COUNT(*) AS non_standard_date_count
FROM fct_orders
WHERE order_date !~ '^\d{4}-\d{2}-\d{2}$';

-- Sample of non-standard formats
SELECT DISTINCT order_date
FROM fct_orders
WHERE order_date !~ '^\d{4}-\d{2}-\d{2}$'
ORDER BY order_date
LIMIT 20;

-- Format breakdown
SELECT
    CASE
        WHEN order_date ~ '^\d{4}-\d{2}-\d{2}$'      THEN 'YYYY-MM-DD (standard)'
        WHEN order_date ~ '^\d{2}/\d{2}/\d{4}$'       THEN 'MM/DD/YYYY'
        WHEN order_date ~ '^\d{2}-\d{2}-\d{4}$'       THEN 'DD-MM-YYYY'
        ELSE 'Other / Unknown'
    END AS date_format,
    COUNT(*) AS cnt
FROM fct_orders
GROUP BY 1
ORDER BY cnt DESC;

-- ── 3. NULL customer_id ───────────────────────────────────
SELECT
    COUNT(*)                                                     AS total_rows,
    COUNT(*) FILTER (WHERE customer_id IS NULL)                  AS null_customer_id,
    ROUND(
        COUNT(*) FILTER (WHERE customer_id IS NULL) * 100.0
        / COUNT(*), 2
    )                                                            AS pct_null
FROM fct_orders;

-- ── 4. Negative quantity ──────────────────────────────────
SELECT COUNT(*) AS negative_qty_rows
FROM fct_orders
WHERE quantity < 0;

SELECT order_id, product_id, quantity, order_status
FROM fct_orders
WHERE quantity < 0
LIMIT 20;

-- ── 5. Product category inconsistencies ──────────────────
SELECT category, COUNT(*) AS product_count
FROM dim_products
GROUP BY category
ORDER BY category;

-- Show products under inconsistent category names
SELECT product_id, product_name, category
FROM dim_products
WHERE category IN ('electronics', 'Home and Kitchen')
ORDER BY category, product_name;

-- ── 6. Marketing channel name duplicates ─────────────────
-- "Facebook Ads" = "Meta Ads"  |  "Google Ads" = "Google Search Ads"
SELECT
    channel_name,
    SUM(spend_usd)    AS total_spend,
    SUM(impressions)  AS total_impressions,
    SUM(clicks)       AS total_clicks,
    SUM(conversions)  AS total_conversions
FROM fct_marketing_spend
GROUP BY channel_name
ORDER BY total_spend DESC;

-- Combined after standardisation
SELECT
    CASE
        WHEN channel_name IN ('Facebook Ads', 'Meta Ads')         THEN 'Meta Ads (combined)'
        WHEN channel_name IN ('Google Ads',   'Google Search Ads') THEN 'Google Ads (combined)'
        ELSE channel_name
    END AS canonical_channel,
    SUM(spend_usd) AS total_spend
FROM fct_marketing_spend
GROUP BY 1
ORDER BY total_spend DESC;

-- ── 7. Orphan foreign keys ────────────────────────────────
-- Orders with product_id not in dim_products
SELECT COUNT(*) AS orphan_product_id_orders
FROM fct_orders
WHERE product_id IS NOT NULL
  AND product_id NOT IN (SELECT product_id FROM dim_products);

-- Orders with customer_id not in dim_customers
SELECT COUNT(*) AS orphan_customer_id_orders
FROM fct_orders
WHERE customer_id IS NOT NULL
  AND customer_id NOT IN (SELECT customer_id FROM dim_customers);

-- ── 8. NULL / missing values summary ─────────────────────
SELECT
    'fct_orders' AS table_name,
    COUNT(*) FILTER (WHERE order_id      IS NULL) AS null_order_id,
    COUNT(*) FILTER (WHERE order_date    IS NULL) AS null_order_date,
    COUNT(*) FILTER (WHERE customer_id   IS NULL) AS null_customer_id,
    COUNT(*) FILTER (WHERE product_id    IS NULL) AS null_product_id,
    COUNT(*) FILTER (WHERE quantity      IS NULL) AS null_quantity,
    COUNT(*) FILTER (WHERE net_amount    IS NULL) AS null_net_amount,
    COUNT(*) FILTER (WHERE order_status  IS NULL) AS null_order_status
FROM fct_orders;
