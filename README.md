# Olist e-commerce analytics

This PostgreSQL and Streamlit project examines delivery delays, freight costs, repeat purchases and payment discrepancies in the Brazilian Olist dataset.

## Business questions

- [Delivery performance](sql/queries/02_production_analytics.sql) ranks states with at least 500 eligible orders. Counting each order once prevents multi-item shipments from inflating delay rates.
- [Freight and retention](sql/queries/02_production_analytics.sql) compares category freight costs with merchandise value. The share denominator includes all delivered categories before filtering. Monthly cohorts track distinct buyers from January through June 2017 over months 0–4.
- [Payment audits](sql/queries/01_staging_audit.sql) compare item prices plus freight with payments after aggregating each side separately. Query 5 surfaces missing items, missing payments, invalid amounts and discrepancies above R$0.05.
- [Monthly KPIs](sql/queries/03_business_kpi_analysis.sql) measure delivered merchandise value by purchase month, average order value and month-over-month growth. Growth stays blank across gaps or a zero base.

## Run locally

1. Use an isolated PostgreSQL 15 database. Review the local configuration before running the loaders, which rebuild derived tables. Install dependencies with `pip install -r requirements.txt` and start the database with `docker compose up -d`.
2. Check [raw CSVs](data/raw), then run `python src/extract.py` and `python src/build_warehouse.py`.
3. Configure your PostgreSQL client for the same database and run `psql -X -f sql/verify.sql` from the project root. The [read-only script](sql/verify.sql) checks delivery consistency and runs the reports.
4. Set OLIST_DATABASE_URL locally to your SQLAlchemy PostgreSQL connection URL. Keep secrets out of Git. Run `streamlit run dashboard/app.py`.

## Interpretation and tests

Customer_unique_id links repeat orders. Month 0 should equal 100%. Missing repeat activity is zero within the observed window. The latest purchase month is excluded from retention as potentially incomplete. Order history does not establish daily app activity or visitor conversion.

A synthetic SQLite check of the order-level calculation returned 250 late orders out of 500 despite three items per late order. A five-order test separated four payment exceptions from one matched order. These are test cases. Run the PostgreSQL reports to obtain dataset results.
