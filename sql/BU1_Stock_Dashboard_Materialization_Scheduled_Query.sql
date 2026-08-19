-- =============================================================================
-- BigQuery Materialization Script for Cost Optimization
-- Target: reporting.mart_summary_dashboard_master_v2 & reporting.mart_fact_stock_historical
-- Schedule: Daily at 06:00 AM WIB (07:00 WITA / 23:00 UTC)
-- =============================================================================

-- 1. Create or Replace Materialized Table for Master Summary V2
CREATE OR REPLACE TABLE `your-gcp-project-id.reporting.mart_summary_dashboard_master_v2`
OPTIONS(
  description="Physical summary table for Power BI & Looker Studio dashboard to eliminate live query scan costs."
) AS
SELECT *
FROM `your-gcp-project-id.reporting.v_summary_dashboard_master_v2`;

-- 2. Create or Replace Materialized Table for Production Master Summary
CREATE OR REPLACE TABLE `your-gcp-project-id.reporting.mart_summary_dashboard_master`
OPTIONS(
  description="Physical summary table for Production Master View."
) AS
SELECT *
FROM `your-gcp-project-id.reporting.v_summary_dashboard_master`;

-- 3. Create or Replace Materialized Table for Historical Stock
CREATE OR REPLACE TABLE `your-gcp-project-id.reporting.mart_fact_stock_historical`
PARTITION BY DATE(main_date)
CLUSTER BY brand, sku_code
OPTIONS(
  description="Physical historical stock table partitioned by date."
) AS
SELECT *
FROM `your-gcp-project-id.reporting.v_fact_stock_historical`;
