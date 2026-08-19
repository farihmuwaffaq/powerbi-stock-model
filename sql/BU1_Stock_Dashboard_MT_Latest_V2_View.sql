-- ============================================================
-- VIEW V2 (STAGING/TESTING): v_fact_stock_mt_latest_v2
-- Dataset: your-gcp-project-id.reporting
-- Sumber Data: your-gcp-project-id.reporting.v_fact_stock_mt_reconciled
-- Fitur: Terpisah dari View Production (v_fact_stock_mt_latest)
--        Menyediakan snapshot stok MT 100% Up-to-Date (posisi Agustus 2026) dengan National Chain-Level Roll-Forward Coverage (Solution 1)
-- ============================================================

CREATE OR REPLACE VIEW `your-gcp-project-id.reporting.v_fact_stock_mt_latest_v2` AS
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

  -- Supplementary Audited Store Metric
  repsly_audited_store_qty,

  -- Governance & Quality Indicators
  stock_source_type,
  confidence_level,
  discrepancy_flag
FROM `your-gcp-project-id.reporting.v_fact_stock_mt_reconciled`;
