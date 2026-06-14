-- ============================================================
-- 04_POWERBI_SOURCE.SQL  — Novamart ecommerce_db
-- Purpose: production-ready query for Power BI DirectQuery
--          or import mode.
--
-- Rules applied:
--   • Excludes Cancelled and Refunded orders
--   • order_date cast to DATE (standardised in 03_clean_data.sql)
--   • order_status in Title Case
--   • Channel names de-duplicated (Meta Ads→Facebook Ads, etc.)
--   • Joins dim_customers and dim_products for full context
-- ============================================================

SELECT
    -- ── Order identifiers ───────────────────────────────
    o.order_line_id,
    o.order_id,

    -- ── Date ────────────────────────────────────────────
    o.order_date::DATE                                    AS order_date,
    DATE_TRUNC('month', o.order_date::DATE)               AS order_month,
    EXTRACT(YEAR  FROM o.order_date::DATE)::INTEGER       AS order_year,
    EXTRACT(MONTH FROM o.order_date::DATE)::INTEGER       AS order_month_num,
    EXTRACT(QUARTER FROM o.order_date::DATE)::INTEGER     AS order_quarter,

    -- ── Customer ─────────────────────────────────────────
    o.customer_id,
    c.first_name || ' ' || c.last_name                   AS customer_name,
    c.city                                                AS customer_city,
    c.state                                               AS customer_state,
    c.region                                              AS customer_region,
    c.customer_segment,

    -- ── Product ──────────────────────────────────────────
    o.product_id,
    o.product_name,
    p.category                                            AS product_category,
    p.unit_cost                                           AS product_unit_cost,

    -- ── Financials ───────────────────────────────────────
    o.quantity,
    o.unit_price,
    o.discount_amount,
    o.line_total,
    o.net_amount,
    o.shipping_cost,
    ROUND(o.unit_price - p.unit_cost, 2)                 AS gross_margin_per_unit,
    ROUND((o.unit_price - p.unit_cost) * o.quantity, 2) AS gross_margin_line,

    -- ── Order metadata ───────────────────────────────────
    o.payment_method,
    o.shipping_method,

    -- Title-case status
    INITCAP(LOWER(o.order_status))                        AS order_status

FROM fct_orders o

LEFT JOIN dim_customers c
    ON o.customer_id = c.customer_id

LEFT JOIN dim_products p
    ON o.product_id = p.product_id

WHERE
    -- Exclude cancelled and refunded orders
    UPPER(TRIM(o.order_status)) NOT IN ('CANCELLED', 'REFUNDED')

    -- Exclude rows flagged during data cleaning
    AND (o.data_quality_flag IS NULL OR o.data_quality_flag = 'Corrected')

ORDER BY o.order_date, o.order_id, o.order_line_id;


-- ============================================================
-- SUPPLEMENTARY: Marketing spend view (de-duplicated channels)
-- ============================================================
SELECT
    year,
    month,
    MAKE_DATE(year, month, 1)                             AS spend_month,
    CASE
        WHEN channel_name IN ('Facebook Ads', 'Meta Ads')
            THEN 'Facebook Ads'
        WHEN channel_name IN ('Google Ads', 'Google Search Ads')
            THEN 'Google Ads'
        ELSE channel_name
    END                                                   AS channel_name,
    SUM(spend_usd)                                        AS total_spend,
    SUM(impressions)                                      AS total_impressions,
    SUM(clicks)                                           AS total_clicks,
    SUM(conversions)                                      AS total_conversions,
    ROUND(SUM(spend_usd) / NULLIF(SUM(clicks), 0), 2)    AS cost_per_click,
    ROUND(SUM(spend_usd) / NULLIF(SUM(conversions), 0), 2) AS cost_per_conversion
FROM fct_marketing_spend
GROUP BY year, month, 5
ORDER BY spend_month, channel_name;
