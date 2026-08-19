-- ============================================================
-- VIEW: v_fact_stock_mt_latest
-- Dataset: your-gcp-project-id.reporting
-- Sumber Data: your-gcp-project-id.reporting.v_fact_stock_mt_reconciled
-- Fitur: Multi-Source Reconciled MT Stock Engine (BA MT + MD MT + Official HQ + SI/SO Roll-Forward)
-- Tujuan: Menyediakan snapshot stok MT 100% Up-to-Date per account, brand, dan SKU
--         untuk dikonsumsi oleh master summary view & Looker Studio.
-- ============================================================

CREATE OR REPLACE VIEW `your-gcp-project-id.reporting.v_fact_stock_mt_latest` AS
SELECT
  account,
  sku_code,
  brand,
  as_of_date,
  loaded_at,
  is_latest_report,
  report_data_status,
  stock_age_days,
  stock_freshness_status,
  mt_offline_stock_qty,
  mt_online_stock_qty,
  mt_transit_stock_qty,
  mt_store_stock_qty,
  mt_total_inc_transit_qty,

  -- Governance & Quality Indicators
  stock_source_type,
  confidence_level,
  discrepancy_flag
FROM `your-gcp-project-id.reporting.v_fact_stock_mt_reconciled`;
