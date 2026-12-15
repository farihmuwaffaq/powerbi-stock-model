import duckdb
import pandas as pd
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
MASTER = DATA / "stock_health_master.parquet"


def load():
    con = duckdb.connect()
    con.execute(f"CREATE OR REPLACE TABLE m AS SELECT * FROM '{MASTER}'")
    return con


def test_woi_bands_match_alert():
    con = load()
    df = con.execute("""
        SELECT
          whs_woi, whs_alert_status,
          CASE
            WHEN whs_woi < 4 THEN 'OOS Risk'
            WHEN whs_woi <= 8 THEN 'Healthy'
            WHEN whs_woi <= 12 THEN 'Watch Out'
            ELSE 'Critical'
          END AS expected
        FROM m
    """).df()
    assert (df["whs_alert_status"] == df["expected"]).all()


def test_mt_channel_consistency():
    con = load()
    df = con.execute("""
        SELECT * FROM m
        WHERE mt_store_stock_qty != watsons_stock_qty + guardian_stock_qty + sociolla_stock_qty
    """).df()
    # mt_store_stock_qty is core 3 accounts; check subset is 3-account sum
    assert len(df) == 0


def test_no_negative_stock():
    con = load()
    neg = con.execute("SELECT COUNT(*) FROM m WHERE whs_stock_qty < 0 OR db_stock_qty < 0 OR mt_store_stock_qty < 0").fetchone()[0]
    assert neg == 0


def test_row_count():
    con = load()
    n = con.execute("SELECT COUNT(*) FROM m").fetchone()[0]
    assert n == 40


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("PASS", name)
