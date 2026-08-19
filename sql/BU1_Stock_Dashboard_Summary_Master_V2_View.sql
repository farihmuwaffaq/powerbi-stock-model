-- ============================================================
-- VIEW V2 (STAGING/TESTING): v_summary_dashboard_master_v2
-- Dataset: your-gcp-project-id.reporting
-- Fitur: Terpisah dari Master View Production (v_summary_dashboard_master)
--        Solution 1 Engine: National Chain Roll-Forward Engine (HQ Snapshot Baseline + Cumulative SI - Cumulative SO)
--        Menjaga 100% Total Toko Nasional se-Indonesia, dengan per pemutakhiran data per Agustus 2026.
--        Stok & WOI MT diselaraskan presisi simetris 3 Channel Utama (Watsons, Guardian, Sociolla).
-- ============================================================

CREATE OR REPLACE VIEW `your-gcp-project-id.reporting.v_summary_dashboard_master_v2` AS
WITH 
-- 1. Warehouse Stock (Aggregated per SKU)
wh_agg AS (
  SELECT sku_code, SUM(stock_qty) AS whs_stock_qty
  FROM `your-gcp-project-id.reporting.v_fact_stock_warehouse_latest`
  GROUP BY sku_code
),

-- 2. GT Distributor Stock (Aggregated per SKU)
db_agg AS (
  SELECT sku AS sku_code, SUM(total_stock_qty) AS db_stock_qty
  FROM `your-gcp-project-id.reporting.v_fact_stock_distributor_gt`
  GROUP BY sku
),

-- 3. Reconciled MT Store Stock V2 (Aggregated per SKU reading from v_fact_stock_mt_latest_v2)
mt_agg AS (
  SELECT 
    sku_code,
    -- Specific Account Stock Qty (National Roll-Forward Offline + Online)
    SUM(CASE WHEN TRIM(UPPER(account)) = 'WATSONS' THEN mt_store_stock_qty ELSE 0 END) AS watsons_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) = 'GUARDIAN' THEN mt_store_stock_qty ELSE 0 END) AS guardian_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) = 'SOCIOLLA' THEN mt_store_stock_qty ELSE 0 END) AS sociolla_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) IN ('DANDAN', 'DAN+DAN') THEN mt_store_stock_qty ELSE 0 END) AS dandan_stock_qty,

    -- Reconciled MT Store Stock Qty & Value (Strictly Aligned 3 Core Accounts for Precise WOI)
    SUM(CASE WHEN TRIM(UPPER(account)) IN ('WATSONS', 'GUARDIAN', 'SOCIOLLA') THEN mt_offline_stock_qty ELSE 0 END) AS mt_offline_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) IN ('WATSONS', 'GUARDIAN', 'SOCIOLLA') THEN mt_online_stock_qty ELSE 0 END) AS mt_online_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) IN ('WATSONS', 'GUARDIAN', 'SOCIOLLA') THEN mt_transit_stock_qty ELSE 0 END) AS mt_transit_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) IN ('WATSONS', 'GUARDIAN', 'SOCIOLLA') THEN mt_store_stock_qty ELSE 0 END) AS mt_store_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) IN ('WATSONS', 'GUARDIAN', 'SOCIOLLA') THEN mt_total_inc_transit_qty ELSE 0 END) AS mt_total_inc_transit_qty,

    -- Supplementary Audited Physical Store Metric (Repsly BA/MD)
    SUM(CASE WHEN TRIM(UPPER(account)) IN ('WATSONS', 'GUARDIAN', 'SOCIOLLA') THEN repsly_audited_store_qty ELSE 0 END) AS repsly_audited_store_qty,

    -- Governance Badges MT
    MAX(as_of_date) AS mt_as_of_date,
    MIN(stock_freshness_status) AS mt_stock_freshness_status,
    STRING_AGG(DISTINCT stock_source_type, '/' ORDER BY stock_source_type) AS mt_stock_source_type,
    STRING_AGG(DISTINCT confidence_level, '/' ORDER BY confidence_level) AS mt_confidence_level
  FROM `your-gcp-project-id.reporting.v_fact_stock_mt_latest_v2`
  GROUP BY sku_code
),

-- 4. GT Store Stock (Aggregated per SKU)
gt_store_agg AS (
  SELECT sku_code, SUM(stock_qty) AS gt_store_stock_qty
  FROM `your-gcp-project-id.reporting.v_fact_stock_store_gt_summary_latest`
  GROUP BY sku_code
)

SELECT
  -- Master Product Identifiers & Taxonomy
  p.brand AS brand,
  p.sku_code AS sku_code,
  COALESCE(cb.sku_name, p.description) AS description,
  COALESCE(cb.Standardize_Name, cb.sku_name, p.description) AS standardize_name,
  COALESCE(cb.category, p.category) AS category,
  
  -- Standarisasi Segment
  CASE
    WHEN UPPER(COALESCE(cb.segment, p.segment)) LIKE '%BASE MAKEUP%' THEN '1. BASE MAKEUP'
    WHEN UPPER(COALESCE(cb.segment, p.segment)) LIKE '%REMOV%' THEN '2. MAKE UP REMOVER'
    WHEN UPPER(COALESCE(cb.segment, p.segment)) LIKE '%FACE%' AND UPPER(COALESCE(cb.segment, p.segment)) NOT LIKE '%BASE%' THEN '3. FACE'
    WHEN UPPER(COALESCE(cb.segment, p.segment)) LIKE '%EYE%' THEN '4. EYES'
    WHEN UPPER(COALESCE(cb.segment, p.segment)) LIKE '%LIP%' THEN '5. LIPS'
    WHEN UPPER(COALESCE(cb.segment, p.segment)) LIKE '%SET%' THEN '6. SET'
    ELSE COALESCE(cb.segment, p.segment)
  END AS segment,

  COALESCE(cb.sub_segment_1, p.subsegment) AS subsegment,
  cb.product_database_subsegments AS product_database_subsegments,
  cb.variant AS variant,
  cb.skin_concern AS skin_concern,
  cb.active_ingredient AS active_ingredient,
  cb.sku_grouping AS sku_grouping,
  cb.product_lifecycle AS product_lifecycle,
  COALESCE(p.product_status, 'Normal') AS product_status,

  -- Pricing
  p.srp AS srp,
  p.sip AS sip,
  p.stp AS stp,

  -- 1. Stock Quantities Across 4 Domains
  COALESCE(w.whs_stock_qty, 0) AS whs_stock_qty,
  COALESCE(d.db_stock_qty, 0) AS db_stock_qty,
  
  -- Rincian Stok MT Reconciled V2 (Qty Pcs - Solution 1 National Coverage)
  COALESCE(m.mt_offline_stock_qty, 0) AS mt_offline_stock_qty,
  COALESCE(m.mt_online_stock_qty, 0) AS mt_online_stock_qty,
  COALESCE(m.mt_transit_stock_qty, 0) AS mt_transit_stock_qty,
  COALESCE(m.mt_store_stock_qty, 0) AS mt_store_stock_qty,
  COALESCE(m.mt_total_inc_transit_qty, 0) AS mt_total_inc_transit_qty,

  -- Metrik Suplemen: Stok Fisik Toko Ter-Audit Repsly (BA + MD)
  COALESCE(m.repsly_audited_store_qty, 0) AS repsly_audited_store_qty,
  
  -- Rincian Stok MT per Channel (Qty)
  COALESCE(m.watsons_stock_qty, 0) AS watsons_stock_qty,
  COALESCE(m.guardian_stock_qty, 0) AS guardian_stock_qty,
  COALESCE(m.sociolla_stock_qty, 0) AS sociolla_stock_qty,
  COALESCE(m.dandan_stock_qty, 0) AS dandan_stock_qty,

  COALESCE(g.gt_store_stock_qty, 0) AS gt_store_stock_qty,
  (COALESCE(m.mt_store_stock_qty, 0) + COALESCE(g.gt_store_stock_qty, 0)) AS total_store_stock_qty,

  -- 2. Stock Values Across 4 Domains (Value = Qty * SRP)
  (COALESCE(w.whs_stock_qty, 0) * COALESCE(p.srp, 0)) AS whs_stock_val,
  (COALESCE(d.db_stock_qty, 0) * COALESCE(p.srp, 0)) AS db_stock_val,
  (COALESCE(m.mt_offline_stock_qty, 0) * COALESCE(p.srp, 0)) AS mt_offline_stock_val,
  (COALESCE(m.mt_online_stock_qty, 0) * COALESCE(p.srp, 0)) AS mt_online_stock_val,
  (COALESCE(m.mt_transit_stock_qty, 0) * COALESCE(p.srp, 0)) AS mt_transit_stock_val,
  (COALESCE(m.mt_store_stock_qty, 0) * COALESCE(p.srp, 0)) AS mt_store_stock_val,
  (COALESCE(m.mt_total_inc_transit_qty, 0) * COALESCE(p.srp, 0)) AS mt_total_inc_transit_val,
  
  -- Rincian Stok MT per Channel (Value = Qty * SRP)
  (COALESCE(m.watsons_stock_qty, 0) * COALESCE(p.srp, 0)) AS watsons_stock_val,
  (COALESCE(m.guardian_stock_qty, 0) * COALESCE(p.srp, 0)) AS guardian_stock_val,
  (COALESCE(m.sociolla_stock_qty, 0) * COALESCE(p.srp, 0)) AS sociolla_stock_val,
  (COALESCE(m.dandan_stock_qty, 0) * COALESCE(p.srp, 0)) AS dandan_stock_val,

  (COALESCE(g.gt_store_stock_qty, 0) * COALESCE(p.srp, 0)) AS gt_store_stock_val,
  ((COALESCE(m.mt_store_stock_qty, 0) + COALESCE(g.gt_store_stock_qty, 0)) * COALESCE(p.srp, 0)) AS total_store_stock_val,

  -- 3. L3M Sales & Inventory Metrics
  COALESCE(s.l3m_si_mt_qty, 0) AS l3m_si_mt_qty,
  COALESCE(s.l3m_si_mt_value, 0) AS l3m_si_mt_value,
  COALESCE(s.l3m_so_mt_qty, 0) AS l3m_so_mt_qty,
  COALESCE(s.l3m_so_mt_value, 0) AS l3m_so_mt_value,
  
  -- Rincian MT Penjualan (L3M SO) per Channel
  COALESCE(s.l3m_so_watsons_qty, 0) AS l3m_so_watsons_qty,
  COALESCE(s.l3m_so_watsons_value, 0) AS l3m_so_watsons_value,
  COALESCE(s.l3m_so_guardian_qty, 0) AS l3m_so_guardian_qty,
  COALESCE(s.l3m_so_guardian_value, 0) AS l3m_so_guardian_value,
  COALESCE(s.l3m_so_sociolla_qty, 0) AS l3m_so_sociolla_qty,
  COALESCE(s.l3m_so_sociolla_value, 0) AS l3m_so_sociolla_value,

  COALESCE(s.l3m_si_gt_qty, 0) AS l3m_si_gt_qty,
  COALESCE(s.l3m_si_gt_value, 0) AS l3m_si_gt_value,
  COALESCE(s.l3m_st_gt_qty, 0) AS l3m_st_gt_qty,
  COALESCE(s.l3m_st_gt_value, 0) AS l3m_st_gt_value,
  COALESCE(s.l3m_so_gt_qty, 0) AS l3m_so_gt_qty,
  COALESCE(s.l3m_so_gt_value, 0) AS l3m_so_gt_value,

  -- Combined MT + GT Metrics
  COALESCE(s.l3m_si_mt_gt_qty, 0) AS l3m_si_mt_gt_qty,
  COALESCE(s.l3m_si_mt_gt_value, 0) AS l3m_si_mt_gt_value,
  COALESCE(s.l3m_so_mt_gt_qty, 0) AS l3m_so_mt_gt_qty,
  COALESCE(s.l3m_so_mt_gt_value, 0) AS l3m_so_mt_gt_value,
  
  -- MT Channel Weeks of Inventory (WOI = Stock Qty / (L3M SO Qty / 4.33))
  SAFE_DIVIDE(COALESCE(m.watsons_stock_qty, 0), (COALESCE(s.l3m_so_watsons_qty, 0) / 4.33)) AS watsons_woi,
  SAFE_DIVIDE(COALESCE(m.guardian_stock_qty, 0), (COALESCE(s.l3m_so_guardian_qty, 0) / 4.33)) AS guardian_woi,
  SAFE_DIVIDE(COALESCE(m.sociolla_stock_qty, 0), (COALESCE(s.l3m_so_sociolla_qty, 0) / 4.33)) AS sociolla_woi,

  -- 4. Governance Metadata MT V2
  m.mt_as_of_date AS mt_as_of_date,
  COALESCE(m.mt_stock_freshness_status, 'FRESH') AS mt_stock_freshness_status,
  m.mt_stock_source_type AS mt_stock_source_type,
  m.mt_confidence_level AS mt_confidence_level,

  -- 5. Computed Alert Status & Action Plan per Domain Resmi
  -- A. WHS Alert & Action Plan
  CASE
    WHEN SAFE_DIVIDE(COALESCE(w.whs_stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) < 4 THEN 'ðŸ”´ OOS Risk'
    WHEN SAFE_DIVIDE(COALESCE(w.whs_stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 8 THEN 'ðŸŸ¢ Healthy'
    WHEN SAFE_DIVIDE(COALESCE(w.whs_stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 12 THEN 'ðŸŸ  Watch Out'
    ELSE 'ðŸ›‘ Critical'
  END AS whs_alert_status,

  CASE
    WHEN SAFE_DIVIDE(COALESCE(w.whs_stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) < 4 THEN 'Order to plant'
    WHEN SAFE_DIVIDE(COALESCE(w.whs_stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 8 THEN 'Normal'
    WHEN SAFE_DIVIDE(COALESCE(w.whs_stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 12 THEN 'Adjust Next Batch Volume'
    ELSE 'Stop Production'
  END AS whs_action_plan,

  -- B. GT DB Alert & Action Plan
  CASE
    WHEN SAFE_DIVIDE(COALESCE(d.db_stock_qty, 0), (COALESCE(s.l3m_st_gt_qty, 0) / 4.33)) < 6 THEN 'ðŸ”´ OOS Risk'
    WHEN SAFE_DIVIDE(COALESCE(d.db_stock_qty, 0), (COALESCE(s.l3m_st_gt_qty, 0) / 4.33)) <= 10 THEN 'ðŸŸ¢ Healthy'
    WHEN SAFE_DIVIDE(COALESCE(d.db_stock_qty, 0), (COALESCE(s.l3m_st_gt_qty, 0) / 4.33)) <= 12 THEN 'ðŸŸ  Watch Out'
    ELSE 'ðŸ›‘ Critical'
  END AS db_alert_status,

  CASE
    WHEN SAFE_DIVIDE(COALESCE(d.db_stock_qty, 0), (COALESCE(s.l3m_st_gt_qty, 0) / 4.33)) < 6 THEN 'Order PO'
    WHEN SAFE_DIVIDE(COALESCE(d.db_stock_qty, 0), (COALESCE(s.l3m_st_gt_qty, 0) / 4.33)) <= 10 THEN 'Normal'
    WHEN SAFE_DIVIDE(COALESCE(d.db_stock_qty, 0), (COALESCE(s.l3m_st_gt_qty, 0) / 4.33)) <= 12 THEN 'Adjust Next Incoming'
    ELSE 'Watchout Sell in, Accelerate ST'
  END AS db_action_plan,

  -- C. GT Store Alert & Action Plan
  CASE
    WHEN SAFE_DIVIDE(COALESCE(g.gt_store_stock_qty, 0), (COALESCE(s.l3m_so_gt_qty, 0) / 4.33)) < 4 THEN 'ðŸ”´ OOS Risk'
    WHEN SAFE_DIVIDE(COALESCE(g.gt_store_stock_qty, 0), (COALESCE(s.l3m_so_gt_qty, 0) / 4.33)) <= 8 THEN 'ðŸŸ¢ Healthy'
    ELSE 'ðŸ›‘ Critical'
  END AS gt_store_alert_status,

  CASE
    WHEN SAFE_DIVIDE(COALESCE(g.gt_store_stock_qty, 0), (COALESCE(s.l3m_so_gt_qty, 0) / 4.33)) < 4 THEN 'Order PO'
    WHEN SAFE_DIVIDE(COALESCE(g.gt_store_stock_qty, 0), (COALESCE(s.l3m_so_gt_qty, 0) / 4.33)) <= 8 THEN 'Normal'
    ELSE 'Watchout Sell in, Accelerate SO'
  END AS gt_store_action_plan,

  -- D. MT Alert & Action Plan (Presisly Aligned 3 Core Accounts)
  CASE
    WHEN SAFE_DIVIDE(COALESCE(m.mt_store_stock_qty, 0), (COALESCE(s.l3m_so_mt_qty, 0) / 4.33)) < 4 THEN 'ðŸ”´ OOS Risk'
    WHEN SAFE_DIVIDE(COALESCE(m.mt_store_stock_qty, 0), (COALESCE(s.l3m_so_mt_qty, 0) / 4.33)) <= 8 THEN 'ðŸŸ¢ Healthy'
    WHEN SAFE_DIVIDE(COALESCE(m.mt_store_stock_qty, 0), (COALESCE(s.l3m_so_mt_qty, 0) / 4.33)) <= 12 THEN 'ðŸŸ  Watch Out'
    ELSE 'ðŸ›‘ Critical'
  END AS mt_alert_status,

  CASE
    WHEN SAFE_DIVIDE(COALESCE(m.mt_store_stock_qty, 0), (COALESCE(s.l3m_so_mt_qty, 0) / 4.33)) < 4 THEN 'Order PO'
    WHEN SAFE_DIVIDE(COALESCE(m.mt_store_stock_qty, 0), (COALESCE(s.l3m_so_mt_qty, 0) / 4.33)) <= 8 THEN 'Normal'
    WHEN SAFE_DIVIDE(COALESCE(m.mt_store_stock_qty, 0), (COALESCE(s.l3m_so_mt_qty, 0) / 4.33)) <= 12 THEN 'Adjust Next Incoming'
    ELSE 'Watchout Sell in, Accelerate SO'
  END AS mt_action_plan,

  -- SKU Stock Exchange Plan Status (WHS OOS Risk AND DB Critical)
  CASE
    WHEN SAFE_DIVIDE(COALESCE(w.whs_stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) < 4 
     AND SAFE_DIVIDE(COALESCE(d.db_stock_qty, 0), (COALESCE(s.l3m_st_gt_qty, 0) / 4.33)) > 12 
    THEN 'âš ï¸ REALLOCATE: Recall from GT DB to WHS'
    ELSE 'Normal'
  END AS stock_exchange_plan_status

FROM `your-gcp-project-id.reporting.dim_product` p
LEFT JOIN `your-gcp-project-id.category.fact_category_bible` cb
  ON UPPER(p.sku_code) = UPPER(cb.sku_code)
LEFT JOIN wh_agg w ON p.sku_code = w.sku_code
LEFT JOIN db_agg d ON p.sku_code = d.sku_code
LEFT JOIN mt_agg m ON p.sku_code = m.sku_code
LEFT JOIN gt_store_agg g ON p.sku_code = g.sku_code
LEFT JOIN `your-gcp-project-id.reporting.v_summary_l3m_sku` s ON p.sku_code = s.sku_code;
