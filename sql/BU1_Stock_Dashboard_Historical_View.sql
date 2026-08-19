-- ============================================================
-- View: v_fact_stock_historical
-- Deskripsi: Konsolidasi log pergerakan stok historis harian/periodik 
--            dari 4 domain stok (Warehouse, GT Distributor, GT Store, MT Store) 
--            secara side-by-side (wide-format) dengan kolom tanggal per domain
--            serta kolom delta perubahan kuantitas dan nilai stok riil (sortable).
-- Dataset: reporting
-- ============================================================

CREATE OR REPLACE VIEW `your-gcp-project-id.reporting.v_fact_stock_historical` AS
WITH whs_hist AS (
  SELECT 
    as_of_date AS date, 
    sku_code, 
    SUM(stock_qty) AS stock_qty,
    -- Hitung selisih kuantitas dibanding tanggal rekam sebelumnya
    SUM(stock_qty) - LAG(SUM(stock_qty)) OVER (PARTITION BY sku_code ORDER BY as_of_date) AS stock_qty_change
  FROM `your-gcp-project-id.reporting.fact_stock_warehouse`
  GROUP BY date, sku_code
),
db_hist AS (
  SELECT 
    snapshot_date AS date, 
    sku AS sku_code, 
    SUM(current_stock_qty) AS stock_qty,
    -- Hitung selisih kuantitas dibanding tanggal rekam sebelumnya
    SUM(current_stock_qty) - LAG(SUM(current_stock_qty)) OVER (PARTITION BY sku ORDER BY snapshot_date) AS stock_qty_change
  FROM `your-gcp-project-id.reporting.fact_stock_db`
  GROUP BY date, sku_code
),
gt_store_hist AS (
  SELECT 
    as_of_date AS date, 
    sku_code, 
    SUM(stock_qty) AS stock_qty,
    -- Hitung selisih kuantitas dibanding tanggal rekam sebelumnya
    SUM(stock_qty) - LAG(SUM(stock_qty)) OVER (PARTITION BY sku_code ORDER BY as_of_date) AS stock_qty_change
  FROM `your-gcp-project-id.reporting.fact_stock_store_gt_summary`
  GROUP BY date, sku_code
),
mt_hist AS (
  SELECT 
    date, 
    sku_code, 
    SUM(qty) AS stock_qty,
    -- Hitung selisih kuantitas dibanding tanggal rekam sebelumnya
    SUM(qty) - LAG(SUM(qty)) OVER (PARTITION BY sku_code ORDER BY date) AS stock_qty_change,

    -- Watsons Historical Stock
    SUM(CASE WHEN TRIM(UPPER(account)) = 'WATSONS' THEN qty ELSE 0 END) AS watsons_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) = 'WATSONS' THEN qty ELSE 0 END) - 
      LAG(SUM(CASE WHEN TRIM(UPPER(account)) = 'WATSONS' THEN qty ELSE 0 END)) OVER (PARTITION BY sku_code ORDER BY date) AS watsons_stock_qty_change,

    -- Guardian Historical Stock
    SUM(CASE WHEN TRIM(UPPER(account)) = 'GUARDIAN' THEN qty ELSE 0 END) AS guardian_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) = 'GUARDIAN' THEN qty ELSE 0 END) - 
      LAG(SUM(CASE WHEN TRIM(UPPER(account)) = 'GUARDIAN' THEN qty ELSE 0 END)) OVER (PARTITION BY sku_code ORDER BY date) AS guardian_stock_qty_change,

    -- Sociolla Historical Stock
    SUM(CASE WHEN TRIM(UPPER(account)) = 'SOCIOLLA' THEN qty ELSE 0 END) AS sociolla_stock_qty,
    SUM(CASE WHEN TRIM(UPPER(account)) = 'SOCIOLLA' THEN qty ELSE 0 END) - 
      LAG(SUM(CASE WHEN TRIM(UPPER(account)) = 'SOCIOLLA' THEN qty ELSE 0 END)) OVER (PARTITION BY sku_code ORDER BY date) AS sociolla_stock_qty_change
  FROM `your-gcp-project-id.mt_schema.mt_mart_stock_t`
  GROUP BY date, sku_code
),
coalesced_keys AS (
  SELECT date, sku_code FROM whs_hist
  UNION DISTINCT SELECT date, sku_code FROM db_hist
  UNION DISTINCT SELECT date, sku_code FROM gt_store_hist
  UNION DISTINCT SELECT date, sku_code FROM mt_hist
)
SELECT
  -- Main Keys
  k.date AS main_date,
  p.brand AS brand,
  k.sku_code,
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

  -- 1. Warehouse Stock (Qty, Change, Date, Val, Val Change)
  w.stock_qty AS whs_stock_qty,
  w.stock_qty_change AS whs_stock_qty_change,
  w.date AS whs_as_of_date,
  (COALESCE(w.stock_qty, 0) * COALESCE(p.srp, 0)) AS whs_stock_val,
  (COALESCE(w.stock_qty_change, 0) * COALESCE(p.srp, 0)) AS whs_stock_val_change,

  -- 2. GT Distributor Stock (Qty, Change, Date, Val, Val Change)
  d.stock_qty AS db_stock_qty,
  d.stock_qty_change AS db_stock_qty_change,
  d.date AS db_snapshot_date,
  (COALESCE(d.stock_qty, 0) * COALESCE(p.srp, 0)) AS db_stock_val,
  (COALESCE(d.stock_qty_change, 0) * COALESCE(p.srp, 0)) AS db_stock_val_change,

  -- 3. GT Store Stock (Qty, Change, Date, Val, Val Change)
  g.stock_qty AS gt_store_stock_qty,
  g.stock_qty_change AS gt_store_stock_qty_change,
  g.date AS gt_store_as_of_date,
  (COALESCE(g.stock_qty, 0) * COALESCE(p.srp, 0)) AS gt_store_stock_val,
  (COALESCE(g.stock_qty_change, 0) * COALESCE(p.srp, 0)) AS gt_store_stock_val_change,

  -- 4. MT Store Stock (Qty, Change, Date, Val, Val Change)
  m.stock_qty AS mt_stock_qty,
  m.stock_qty_change AS mt_stock_qty_change,
  m.date AS mt_as_of_date,
  (COALESCE(m.stock_qty, 0) * COALESCE(p.srp, 0)) AS mt_stock_val,
  (COALESCE(m.stock_qty_change, 0) * COALESCE(p.srp, 0)) AS mt_stock_val_change,

  -- 4a. Watsons Channel Historical Stock (Qty, Change, Val, Val Change)
  m.watsons_stock_qty AS watsons_stock_qty,
  m.watsons_stock_qty_change AS watsons_stock_qty_change,
  (COALESCE(m.watsons_stock_qty, 0) * COALESCE(p.srp, 0)) AS watsons_stock_val,
  (COALESCE(m.watsons_stock_qty_change, 0) * COALESCE(p.srp, 0)) AS watsons_stock_val_change,

  -- 4b. Guardian Channel Historical Stock (Qty, Change, Val, Val Change)
  m.guardian_stock_qty AS guardian_stock_qty,
  m.guardian_stock_qty_change AS guardian_stock_qty_change,
  (COALESCE(m.guardian_stock_qty, 0) * COALESCE(p.srp, 0)) AS guardian_stock_val,
  (COALESCE(m.guardian_stock_qty_change, 0) * COALESCE(p.srp, 0)) AS guardian_stock_val_change,

  -- 4c. Sociolla Channel Historical Stock (Qty, Change, Val, Val Change)
  m.sociolla_stock_qty AS sociolla_stock_qty,
  m.sociolla_stock_qty_change AS sociolla_stock_qty_change,
  (COALESCE(m.sociolla_stock_qty, 0) * COALESCE(p.srp, 0)) AS sociolla_stock_val,
  (COALESCE(m.sociolla_stock_qty_change, 0) * COALESCE(p.srp, 0)) AS sociolla_stock_val_change

FROM coalesced_keys k
INNER JOIN `your-gcp-project-id.reporting.dim_product` p ON k.sku_code = p.sku_code
LEFT JOIN `your-gcp-project-id.category.fact_category_bible` cb
  ON UPPER(p.sku_code) = UPPER(cb.sku_code)
LEFT JOIN whs_hist w ON k.sku_code = w.sku_code AND k.date = w.date
LEFT JOIN db_hist d ON k.sku_code = d.sku_code AND k.date = d.date
LEFT JOIN gt_store_hist g ON k.sku_code = g.sku_code AND k.date = g.date
LEFT JOIN mt_hist m ON k.sku_code = m.sku_code AND k.date = m.date;
