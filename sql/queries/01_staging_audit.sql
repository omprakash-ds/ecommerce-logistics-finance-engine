-- 1. Temporal Sequence Audit: Orders delivered before they were purchased
SELECT
    COUNT(*) AS delivered_before_purchase_count
FROM staging.raw_orders
WHERE order_delivered_customer_date::timestamp < order_purchase_timestamp::timestamp;

-- 2. Estimated vs. Actual Delivery Outliers (SLA Breach Indicator)
SELECT
    order_status,
    COUNT(*) AS total_orders,
    COUNT(CASE WHEN order_delivered_customer_date::timestamp > order_estimated_delivery_date::timestamp THEN 1 END) AS delayed_orders,
    ROUND(
        100.0 * COUNT(CASE WHEN order_delivered_customer_date::timestamp > order_estimated_delivery_date::timestamp THEN 1 END) / COUNT(*),
        2
    ) AS pct_delayed
FROM staging.raw_orders
WHERE order_status = 'delivered'
GROUP BY order_status;

-- 3. Referential Integrity Check: Orphan Line Items (No Parent Order)
SELECT
    COUNT(*) AS orphan_order_items
FROM staging.raw_order_items oi
LEFT JOIN staging.raw_orders o ON oi.order_id = o.order_id
WHERE o.order_id IS NULL;

-- 4. Double-Entry Reconciliation: Order Total vs. Payment Value Mismatch
WITH order_totals AS (
    SELECT
        order_id,
        ROUND(SUM(price + freight_value)::numeric, 2) AS calculated_order_value
    FROM staging.raw_order_items
    GROUP BY order_id
),
payment_totals AS (
    SELECT
        order_id,
        ROUND(SUM(payment_value)::numeric, 2) AS total_payment_value
    FROM staging.raw_order_payments
    GROUP BY order_id
)
SELECT
    COUNT(*) AS total_orders_compared,
    COUNT(CASE WHEN ABS(o.calculated_order_value - p.total_payment_value) > 0.05 THEN 1 END) AS payment_mismatch_count,
    ROUND(
        AVG(p.total_payment_value - o.calculated_order_value), 4
    ) AS avg_discrepancy
FROM order_totals o
JOIN payment_totals p ON o.order_id = p.order_id;

-- 5. Compare all item and payment IDs, including unmatched records.
-- Amounts are BRL. Differences up to five centavos are tolerated.
WITH items AS (
    SELECT order_id,
           ROUND(SUM(price::numeric + freight_value::numeric), 2) AS expected_amount,
           COUNT(*) <> COUNT(price + freight_value) AS missing_value
    FROM staging.raw_order_items GROUP BY order_id
), payments AS (
    SELECT order_id, ROUND(SUM(payment_value::numeric), 2) AS paid_amount,
           COUNT(*) <> COUNT(payment_value) AS missing_value
    FROM staging.raw_order_payments GROUP BY order_id
), exceptions AS (
    SELECT COALESCE(i.order_id, p.order_id) AS order_id,
           i.expected_amount, p.paid_amount,
           CASE WHEN i.missing_value OR p.missing_value THEN NULL
                ELSE COALESCE(p.paid_amount,0) - COALESCE(i.expected_amount,0) END AS difference,
           CASE WHEN i.order_id IS NULL THEN 'Missing Order Items'
                WHEN p.order_id IS NULL THEN 'Missing Payment'
                WHEN i.missing_value OR p.missing_value THEN 'Invalid Amount'
                WHEN p.paid_amount > i.expected_amount + 0.05 THEN 'Overpayment'
                WHEN p.paid_amount < i.expected_amount - 0.05 THEN 'Underpayment'
                ELSE 'Matched' END AS reconciliation_status
    FROM items i FULL OUTER JOIN payments p ON i.order_id=p.order_id
)
SELECT * FROM exceptions WHERE reconciliation_status <> 'Matched'
ORDER BY ABS(difference) DESC NULLS LAST, order_id;
