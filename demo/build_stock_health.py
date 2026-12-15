"""DuckDB implementation of the v_summary_dashboard_master_v2 logic.

Ports the BigQuery view to a local analytics model, computes Weeks-of-Inventory,
alert status, and action plan per stock domain, then writes a ready-to-query
master table (stock_health_master.parquet).

Methodology (parity with sql/BU1_Stock_Dashboard_Summary_Master_V2_View.sql):
- L3M quantity = total sell-in/sell-out over the last 3 full calendar months
  (see docs/BU1_Stock_Dashboard_Pipeline_Documentation.md section 4.1).
- Avg weekly velocity = L3M qty / 4.33.
- WOI = stock / weekly velocity. BigQuery SAFE_DIVIDE returns NULL when the
  denominator is 0; DuckDB uses an explicit CASE so fractional velocities are
  never floored (a floor of 1 would understate WOI by up to 10x).
- Zero velocity -> WOI NULL and alert 'No Sales Data' (no demand signal), not
  silently classified as OOS Risk or Critical.
- Missing snapshot -> stock defaults to 0 per BigQuery COALESCE, and the SKU
  gets an explicit 'Missing Snapshot' flag when no stock row exists at all.
"""
from __future__ import annotations

import duckdb
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
OUT = DATA / "stock_health_master.parquet"

WEEKS_PER_MONTH = 4.33

VIEW_SQL = """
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
),
base AS (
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
    COALESCE(s.l3m_si_mt_gt_qty, 0) AS l3m_si_mt_gt_qty,
    COALESCE(s.l3m_st_gt_qty, 0) AS l3m_st_gt_qty,
    COALESCE(s.l3m_so_mt_qty, 0) AS l3m_so_mt_qty,
    COALESCE(s.l3m_so_gt_qty, 0) AS l3m_so_gt_qty,
    -- weekly sales velocity (L3M qty / 4.33 weeks per month)
    COALESCE(s.l3m_si_mt_gt_qty, 0) / 4.33 AS whs_weekly_velocity,
    COALESCE(s.l3m_st_gt_qty, 0) / 4.33 AS db_weekly_velocity,
    COALESCE(s.l3m_so_mt_qty, 0) / 4.33 AS mt_weekly_velocity,
    COALESCE(s.l3m_so_gt_qty, 0) / 4.33 AS gt_store_weekly_velocity,
    -- snapshot presence flags (missing vs zero)
    w.sku_code IS NOT NULL AS has_whs_snapshot,
    d.sku_code IS NOT NULL AS has_db_snapshot,
    m.sku_code IS NOT NULL AS has_mt_snapshot,
    g.sku_code IS NOT NULL AS has_gt_store_snapshot,
    s.sku_code IS NOT NULL AS has_velocity_snapshot
  FROM dim_product p
  LEFT JOIN wh_agg w ON p.sku_code = w.sku_code
  LEFT JOIN db_agg d ON p.sku_code = d.sku_code
  LEFT JOIN mt_agg m ON p.sku_code = m.sku_code
  LEFT JOIN gt_store_agg g ON p.sku_code = g.sku_code
  LEFT JOIN l3m_velocity s ON p.sku_code = s.sku_code
),
woi AS (
  SELECT *,
    -- WOI = stock / weekly velocity; NULL when velocity <= 0 (SAFE_DIVIDE parity)
    CASE WHEN whs_weekly_velocity > 0 AND whs_stock_qty >= 0
         THEN whs_stock_qty / whs_weekly_velocity ELSE NULL END AS whs_woi,
    CASE WHEN db_weekly_velocity > 0 AND db_stock_qty >= 0
         THEN db_stock_qty / db_weekly_velocity ELSE NULL END AS db_woi,
    CASE WHEN mt_weekly_velocity > 0 AND mt_store_stock_qty >= 0
         THEN mt_store_stock_qty / mt_weekly_velocity ELSE NULL END AS mt_woi,
    CASE WHEN gt_store_weekly_velocity > 0 AND gt_store_stock_qty >= 0
         THEN gt_store_stock_qty / gt_store_weekly_velocity ELSE NULL END AS gt_store_woi,
    -- explicit risk flags separate from WOI bands
    CASE WHEN whs_stock_qty < 0 THEN 'Negative Stock'
         WHEN whs_weekly_velocity < 0 THEN 'Negative Demand'
         WHEN NOT has_whs_snapshot THEN 'Missing Snapshot'
         WHEN whs_weekly_velocity = 0 THEN 'No Sales Data'
         WHEN whs_stock_qty = 0 THEN 'Stockout'
         ELSE 'Measured' END AS whs_risk_flag,
    CASE WHEN db_stock_qty < 0 THEN 'Negative Stock'
         WHEN db_weekly_velocity < 0 THEN 'Negative Demand'
         WHEN NOT has_db_snapshot THEN 'Missing Snapshot'
         WHEN db_weekly_velocity = 0 THEN 'No Sales Data'
         WHEN db_stock_qty = 0 THEN 'Stockout'
         ELSE 'Measured' END AS db_risk_flag,
    CASE WHEN mt_store_stock_qty < 0 THEN 'Negative Stock'
         WHEN mt_weekly_velocity < 0 THEN 'Negative Demand'
         WHEN NOT has_mt_snapshot THEN 'Missing Snapshot'
         WHEN mt_weekly_velocity = 0 THEN 'No Sales Data'
         WHEN mt_store_stock_qty = 0 THEN 'Stockout'
         ELSE 'Measured' END AS mt_risk_flag,
    CASE WHEN gt_store_stock_qty < 0 THEN 'Negative Stock'
         WHEN gt_store_weekly_velocity < 0 THEN 'Negative Demand'
         WHEN NOT has_gt_store_snapshot THEN 'Missing Snapshot'
         WHEN gt_store_weekly_velocity = 0 THEN 'No Sales Data'
         WHEN gt_store_stock_qty = 0 THEN 'Stockout'
         ELSE 'Measured' END AS gt_store_risk_flag
  FROM base
)
SELECT
  sku_code, brand, segment,
  whs_stock_qty, db_stock_qty, mt_store_stock_qty,
  watsons_stock_qty, guardian_stock_qty, sociolla_stock_qty, gt_store_stock_qty,
  l3m_si_mt_gt_qty, l3m_st_gt_qty, l3m_so_mt_qty, l3m_so_gt_qty,
  whs_weekly_velocity, db_weekly_velocity, mt_weekly_velocity, gt_store_weekly_velocity,
  whs_woi, db_woi, mt_woi, gt_store_woi,
  whs_risk_flag, db_risk_flag, mt_risk_flag, gt_store_risk_flag,
  has_whs_snapshot, has_db_snapshot, has_mt_snapshot, has_gt_store_snapshot, has_velocity_snapshot,
  -- Alert bands (explicit NULL branch: no demand signal is not OOS/Critical)
  CASE
    WHEN whs_woi IS NULL THEN 'No Sales Data'
    WHEN whs_woi < 4 THEN 'OOS Risk'
    WHEN whs_woi <= 8 THEN 'Healthy'
    WHEN whs_woi <= 12 THEN 'Watch Out'
    ELSE 'Critical'
  END AS whs_alert_status,
  CASE
    WHEN db_woi IS NULL THEN 'No Sales Data'
    WHEN db_woi < 6 THEN 'OOS Risk'
    WHEN db_woi <= 10 THEN 'Healthy'
    WHEN db_woi <= 12 THEN 'Watch Out'
    ELSE 'Critical'
  END AS db_alert_status,
  CASE
    WHEN mt_woi IS NULL THEN 'No Sales Data'
    WHEN mt_woi < 4 THEN 'OOS Risk'
    WHEN mt_woi <= 8 THEN 'Healthy'
    WHEN mt_woi <= 12 THEN 'Watch Out'
    ELSE 'Critical'
  END AS mt_alert_status,
  CASE
    WHEN gt_store_woi IS NULL THEN 'No Sales Data'
    WHEN gt_store_woi < 4 THEN 'OOS Risk'
    WHEN gt_store_woi <= 8 THEN 'Healthy'
    ELSE 'Critical'
  END AS gt_store_alert_status
FROM woi
"""


def build(data_dir: Path = DATA, out: Path | None = OUT) -> duckdb.DuckDBPyConnection:
    """Build the master view from CSV tables in ``data_dir``; write parquet if ``out``."""
    data_dir = Path(data_dir)
    con = duckdb.connect()
    for name in ("dim_product", "l3m_velocity", "whs_stock", "db_stock", "gt_store_stock", "mt_store_stock"):
        con.execute(
            f"CREATE OR REPLACE TABLE {name} AS SELECT * FROM read_csv_auto('{data_dir / (name + '.csv')}', header=true, all_varchar=false)"
        )
        # force numeric for numeric columns (empty CSVs read as all-VARCHAR)
        for col in [r[0] for r in con.execute(f"DESCRIBE {name}").fetchall()]:
            if col.endswith("_qty") or col.startswith("l3m_"):
                con.execute(f"ALTER TABLE {name} ALTER COLUMN {col} SET DATA TYPE DOUBLE")
    con.execute(VIEW_SQL)
    if out:
        con.execute("COPY (SELECT * FROM v_summary_dashboard_master_v2) TO '" + str(out) + "' (FORMAT PARQUET)")
    return con


if __name__ == "__main__":
    c = build()
    print("Wrote", OUT, "rows", c.execute("SELECT COUNT(*) FROM v_summary_dashboard_master_v2").fetchone()[0])
    c.close()
