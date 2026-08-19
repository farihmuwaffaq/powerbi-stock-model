-- ============================================================
-- VIEW: v_fact_stock_mt_reconciled
-- Dataset: your-gcp-project-id.reporting
-- Solution Strategy: 1. National Chain-Level Roll-Forward Engine (Fixed Pre-Aggregated Joins)
--        - Baseline: Official HQ Mart Feed (mt_mart_stock_current_v) per Account, Brand, SKU
--        - Pre-aggregated Movement: + Cumulative Sell-In (si_preatlas_v2_v) - Cumulative Sell-Out (so_preatlas_v2_v)
--        - Prevents Cartesian Row Multiplication (M x N)
--        - Guardrails: Negative Stock Guard (GREATEST 0)
--        - Audit Reference: Repsly BA MT & MD MT Store Audit (Sampled Store Audit)
-- Tujuan: Menjadikan data stok MT 100% Up-to-Date (posisi Agustus 2026) dengan 100% National Store Coverage
-- ============================================================

CREATE OR REPLACE VIEW `your-gcp-project-id.reporting.v_fact_stock_mt_reconciled` AS
WITH 
-- 1. Official HQ Mart Current Feed (Baseline T0 per Account, Brand, SKU)
hq_mart_agg AS (
  SELECT
    UPPER(TRIM(account)) AS account,
    UPPER(TRIM(brand)) AS brand,
    UPPER(TRIM(sku_code)) AS sku_code,
    date AS hq_as_of_date,
    MAX(_ingested_at) AS hq_loaded_at,
    SUM(CASE WHEN attribute = 'offline' THEN qty ELSE 0 END) AS hq_offline_qty,
    SUM(CASE WHEN attribute = 'online' THEN qty ELSE 0 END) AS hq_online_qty,
    SUM(CASE WHEN attribute = 'transit' THEN qty ELSE 0 END) AS hq_transit_qty,
    SUM(CASE WHEN attribute IN ('offline', 'online') THEN qty ELSE 0 END) AS hq_store_qty
  FROM `your-gcp-project-id.mt_schema.mt_mart_stock_current_v`
  GROUP BY account, brand, sku_code, date
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY UPPER(TRIM(account)), UPPER(TRIM(brand)), UPPER(TRIM(sku_code))
    ORDER BY date DESC
  ) = 1
),

-- 2. Repsly Store Audit (BA MT + MD MT Matrix for Audited Store Verification)
repsly_mt_audit AS (
  SELECT
    date AS stock_as_of_date,
    UPPER(TRIM(a.place_code)) AS store_code,
    UPPER(TRIM(a.sku)) AS sku_code,
    COALESCE(b.brand, IF(a.sku LIKE 'F%', 'FACERINNA', 'UNKNOWN')) AS brand,
    
    -- Normalisasi Nama Account MT
    CASE
      WHEN UPPER(TRIM(c.account_code)) IN ('WTS', 'WATSONS') OR UPPER(a.place_name) LIKE '%WATSON%' THEN 'WATSONS'
      WHEN UPPER(TRIM(c.account_code)) IN ('GDN', 'GUARDIAN') OR UPPER(a.place_name) LIKE '%GUARD%' THEN 'GUARDIAN'
      WHEN UPPER(TRIM(c.account_code)) IN ('SOC', 'SOCIOLLA') OR UPPER(a.place_name) LIKE '%SOCIOLLA%' THEN 'SOCIOLLA'
      WHEN UPPER(TRIM(c.account_code)) IN ('DAN', 'DANDAN', 'DAN+DAN') OR UPPER(a.place_name) LIKE '%DAN%' THEN 'DANDAN'
      WHEN UPPER(TRIM(c.account_code)) IN ('BTS', 'BOOTS') OR UPPER(a.place_name) LIKE '%BOOTS%' THEN 'BOOTS'
      WHEN UPPER(TRIM(c.account_code)) IN ('AEO', 'AEON') OR UPPER(a.place_name) LIKE '%AEON%' THEN 'AEON'
      ELSE COALESCE(UPPER(TRIM(c.account_code)), 'OTHER MT')
    END AS account,

    a.stock_qty,
    template_name,
    CASE WHEN template_name LIKE '%BA%' THEN 'BA' ELSE 'MD' END AS stock_source
  FROM `your-gcp-project-id.repsly.repsly_stock_forms_matrix` a
  LEFT JOIN `your-gcp-project-id.gt_schema.master_product` b ON UPPER(a.sku) = UPPER(b.sku)
  LEFT JOIN `your-gcp-project-id.repsly.ind_dim_clients` c ON a.place_code = 
    CASE 
      WHEN ARRAY_LENGTH(SPLIT(c.code, '-')) = 3 THEN SPLIT(c.code, '-')[SAFE_OFFSET(1)] || '-' || SPLIT(c.code, '-')[SAFE_OFFSET(2)]
      WHEN ARRAY_LENGTH(SPLIT(c.code, '-')) = 2 THEN SPLIT(c.code, '-')[SAFE_OFFSET(1)]
      ELSE c.code
    END
  WHERE template_name IN (
    'IND-SKT Weekly Tasks BA MT Matrix',
    'IND-TPH Weekly Tasks BA MT Matrix',
    'IND-FCR Weekly Tasks BA MT Matrix',
    'IND-MD Tasks Matrix'
  )
  AND (c.store_category = 'MT' OR a.template_name LIKE '%MT%')
  AND stock_qty >= 0 AND stock_qty <= 100000
),

repsly_store_latest AS (
  SELECT
    account,
    brand,
    sku_code,
    stock_as_of_date,
    stock_qty
  FROM repsly_mt_audit
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY store_code, sku_code 
    ORDER BY stock_as_of_date DESC, 
      CASE WHEN stock_source = 'BA' THEN 1 ELSE 2 END
  ) = 1
),

repsly_audited_agg AS (
  SELECT
    account,
    brand,
    sku_code,
    MAX(stock_as_of_date) AS repsly_as_of_date,
    SUM(stock_qty) AS repsly_audited_store_qty,
    COUNT(DISTINCT sku_code) AS repsly_audited_skus
  FROM repsly_store_latest
  WHERE DATE_DIFF(CURRENT_DATE(), stock_as_of_date, DAY) <= 14
  GROUP BY account, brand, sku_code
),

-- 3. Pre-aggregated Sell-In Outbound per Account, Brand, SKU since HQ Snapshot Date
si_pre_agg AS (
  SELECT
    UPPER(TRIM(si.account)) AS account,
    UPPER(TRIM(si.brand)) AS brand,
    UPPER(TRIM(si.sku_code)) AS sku_code,
    SUM(si.si_outbound_qty) AS cum_si_qty,
    MAX(si.calendar_date) AS max_si_date
  FROM `your-gcp-project-id.mt_schema.si_preatlas_v2_v` si
  JOIN hq_mart_agg h 
    ON UPPER(TRIM(si.account)) = h.account 
   AND UPPER(TRIM(si.brand)) = h.brand 
   AND UPPER(TRIM(si.sku_code)) = h.sku_code
  WHERE si.calendar_date > h.hq_as_of_date
  GROUP BY account, brand, sku_code
),

-- 4. Pre-aggregated Sell-Out POS per Account, Brand, SKU since HQ Snapshot Date
so_pre_agg AS (
  SELECT
    UPPER(TRIM(so.account)) AS account,
    UPPER(TRIM(so.brand)) AS brand,
    UPPER(TRIM(so.sku_code)) AS sku_code,
    SUM(so.so_qty) AS cum_so_qty,
    MAX(so.calendar_date) AS max_so_date
  FROM `your-gcp-project-id.mt_schema.so_preatlas_v2_v` so
  JOIN hq_mart_agg h 
    ON UPPER(TRIM(so.account)) = h.account 
   AND UPPER(TRIM(so.brand)) = h.brand 
   AND UPPER(TRIM(so.sku_code)) = h.sku_code
  WHERE so.calendar_date > h.hq_as_of_date
  GROUP BY account, brand, sku_code
),

-- National Roll-Forward Engine (Pre-aggregated SI - SO Joined to HQ Baseline)
movement_agg AS (
  SELECT
    h.account,
    h.brand,
    h.sku_code,
    h.hq_as_of_date,
    h.hq_offline_qty,
    h.hq_online_qty,
    h.hq_transit_qty,
    COALESCE(si.cum_si_qty, 0) AS cum_si_qty,
    COALESCE(so.cum_so_qty, 0) AS cum_so_qty,
    si.max_si_date,
    so.max_so_date
  FROM hq_mart_agg h
  LEFT JOIN si_pre_agg si ON h.account = si.account AND h.brand = si.brand AND h.sku_code = si.sku_code
  LEFT JOIN so_pre_agg so ON h.account = so.account AND h.brand = so.brand AND h.sku_code = so.sku_code
)

SELECT
  m.account,
  m.sku_code,
  m.brand,
  
  -- Effective As Of Date (Escalated to latest transaction date)
  GREATEST(
    m.hq_as_of_date,
    COALESCE(m.max_si_date, m.hq_as_of_date),
    COALESCE(m.max_so_date, m.hq_as_of_date),
    COALESCE(r.repsly_as_of_date, m.hq_as_of_date)
  ) AS as_of_date,

  CURRENT_TIMESTAMP() AS loaded_at,
  TRUE AS is_latest_report,
  'DATA FOR LATEST REPORT' AS report_data_status,

  DATE_DIFF(
    CURRENT_DATE('Asia/Jakarta'),
    GREATEST(
      m.hq_as_of_date,
      COALESCE(m.max_si_date, m.hq_as_of_date),
      COALESCE(m.max_so_date, m.hq_as_of_date),
      COALESCE(r.repsly_as_of_date, m.hq_as_of_date)
    ),
    DAY
  ) AS stock_age_days,

  CASE
    WHEN DATE_DIFF(
      CURRENT_DATE('Asia/Jakarta'),
      GREATEST(
        m.hq_as_of_date,
        COALESCE(m.max_si_date, m.hq_as_of_date),
        COALESCE(m.max_so_date, m.hq_as_of_date),
        COALESCE(r.repsly_as_of_date, m.hq_as_of_date)
      ),
      DAY
    ) <= 7 THEN 'FRESH'
    WHEN DATE_DIFF(
      CURRENT_DATE('Asia/Jakarta'),
      GREATEST(
        m.hq_as_of_date,
        COALESCE(m.max_si_date, m.hq_as_of_date),
        COALESCE(m.max_so_date, m.hq_as_of_date),
        COALESCE(r.repsly_as_of_date, m.hq_as_of_date)
      ),
      DAY
    ) <= 31 THEN 'AGING'
    ELSE 'STALE'
  END AS stock_freshness_status,

  -- 1. National Reconciled Offline Stock Qty (Solution 1: Pre-aggregated Roll-Forward with Negative Guard)
  GREATEST(0, m.hq_offline_qty + m.cum_si_qty - m.cum_so_qty) AS mt_offline_stock_qty,

  -- 2. Preserved Online Stock Qty
  m.hq_online_qty AS mt_online_stock_qty,

  -- 3. Preserved Transit Stock Qty
  m.hq_transit_qty AS mt_transit_stock_qty,

  -- 4. National MT Store Stock Qty (Offline + Online)
  (GREATEST(0, m.hq_offline_qty + m.cum_si_qty - m.cum_so_qty) + m.hq_online_qty) AS mt_store_stock_qty,

  -- 5. Total National MT Stock Inc Transit Qty
  (GREATEST(0, m.hq_offline_qty + m.cum_si_qty - m.cum_so_qty) + m.hq_online_qty + m.hq_transit_qty) AS mt_total_inc_transit_qty,

  -- Supplementary Audited Store Metrics (Audit Physical Toko Repsly)
  COALESCE(r.repsly_audited_store_qty, 0) AS repsly_audited_store_qty,

  -- Governance Indicators
  '4. CALCULATED_NATIONAL_ROLLFORWARD' AS stock_source_type,
  'HIGH (National SI/SO Roll-Forward)' AS confidence_level,

  CASE
    WHEN (m.hq_offline_qty + m.cum_si_qty - m.cum_so_qty) < 0 THEN 'NEGATIVE_GUARDED'
    ELSE 'NORMAL'
  END AS discrepancy_flag

FROM movement_agg m
LEFT JOIN repsly_audited_agg r ON m.account = r.account AND m.brand = r.brand AND m.sku_code = r.sku_code;
