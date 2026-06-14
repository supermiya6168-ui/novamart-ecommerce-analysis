-- ============================================================
-- RUN_BUSINESS_QUERIES.SQL
-- Exports 11 business query results to CSV files
-- ============================================================

-- ── 1. Total revenue, total orders, AOV by year (Delivered only) ──
\copy (
    SELECT
        EXTRACT(YEAR FROM order_date)::INTEGER          AS year,
        COUNT(DISTINCT order_id)                        AS total_orders,
        ROUND(SUM(net_amount), 2)                       AS total_revenue,
        ROUND(SUM(net_amount) / COUNT(DISTINCT order_id), 2) AS aov
    FROM fct_orders
    WHERE LOWER(order_status) = 'delivered'
    GROUP BY 1
    ORDER BY 1
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/01_revenue_by_year.csv' WITH CSV HEADER

-- ── 2. Top 10 products by net revenue (Delivered only) ────────────
\copy (
    SELECT
        o.product_id,
        o.product_name,
        p.category,
        COUNT(DISTINCT o.order_id)      AS total_orders,
        SUM(o.quantity)                 AS units_sold,
        ROUND(SUM(o.net_amount), 2)     AS total_net_revenue,
        ROUND(AVG(o.unit_price), 2)     AS avg_unit_price
    FROM fct_orders o
    LEFT JOIN dim_products p ON o.product_id = p.product_id
    WHERE LOWER(o.order_status) = 'delivered'
    GROUP BY o.product_id, o.product_name, p.category
    ORDER BY total_net_revenue DESC
    LIMIT 10
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/02_top10_products.csv' WITH CSV HEADER

-- ── 3. Revenue by region and year ─────────────────────────────────
\copy (
    SELECT
        c.region,
        EXTRACT(YEAR FROM o.order_date)::INTEGER        AS year,
        COUNT(DISTINCT o.order_id)                      AS total_orders,
        ROUND(SUM(o.net_amount), 2)                     AS total_revenue
    FROM fct_orders o
    JOIN dim_customers c ON o.customer_id = c.customer_id
    WHERE LOWER(o.order_status) = 'delivered'
    GROUP BY c.region, 2
    ORDER BY c.region, year
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/03_revenue_by_region_year.csv' WITH CSV HEADER

-- ── 4. Revenue by customer segment with AOV ───────────────────────
\copy (
    SELECT
        c.customer_segment,
        COUNT(DISTINCT o.customer_id)                        AS unique_customers,
        COUNT(DISTINCT o.order_id)                           AS total_orders,
        ROUND(SUM(o.net_amount), 2)                          AS total_revenue,
        ROUND(SUM(o.net_amount) / COUNT(DISTINCT o.order_id), 2) AS aov,
        ROUND(SUM(o.net_amount) / COUNT(DISTINCT o.customer_id), 2) AS revenue_per_customer
    FROM fct_orders o
    JOIN dim_customers c ON o.customer_id = c.customer_id
    WHERE LOWER(o.order_status) = 'delivered'
    GROUP BY c.customer_segment
    ORDER BY total_revenue DESC
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/04_revenue_by_segment.csv' WITH CSV HEADER

-- ── 5. Monthly revenue trend for 2024 with MoM change ─────────────
\copy (
    WITH monthly AS (
        SELECT
            DATE_TRUNC('month', order_date)         AS month,
            TO_CHAR(order_date, 'YYYY-MM')          AS year_month,
            COUNT(DISTINCT order_id)                AS total_orders,
            ROUND(SUM(net_amount), 2)               AS total_revenue
        FROM fct_orders
        WHERE LOWER(order_status) = 'delivered'
          AND EXTRACT(YEAR FROM order_date) = 2024
        GROUP BY 1, 2
    )
    SELECT
        year_month,
        total_orders,
        total_revenue,
        LAG(total_revenue) OVER (ORDER BY month)    AS prev_month_revenue,
        ROUND(
            (total_revenue - LAG(total_revenue) OVER (ORDER BY month))
            / NULLIF(LAG(total_revenue) OVER (ORDER BY month), 0) * 100
        , 2)                                        AS mom_change_pct
    FROM monthly
    ORDER BY month
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/05_monthly_trend_2024.csv' WITH CSV HEADER

-- ── 6. Return and cancellation rate by category ───────────────────
\copy (
    SELECT
        p.category,
        COUNT(*)                                                        AS total_lines,
        COUNT(*) FILTER (WHERE LOWER(o.order_status) = 'returned')     AS returned,
        COUNT(*) FILTER (WHERE LOWER(o.order_status) = 'cancelled')    AS cancelled,
        ROUND(COUNT(*) FILTER (WHERE LOWER(o.order_status) = 'returned')
              * 100.0 / COUNT(*), 2)                                   AS return_rate_pct,
        ROUND(COUNT(*) FILTER (WHERE LOWER(o.order_status) = 'cancelled')
              * 100.0 / COUNT(*), 2)                                   AS cancel_rate_pct
    FROM fct_orders o
    JOIN dim_products p ON o.product_id = p.product_id
    GROUP BY p.category
    ORDER BY return_rate_pct DESC
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/06_return_cancel_by_category.csv' WITH CSV HEADER

-- ── 7. Marketing spend vs conversions by channel for 2024 ─────────
\copy (
    SELECT
        channel_name,
        SUM(spend_usd)                                          AS total_spend,
        SUM(impressions)                                        AS total_impressions,
        SUM(clicks)                                             AS total_clicks,
        SUM(conversions)                                        AS total_conversions,
        ROUND(SUM(spend_usd) / NULLIF(SUM(clicks), 0), 2)      AS cost_per_click,
        ROUND(SUM(spend_usd) / NULLIF(SUM(conversions), 0), 2) AS cost_per_conversion,
        ROUND(SUM(conversions) * 100.0 / NULLIF(SUM(clicks), 0), 2) AS conversion_rate_pct
    FROM fct_marketing_spend
    WHERE year = 2024
    GROUP BY channel_name
    ORDER BY total_spend DESC
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/07_marketing_2024.csv' WITH CSV HEADER

-- ── 8. Average product rating by category (verified purchases only)
\copy (
    SELECT
        p.category,
        COUNT(DISTINCT r.product_id)            AS products_reviewed,
        COUNT(r.review_id)                      AS total_reviews,
        ROUND(AVG(r.rating), 2)                 AS avg_rating,
        COUNT(*) FILTER (WHERE r.rating = 5)    AS five_star,
        COUNT(*) FILTER (WHERE r.rating = 1)    AS one_star
    FROM fct_reviews r
    JOIN dim_products p ON r.product_id = p.product_id
    WHERE r.verified_purchase = 1
    GROUP BY p.category
    ORDER BY avg_rating DESC
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/08_ratings_by_category.csv' WITH CSV HEADER

-- ── 9. Top 5 customers by lifetime value ──────────────────────────
\copy (
    SELECT
        o.customer_id,
        c.first_name || ' ' || c.last_name      AS customer_name,
        c.city,
        c.state,
        c.customer_segment,
        COUNT(DISTINCT o.order_id)              AS total_orders,
        SUM(o.quantity)                         AS total_units,
        ROUND(SUM(o.net_amount), 2)             AS lifetime_value,
        ROUND(AVG(o.net_amount), 2)             AS avg_order_value,
        MIN(o.order_date)                       AS first_order_date,
        MAX(o.order_date)                       AS last_order_date
    FROM fct_orders o
    JOIN dim_customers c ON o.customer_id = c.customer_id
    WHERE LOWER(o.order_status) = 'delivered'
    GROUP BY o.customer_id, c.first_name, c.last_name, c.city, c.state, c.customer_segment
    ORDER BY lifetime_value DESC
    LIMIT 5
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/09_top5_customers_ltv.csv' WITH CSV HEADER

-- ── 10. Running total of revenue by month for 2024 ────────────────
\copy (
    WITH monthly AS (
        SELECT
            TO_CHAR(order_date, 'YYYY-MM')          AS year_month,
            DATE_TRUNC('month', order_date)         AS month,
            ROUND(SUM(net_amount), 2)               AS monthly_revenue
        FROM fct_orders
        WHERE LOWER(order_status) = 'delivered'
          AND EXTRACT(YEAR FROM order_date) = 2024
        GROUP BY 1, 2
    )
    SELECT
        year_month,
        monthly_revenue,
        ROUND(SUM(monthly_revenue) OVER (ORDER BY month
              ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2) AS running_total
    FROM monthly
    ORDER BY month
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/10_running_total_2024.csv' WITH CSV HEADER

-- ── 11. Customers who purchased in 2023 but NOT in 2024 ───────────
\copy (
    SELECT
        c.customer_id,
        c.first_name || ' ' || c.last_name      AS customer_name,
        c.city,
        c.state,
        c.region,
        c.customer_segment,
        COUNT(DISTINCT o.order_id)              AS orders_in_2023,
        ROUND(SUM(o.net_amount), 2)             AS spend_in_2023,
        MAX(o.order_date)                       AS last_purchase_date
    FROM dim_customers c
    JOIN fct_orders o ON c.customer_id = o.customer_id
    WHERE EXTRACT(YEAR FROM o.order_date) = 2023
      AND LOWER(o.order_status) NOT IN ('cancelled', 'returned')
      AND c.customer_id NOT IN (
            SELECT DISTINCT customer_id
            FROM fct_orders
            WHERE EXTRACT(YEAR FROM order_date) = 2024
              AND customer_id IS NOT NULL
      )
    GROUP BY c.customer_id, c.first_name, c.last_name, c.city, c.state,
             c.region, c.customer_segment
    ORDER BY spend_in_2023 DESC
) TO 'C:/Users/Lenovo/PowerBINajot/Novamart_backup/ecommerce_analysis/results/11_churned_customers_2023.csv' WITH CSV HEADER
