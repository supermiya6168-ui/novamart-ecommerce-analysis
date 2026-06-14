-- ============================================================
-- 03_CLEAN_DATA.SQL  — Novamart ecommerce_db
-- Purpose: fix all data quality issues found in 02_data_quality.sql
-- Run inside a transaction so fixes can be reviewed before committing.
-- ============================================================

BEGIN;

-- ────────────────────────────────────────────────────────────
-- FIX 1: Standardise order_date — convert MM/DD/YYYY → YYYY-MM-DD
-- ────────────────────────────────────────────────────────────
-- order_date is VARCHAR(20); non-standard rows use MM/DD/YYYY format.
UPDATE fct_orders
SET order_date = TO_CHAR(
        TO_DATE(order_date, 'MM/DD/YYYY'),
        'YYYY-MM-DD'
    )
WHERE order_date ~ '^\d{2}/\d{2}/\d{4}$';

-- Verify
SELECT COUNT(*) AS remaining_non_standard
FROM fct_orders
WHERE order_date !~ '^\d{4}-\d{2}-\d{2}$';

-- ────────────────────────────────────────────────────────────
-- FIX 2: Cast order_date column to DATE type
--   v_monthly_revenue depends on this column, so drop it first
--   and recreate it after with proper DATE semantics.
-- ────────────────────────────────────────────────────────────
DROP VIEW IF EXISTS v_monthly_revenue;

ALTER TABLE fct_orders
    ALTER COLUMN order_date TYPE DATE
    USING order_date::DATE;

-- Recreate v_monthly_revenue using the now-proper DATE column
CREATE OR REPLACE VIEW v_monthly_revenue AS
SELECT
    TO_CHAR(DATE_TRUNC('month', order_date), 'YYYY-MM') AS year_month,
    COUNT(DISTINCT order_id)                             AS total_orders,
    SUM(net_amount)                                      AS total_revenue,
    SUM(discount_amount)                                 AS total_discounts,
    ROUND(AVG(net_amount), 2)                            AS avg_line_amount
FROM fct_orders
WHERE LOWER(order_status) IN ('delivered', 'shipped')
GROUP BY DATE_TRUNC('month', order_date)
ORDER BY year_month;

-- ────────────────────────────────────────────────────────────
-- FIX 3: Standardise product categories
--   'electronics'    → 'Electronics'
--   'Home and Kitchen' → 'Home & Kitchen'
-- ────────────────────────────────────────────────────────────
UPDATE dim_products
SET category = 'Electronics'
WHERE category = 'electronics';

UPDATE dim_products
SET category = 'Home & Kitchen'
WHERE category = 'Home and Kitchen';

-- Verify
SELECT category, COUNT(*) AS product_count
FROM dim_products
GROUP BY category
ORDER BY category;

-- ────────────────────────────────────────────────────────────
-- FIX 4: Standardise marketing channel names
--   'Meta Ads'          → 'Facebook Ads'   (keep the higher-spend name)
--   'Google Search Ads' → 'Google Ads'     (keep the higher-spend name)
-- ────────────────────────────────────────────────────────────
UPDATE fct_marketing_spend
SET channel_name = 'Facebook Ads'
WHERE channel_name = 'Meta Ads';

UPDATE fct_marketing_spend
SET channel_name = 'Google Ads'
WHERE channel_name = 'Google Search Ads';

-- dim_channels has a UNIQUE constraint on channel_name and already has
-- canonical rows for 'Facebook Ads' and 'Google Ads', so delete the
-- duplicate rows rather than renaming them.
DELETE FROM dim_channels WHERE channel_name = 'Meta Ads';
DELETE FROM dim_channels WHERE channel_name = 'Google Search Ads';

-- Verify
SELECT channel_name, SUM(spend_usd) AS total_spend
FROM fct_marketing_spend
GROUP BY channel_name
ORDER BY total_spend DESC;

-- ────────────────────────────────────────────────────────────
-- FIX 5: Remove exact duplicate order lines
--   Keep the row with the lowest order_line_id per
--   (order_id, product_id, quantity, unit_price) group.
-- ────────────────────────────────────────────────────────────
DELETE FROM fct_orders
WHERE order_line_id IN (
    SELECT order_line_id
    FROM (
        SELECT
            order_line_id,
            ROW_NUMBER() OVER (
                PARTITION BY order_id, product_id, quantity, unit_price
                ORDER BY order_line_id
            ) AS rn
        FROM fct_orders
    ) ranked
    WHERE rn > 1
);

-- Verify — should return 0
SELECT COUNT(*) AS remaining_exact_dupes
FROM (
    SELECT order_id, product_id, quantity, unit_price, COUNT(*) AS cnt
    FROM fct_orders
    GROUP BY order_id, product_id, quantity, unit_price
    HAVING COUNT(*) > 1
) t;

-- ────────────────────────────────────────────────────────────
-- FIX 6: Flag / nullify negative quantity rows
--   Negative quantities are likely data-entry errors.
--   Set quantity to ABS(quantity) and flag in order_status.
-- ────────────────────────────────────────────────────────────
UPDATE fct_orders
SET
    quantity     = ABS(quantity),
    line_total   = ABS(line_total),
    net_amount   = ABS(net_amount),
    order_status = 'Corrected'
WHERE quantity < 0;

-- Verify
SELECT COUNT(*) AS remaining_negative_qty
FROM fct_orders
WHERE quantity < 0;

-- ────────────────────────────────────────────────────────────
-- FIX 7: customer_id NULLs — tag rows for review
--   We cannot recover missing customer_id values, but we can
--   label them so they are excluded from customer-level reports.
-- ────────────────────────────────────────────────────────────
-- Add a flag column if it doesn't exist yet
ALTER TABLE fct_orders
    ADD COLUMN IF NOT EXISTS data_quality_flag VARCHAR(50);

UPDATE fct_orders
SET data_quality_flag = 'missing_customer_id'
WHERE customer_id IS NULL AND data_quality_flag IS NULL;

-- Verify
SELECT data_quality_flag, COUNT(*) AS cnt
FROM fct_orders
GROUP BY data_quality_flag
ORDER BY cnt DESC;

COMMIT;
