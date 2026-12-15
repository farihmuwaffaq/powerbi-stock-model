"""Regression tests for the DuckDB stock-health model.

Covers analytical correctness (WOI parity with BigQuery SAFE_DIVIDE) and
edge cases: fractional velocity, zero velocity, zero stock, null sales,
negative stock, negative demand, low demand, overstock, stockout, missing
snapshot, duplicate snapshot rows.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import duckdb
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
MASTER = DATA / "stock_health_master.parquet"
sys.path.insert(0, str(ROOT))

from demo.build_stock_health import build  # noqa: E402


def load():
    con = duckdb.connect()
    con.execute(f"CREATE OR REPLACE TABLE m AS SELECT * FROM '{MASTER}'")
    return con


def _edge_dir(tmp_path: Path, *, whs_stock, l3m_whs, extra_stock_rows=None):
    """Write a minimal one-SKU dataset for edge-case verification."""
    tmp_path.mkdir(parents=True, exist_ok=True)
    pd.DataFrame({"sku_code": ["S1"], "brand": ["B"], "segment": ["Serum"]}).to_csv(tmp_path / "dim_product.csv", index=False)
    pd.DataFrame({
        "sku_code": ["S1"], "l3m_si_mt_gt_qty": [l3m_whs], "l3m_st_gt_qty": [100.0],
        "l3m_so_mt_qty": [100.0], "l3m_so_gt_qty": [100.0],
    }).to_csv(tmp_path / "l3m_velocity.csv", index=False)
    rows = extra_stock_rows if extra_stock_rows is not None else [{"sku_code": "S1", "whs_stock_qty": whs_stock}]
    pd.DataFrame(rows, columns=["sku_code", "whs_stock_qty"]).to_csv(tmp_path / "whs_stock.csv", index=False)
    pd.DataFrame({"sku_code": ["S1"], "db_stock_qty": [100]}).to_csv(tmp_path / "db_stock.csv", index=False)
    pd.DataFrame({"sku_code": ["S1"], "gt_store_stock_qty": [100]}).to_csv(tmp_path / "gt_store_stock.csv", index=False)
    pd.DataFrame([{
        "sku_code": "S1", "brand": "B", "account": "Watsons", "mt_offline_stock_qty": 100,
        "mt_online_stock_qty": 0, "mt_transit_stock_qty": 0, "mt_store_stock_qty": 100,
    }]).to_csv(tmp_path / "mt_store_stock.csv", index=False)
    return tmp_path


def _row(tmp_path: Path):
    con = build(str(tmp_path), out=False)
    return con.execute("SELECT * FROM v_summary_dashboard_master_v2").df().iloc[0]


# --- production dataset checks -------------------------------------------------

def test_woi_matches_alert_bands():
    con = load()
    df = con.execute("""
        SELECT whs_woi, whs_alert_status,
          CASE
            WHEN whs_woi IS NULL THEN 'No Sales Data'
            WHEN whs_woi < 4 THEN 'OOS Risk'
            WHEN whs_woi <= 8 THEN 'Healthy'
            WHEN whs_woi <= 12 THEN 'Watch Out'
            ELSE 'Critical'
          END AS expected
        FROM m
    """).df()
    assert (df["whs_alert_status"] == df["expected"]).all()


def test_woi_parity_formula():
    """WOI == stock / (L3M / 4.33), not stock / GREATEST(velocity, 1)."""
    con = load()
    df = con.execute("SELECT whs_stock_qty, l3m_si_mt_gt_qty, whs_woi, whs_weekly_velocity FROM m").df()
    expected = df["whs_stock_qty"] / (df["l3m_si_mt_gt_qty"] / 4.33)
    assert ((df["whs_woi"] - expected).abs() < 1e-9).all()
    assert ((df["whs_weekly_velocity"] - df["l3m_si_mt_gt_qty"] / 4.33).abs() < 1e-9).all()


def test_mt_channel_consistency():
    con = load()
    df = con.execute("""
        SELECT * FROM m
        WHERE mt_store_stock_qty != watsons_stock_qty + guardian_stock_qty + sociolla_stock_qty
    """).df()
    assert len(df) == 0


def test_no_negative_stock_in_demo():
    con = load()
    neg = con.execute("SELECT COUNT(*) FROM m WHERE whs_stock_qty < 0 OR db_stock_qty < 0 OR mt_store_stock_qty < 0").fetchone()[0]
    assert neg == 0


def test_row_count():
    con = load()
    assert con.execute("SELECT COUNT(*) FROM m").fetchone()[0] == 40


def test_all_demo_rows_measured_and_alert_band_set():
    con = load()
    df = con.execute("SELECT DISTINCT whs_alert_status FROM m").df()["whs_alert_status"].tolist()
    assert set(df) == {"OOS Risk", "Healthy", "Watch Out", "Critical"}
    assert con.execute("SELECT COUNT(*) FROM m WHERE whs_risk_flag != 'Measured'").fetchone()[0] == 0


# --- edge cases on synthetic mini datasets -------------------------------------

def test_fractional_velocity_not_floored(tmp_path):
    # stock=20, L3M=0.5*4.33=2.165 -> weekly velocity 0.5 -> WOI 40 (old floor gave 20)
    row = _row(_edge_dir(tmp_path, whs_stock=20, l3m_whs=0.5 * 4.33))
    assert math.isclose(row["whs_weekly_velocity"], 0.5, rel_tol=1e-9)
    assert math.isclose(row["whs_woi"], 40.0, rel_tol=1e-9)
    assert row["whs_alert_status"] == "Critical"


def test_very_low_velocity_large_woi(tmp_path):
    # stock=20, velocity=0.1 -> WOI 200 (old floor gave 20 -> Watch Out)
    row = _row(_edge_dir(tmp_path, whs_stock=20, l3m_whs=0.1 * 4.33))
    assert math.isclose(row["whs_woi"], 200.0, rel_tol=1e-9)
    assert row["whs_alert_status"] == "Critical"


def test_zero_velocity_is_null_and_no_sales_data(tmp_path):
    row = _row(_edge_dir(tmp_path, whs_stock=20, l3m_whs=0))
    assert pd.isna(row["whs_woi"])
    assert row["whs_alert_status"] == "No Sales Data"
    assert row["whs_risk_flag"] == "No Sales Data"


def test_zero_stock_is_stockout_oos(tmp_path):
    row = _row(_edge_dir(tmp_path, whs_stock=0, l3m_whs=433))
    assert row["whs_woi"] == 0
    assert row["whs_alert_status"] == "OOS Risk"
    assert row["whs_risk_flag"] == "Stockout"


def test_low_demand_healthy_and_overstock_critical(tmp_path):
    low = _row(_edge_dir(tmp_path / "a", whs_stock=2, l3m_whs=4.33))      # 2 weeks -> OOS
    healthy = _row(_edge_dir(tmp_path / "b", whs_stock=6, l3m_whs=4.33))  # 6 weeks
    over = _row(_edge_dir(tmp_path / "c", whs_stock=10, l3m_whs=4.33))    # 10 weeks
    crit = _row(_edge_dir(tmp_path / "d", whs_stock=20, l3m_whs=4.33))    # 20 weeks
    assert low["whs_alert_status"] == "OOS Risk"
    assert healthy["whs_alert_status"] == "Healthy"
    assert over["whs_alert_status"] == "Watch Out"
    assert crit["whs_alert_status"] == "Critical"


def test_negative_stock_is_flagged_not_scored(tmp_path):
    row = _row(_edge_dir(tmp_path, whs_stock=-5, l3m_whs=433))
    assert pd.isna(row["whs_woi"])
    assert row["whs_risk_flag"] == "Negative Stock"


def test_negative_demand_is_flagged_not_scored(tmp_path):
    row = _row(_edge_dir(tmp_path, whs_stock=20, l3m_whs=-433))
    assert pd.isna(row["whs_woi"])
    assert row["whs_risk_flag"] == "Negative Demand"


def test_null_sales_is_missing_velocity_snapshot(tmp_path):
    _edge_dir(tmp_path, whs_stock=20, l3m_whs=433)
    # null L3M value -> treated as 0 velocity -> no sales data (not a fake critical)
    pd.DataFrame({"sku_code": ["S1"], "l3m_si_mt_gt_qty": [None], "l3m_st_gt_qty": [100.0],
                  "l3m_so_mt_qty": [100.0], "l3m_so_gt_qty": [100.0]}).to_csv(tmp_path / "l3m_velocity.csv", index=False)
    row = _row(tmp_path)
    assert pd.isna(row["whs_woi"])
    assert row["whs_risk_flag"] == "No Sales Data"
    assert row["whs_alert_status"] == "No Sales Data"


def test_missing_stock_snapshot_is_flagged(tmp_path):
    row = _row(_edge_dir(tmp_path, whs_stock=None, l3m_whs=433, extra_stock_rows=[]))
    assert row["whs_stock_qty"] == 0
    assert row["whs_risk_flag"] == "Missing Snapshot"
    assert row["whs_alert_status"] == "OOS Risk"


def test_duplicate_snapshot_rows_are_summed(tmp_path):
    rows = [{"sku_code": "S1", "whs_stock_qty": 10}, {"sku_code": "S1", "whs_stock_qty": 15}]
    row = _row(_edge_dir(tmp_path, whs_stock=None, l3m_whs=433, extra_stock_rows=rows))
    assert row["whs_stock_qty"] == 25
    assert math.isclose(row["whs_woi"], 25.0 / 100.0, rel_tol=1e-9)  # 25 / (433/4.33 = 100 weeks)


if __name__ == "__main__":
    import inspect, tempfile
    fns = [(n, f) for n, f in list(globals().items()) if n.startswith("test_")]
    for name, fn in fns:
        if "tmp_path" in inspect.signature(fn).parameters:
            with tempfile.TemporaryDirectory() as td:
                fn(Path(td))
        else:
            fn()
        print("PASS", name)


