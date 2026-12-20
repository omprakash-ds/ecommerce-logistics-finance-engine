-- Delivered merchandise value by purchase month in BRL, excluding freight.
WITH monthly AS (
    SELECT DATE_TRUNC('month',order_purchase_timestamp)::date AS sales_month,
           COUNT(DISTINCT order_id) AS total_orders,
           ROUND(SUM(price::numeric),2) AS merchandise_value
    FROM core.fact_order_items
    WHERE order_status='delivered' AND order_purchase_timestamp IS NOT NULL
    GROUP BY 1
), history AS (
    SELECT *, LAG(sales_month) OVER w AS previous_month,
           LAG(merchandise_value) OVER w AS previous_value
    FROM monthly WINDOW w AS (ORDER BY sales_month)
)
SELECT sales_month, total_orders, merchandise_value, previous_month, previous_value,
       CASE WHEN previous_month = sales_month - INTERVAL '1 month'
            THEN ROUND(100.0*(merchandise_value-previous_value)/NULLIF(previous_value,0),2)
       END AS monthly_growth_pct,
       ROUND(merchandise_value/NULLIF(total_orders,0),2) AS average_order_value
FROM history ORDER BY sales_month;
