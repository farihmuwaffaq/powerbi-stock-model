-- ============================================================
-- VIEW: v_fact_stock_warehouse_l3m_summary
-- Dataset: your-gcp-project-id.reporting
-- Sumber Taxonomy Produk: your-gcp-project-id.category.fact_category_bible (Standardized Segments)
-- Fitur: Stock Qty & Stock Value (Qty * SRP) + Alert Status & Action Plan Resmi Gudang
-- Tujuan: Pre-aggregate stok gudang per SKU (menggabungkan YK, SBY, MKS, KLM)
--         lalu di-join 1-to-1 dengan dim_product, fact_category_bible, dan v_summary_l3m_sku.
-- ============================================================

CREATE OR REPLACE VIEW `your-gcp-project-id.reporting.v_fact_stock_warehouse_l3m_summary` AS
WITH wh_aggregated AS (
  -- Agregasi total stok gudang nasional per SKU (menggabungkan lokasi YK, SBY, MKS, KLM)
  SELECT
    sku_code,
    SUM(stock_qty) AS stock_qty,
    MAX(as_of_date) AS as_of_date
  FROM `your-gcp-project-id.reporting.v_fact_stock_warehouse_latest`
  GROUP BY sku_code
)
SELECT
  -- Master Product Identifiers & Taxonomy
  p.brand AS brand,
  p.sku_code AS sku_code,
  COALESCE(cb.sku_name, p.description) AS description,
  cb.sku_name AS standardize_name,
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
  COALESCE(p.product_status, 'Normal') AS product_status,
  
  -- Pricing
  p.srp AS srp,
  p.sip AS sip,
  p.stp AS stp,
  
  -- Warehouse Stock Info (Qty & Value)
  w.as_of_date,
  COALESCE(w.stock_qty, 0) AS stock_qty,
  (COALESCE(w.stock_qty, 0) * COALESCE(p.srp, 0)) AS stock_val,
  
  -- L3M MT Metrics
  COALESCE(s.l3m_si_mt_qty, 0) AS l3m_si_mt_qty,
  COALESCE(s.l3m_si_mt_value, 0) AS l3m_si_mt_value,
  COALESCE(s.l3m_so_mt_qty, 0) AS l3m_so_mt_qty,
  COALESCE(s.l3m_so_mt_value, 0) AS l3m_so_mt_value,

  -- L3M GT Metrics
  COALESCE(s.l3m_si_gt_qty, 0) AS l3m_si_gt_qty,
  COALESCE(s.l3m_si_gt_value, 0) AS l3m_si_gt_value,
  COALESCE(s.l3m_st_gt_qty, 0) AS l3m_st_gt_qty,
  COALESCE(s.l3m_st_gt_value, 0) AS l3m_st_gt_value,
  COALESCE(s.l3m_so_gt_qty, 0) AS l3m_so_gt_qty,
  COALESCE(s.l3m_so_gt_value, 0) AS l3m_so_gt_value,

  -- L3M Total (MT + GT)
  COALESCE(s.l3m_si_mt_gt_qty, 0) AS l3m_si_mt_gt_qty,
  COALESCE(s.l3m_si_mt_gt_value, 0) AS l3m_si_mt_gt_value,
  COALESCE(s.l3m_so_mt_gt_qty, 0) AS l3m_so_mt_gt_qty,
  COALESCE(s.l3m_so_mt_gt_value, 0) AS l3m_so_mt_gt_value,

  -- Channel L3M SO
  COALESCE(s.l3m_so_watsons_qty, 0) AS l3m_so_watsons_qty,
  COALESCE(s.l3m_so_guardian_qty, 0) AS l3m_so_guardian_qty,
  COALESCE(s.l3m_so_sociolla_qty, 0) AS l3m_so_sociolla_qty,

  -- Computed WOI Warehouse (Weeks of Inventory = Stock Qty / (L3M SI MT+GT / 4.33))
  ROUND(SAFE_DIVIDE(COALESCE(w.stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)), 2) AS woi_warehouse,

  -- Computed WHS Alert Status & Action Plan Resmi
  CASE
    WHEN SAFE_DIVIDE(COALESCE(w.stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) < 4 THEN 'ðŸ”´ OOS Risk'
    WHEN SAFE_DIVIDE(COALESCE(w.stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 8 THEN 'ðŸŸ¢ Healthy'
    WHEN SAFE_DIVIDE(COALESCE(w.stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 12 THEN 'ðŸŸ  Watch Out'
    ELSE 'ðŸ›‘ Critical'
  END AS whs_alert_status,

  CASE
    WHEN SAFE_DIVIDE(COALESCE(w.stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) < 4 THEN 'Order to plant'
    WHEN SAFE_DIVIDE(COALESCE(w.stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 8 THEN 'Normal'
    WHEN SAFE_DIVIDE(COALESCE(w.stock_qty, 0), (COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33)) <= 12 THEN 'Adjust Next Batch Volume'
    ELSE 'Stop Production'
  END AS whs_action_plan

FROM `your-gcp-project-id.reporting.dim_product` p
LEFT JOIN `your-gcp-project-id.category.fact_category_bible` cb
  ON UPPER(p.sku_code) = UPPER(cb.sku_code)
LEFT JOIN wh_aggregated w ON p.sku_code = w.sku_code
LEFT JOIN `your-gcp-project-id.reporting.v_summary_l3m_sku` s ON p.sku_code = s.sku_code;
