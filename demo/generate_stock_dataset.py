"""Synthetic stock-movement dataset generator for the local DuckDB demo.

Deterministic (seed=42). Mirrors the four stock domains of the original
BigQuery model: warehouse (WHS), GT distributor (DB), MT store (per account),
GT store, plus L3M sell-in / sell-out velocities. All names are synthetic.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
from pathlib import Path

SEED = 42
OUT = Path(__file__).resolve().parents[1] / "data"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(SEED)

BRANDS = ["Brand A", "Brand B", "Brand C"]
ACCOUNTS = ["Watsons", "Guardian", "Sociolla", "Dan+Dan"]
N_SKU = 40

products = pd.DataFrame({
    "sku_code": [f"SKU-{1000+i}" for i in range(N_SKU)],
    "brand": [BRANDS[i % 3] for i in range(N_SKU)],
    "segment": rng.choice(["Serum", "Toner", "Cleanser", "Moisturizer", "Sunscreen"], N_SKU),
})

# velocity: L3M weekly-ish sell quantities per SKU
l3m = pd.DataFrame({
    "sku_code": products["sku_code"],
    "l3m_si_mt_gt_qty": rng.integers(200, 5000, N_SKU),   # sell-in MT+GT over 3 months
    "l3m_st_gt_qty": rng.integers(150, 4000, N_SKU),     # GT sell-through
    "l3m_so_gt_qty": rng.integers(100, 3500, N_SKU),     # GT store sell-out
    "l3m_so_mt_qty": rng.integers(150, 4500, N_SKU),      # MT store sell-out
    "l3m_so_watsons_qty": rng.integers(50, 1500, N_SKU),
    "l3m_so_guardian_qty": rng.integers(40, 1300, N_SKU),
    "l3m_so_sociolla_qty": rng.integers(45, 1400, N_SKU),
})

# warehouse stock: engineered to hit every alert band
woi_w = rng.choice([2.0, 6.0, 10.0, 16.0], N_SKU, p=[0.2, 0.4, 0.25, 0.15])
whs = pd.DataFrame({
    "sku_code": products["sku_code"],
    "whs_stock_qty": (l3m["l3m_si_mt_gt_qty"].values / 4.33 * woi_w).round().astype(int),
})

# GT distributor stock
woi_d = rng.choice([4.0, 8.0, 11.0, 15.0], N_SKU, p=[0.25, 0.4, 0.2, 0.15])
db = pd.DataFrame({
    "sku_code": products["sku_code"],
    "db_stock_qty": (l3m["l3m_st_gt_qty"].values / 4.33 * woi_d).round().astype(int),
})

# GT store stock
woi_g = rng.choice([3.0, 6.0, 11.0], N_SKU, p=[0.2, 0.55, 0.25])
gt_store = pd.DataFrame({
    "sku_code": products["sku_code"],
    "gt_store_stock_qty": (l3m["l3m_so_gt_qty"].values / 4.33 * woi_g).round().astype(int),
})

# MT store stock per account (long format; offline portion)
rows = []
for _, p in products.iterrows():
    for acc in ACCOUNTS:
        base = rng.integers(50, 900)
        rows.append({
            "sku_code": p["sku_code"], "brand": p["brand"], "account": acc,
            "mt_offline_stock_qty": base,
            "mt_online_stock_qty": int(base * rng.uniform(0.0, 0.4)),
            "mt_transit_stock_qty": int(base * rng.uniform(0.0, 0.25)),
        })
mt = pd.DataFrame(rows)
mt["mt_store_stock_qty"] = mt["mt_offline_stock_qty"]

products.to_csv(OUT / "dim_product.csv", index=False)
l3m.to_csv(OUT / "l3m_velocity.csv", index=False)
whs.to_csv(OUT / "whs_stock.csv", index=False)
db.to_csv(OUT / "db_stock.csv", index=False)
gt_store.to_csv(OUT / "gt_store_stock.csv", index=False)
mt.to_csv(OUT / "mt_store_stock.csv", index=False)
print(f"Wrote 6 tables for {N_SKU} SKUs -> {OUT}")
