-- Run with psql from the repository root after loading the warehouse.
\set ON_ERROR_STOP on
BEGIN READ ONLY;
DO $$
BEGIN
 IF EXISTS (
    SELECT order_id FROM core.fact_order_items WHERE order_status='delivered'
    GROUP BY order_id HAVING COUNT(DISTINCT customer_id) <> 1
       OR COUNT(DISTINCT actual_delivery_days)>1 OR COUNT(DISTINCT estimated_delivery_days)>1
       OR COUNT(DISTINCT is_sla_breach)>1
 ) THEN RAISE EXCEPTION 'Inconsistent delivery facts within an order'; END IF;
END $$;
\i sql/queries/01_staging_audit.sql
\i sql/queries/02_production_analytics.sql
\i sql/queries/03_business_kpi_analysis.sql
ROLLBACK;
