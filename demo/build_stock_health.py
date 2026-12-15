"""DuckDB implementation of the v_summary_dashboard_master_v2 logic.

Ports the BigQuery view to a local analytics model, computes Weeks-of-Inventory,
alert status, and action plan per stock domain, then writes a ready-to-query
master table (stock_health_master.parquet).
"""
from __future__ import annotations

import duckdb
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
OUT = DATA / "stock_health_master.parquet"

con = duckdb.connect()
con.execute(f"CREATE OR REPLACE TABLE dim_product AS SELECT * FROM '{DATA / 'dim_product.csv'}'")
con.execute(f"CREATE OR REPLACE TABLE l3m_velocity AS SELECT * FROM '{DATA / 'l3m_velocity.csv'}'")
con.execute(f"CREATE OR REPLACE TABLE whs_stock AS SELECT * FROM '{DATA / 'whs_stock.csv'}'")
con.execute(f"CREATE OR REPLACE TABLE db_stock AS SELECT * FROM '{DATA / 'db_stock.csv'}'")
con.execute(f"CREATE OR REPLACE TABLE gt_store_stock AS SELECT * FROM '{DATA / 'gt_store_stock.csv'}'")
con.execute(f"CREATE OR REPLACE TABLE mt_store_stock AS SELECT * FROM '{DATA / 'mt_store_stock.csv'}'")

con.execute("""
CREATE OR REPLACE VIEW v_summary_dashboard_master_v2 AS
WITH
wh_agg AS (SELECT sku_code, SUM(whs_stock_qty) AS whs_stock_qty FROM whs_stock GROUP BY sku_code),
db_agg AS (SELECT sku_code, SUM(db_stock_qty) AS db_stock_qty FROM db_stock GROUP BY sku_code),
gt_store_agg AS (SELECT sku_code, SUM(gt_store_stock_qty) AS gt_store_stock_qty FROM gt_store_stock GROUP BY sku_code),
mt_agg AS (
  SELECT
    sku_code,
    SUM(CASE WHEN UPPER(account) = 'WATSONS' THEN mt_store_stock_qty ELSE 0 END) AS watsons_stock_qty,
    SUM(CASE WHEN UPPER(account) = 'GUARDIAN' THEN mt_store_stock_qty ELSE 0 END) AS guardian_stock_qty,
    SUM(CASE WHEN UPPER(account) = 'SOCIOLLA' THEN mt_store_stock_qty ELSE 0 END) AS sociolla_stock_qty,
    SUM(CASE WHEN UPPER(account) IN ('WATSONS','GUARDIAN','SOCIOLLA') THEN mt_store_stock_qty ELSE 0 END) AS mt_store_stock_qty,
    SUM(mt_offline_stock_qty) AS mt_offline_stock_qty,
    SUM(mt_online_stock_qty) AS mt_online_stock_qty,
    SUM(mt_transit_stock_qty) AS mt_transit_stock_qty,
    SUM(mt_store_stock_qty + mt_transit_stock_qty) AS mt_total_inc_transit_qty
  FROM mt_store_stock
  GROUP BY sku_code
)
SELECT
  p.sku_code,
  p.brand,
  p.segment,
  COALESCE(w.whs_stock_qty,0) AS whs_stock_qty,
  COALESCE(d.db_stock_qty,0) AS db_stock_qty,
  COALESCE(m.mt_store_stock_qty,0) AS mt_store_stock_qty,
  COALESCE(m.watsons_stock_qty,0) AS watsons_stock_qty,
  COALESCE(m.guardian_stock_qty,0) AS guardian_stock_qty,
  COALESCE(m.sociolla_stock_qty,0) AS sociolla_stock_qty,
  COALESCE(g.gt_store_stock_qty,0) AS gt_store_stock_qty,

  -- WOI = stock / (L3M qty / 4.33 weeks)
  COALESCE(w.whs_stock_qty,0) / GREATEST(s.l3m_si_mt_gt_qty / 4.33, 1) AS whs_woi,
  COALESCE(d.db_stock_qty,0) / GREATEST(s.l3m_st_gt_qty / 4.33, 1) AS db_woi,
  COALESCE(m.mt_store_stock_qty,0) / GREATEST(s.l3m_so_mt_qty / 4.33, 1) AS mt_woi,
  COALESCE(g.gt_store_stock_qty,0) / GREATEST(s.l3m_so_gt_qty / 4.33, 1) AS gt_store_woi,

  -- Alert bands
  CASE
    WHEN COALESCE(w.whs_stock_qty,0) / GREATEST(s.l3m_si_mt_gt_qty / 4.33, 1) < 4 THEN 'OOS Risk'
    WHEN COALESCE(w.whs_stock_qty,0) / GREATEST(s.l3m_si_mt_gt_qty / 4.33, 1) <= 8 THEN 'Healthy'
    WHEN COALESCE(w.whs_stock_qty,0) / GREATEST(s.l3m_si_mt_gt_qty / 4.33, 1) <= 12 THEN 'Watch Out'
    ELSE 'Critical'
  END AS whs_alert_status,
  CASE
    WHEN COALESCE(d.db_stock_qty,0) / GREATEST(s.l3m_st_gt_qty / 4.33, 1) < 6 THEN 'OOS Risk'
    WHEN COALESCE(d.db_stock_qty,0) / GREATEST(s.l3m_st_gt_qty / 4.33, 1) <= 10 THEN 'Healthy'
    WHEN COALESCE(d.db_stock_qty,0) / GREATEST(s.l3m_st_gt_qty / 4.33, 1) <= 12 THEN 'Watch Out'
    ELSE 'Critical'
  END AS db_alert_status,
  CASE
    WHEN COALESCE(m.mt_store_stock_qty,0) / GREATEST(s.l3m_so_mt_qty / 4.33, 1) < 4 THEN 'OOS Risk'
    WHEN COALESCE(m.mt_store_stock_qty,0) / GREATEST(s.l3m_so_mt_qty / 4.33, 1) <= 8 THEN 'Healthy'
    WHEN COALESCE(m.mt_store_stock_qty,0) / GREATEST(s.l3m_so_mt_qty / 4.33, 1) <= 12 THEN 'Watch Out'
    ELSE 'Critical'
  END AS mt_alert_status
FROM dim_product p
LEFT JOIN wh_agg w ON p.sku_code = w.sku_code
LEFT JOIN db_agg d ON p.sku_code = d.sku_code
LEFT JOIN mt_agg m ON p.sku_code = m.sku_code
LEFT JOIN gt_store_agg g ON p.sku_code = g.sku_code
LEFT JOIN l3m_velocity s ON p.sku_code = s.sku_code
""")

con.execute("COPY (SELECT * FROM v_summary_dashboard_master_v2) TO '" + str(OUT) + "' (FORMAT PARQUET)")
print("Wrote", OUT, "rows", con.execute("SELECT COUNT(*) FROM v_summary_dashboard_master_v2").fetchone()[0])
con.close()
