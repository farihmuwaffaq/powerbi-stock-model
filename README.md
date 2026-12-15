# Stock Dashboard — Data Model & Pipeline

The data model and pipeline behind a **stock / inventory health dashboard** built for **Skintific**. It consolidates warehouse stock, distributor (GT) stock, and in-transit quantities across channels (Watsons, Guardian, Sociolla) into governed BigQuery views that power **weeks-of-inventory (WOI)**, **alert status**, and stock-coverage reporting in Power BI / Looker Studio.

> This repository is a **sanitized showcase** of the original internal project. GCP project IDs and document IDs have been replaced with placeholders; only the conceptual documentation and SQL view definitions are included (no Power BI binaries, no raw data).

---

## What's inside

### `sql/` — BigQuery view definitions
Production-grade view SQL that builds the reporting layer on top of raw stock feeds:

- **Summary master views** (`BU1_Stock_Dashboard_Summary_Master_View.sql`, `..._V2_View.sql`) — the core reporting view: aggregates warehouse + distributor + in-transit stock per SKU, joins the standardized product taxonomy (`fact_category_bible`), and computes MT WOI & alert status across the three main channels.
- **Latest / reconciled views** (`..._MT_Latest_View.sql`, `..._MT_Reconciled_View.sql`) — point-in-time and reconciled month-to-date stock.
- **Historical view** (`..._Historical_View.sql`) — time-series snapshot of stock state.
- **Warehouse L3M view** (`..._Warehouse_L3M_View.sql`) — last-3-months warehouse movement.
- **Materialization scheduled query** (`BU1_Stock_Dashboard_Materialization_Scheduled_Query.sql`) — scheduled materialization to keep the dashboard fast.

### `docs/` — pipeline & dashboard documentation
- **Pipeline architecture & state** (`ACTUAL_STOCK_PIPELINE_ARCHITECTURE_AND_STATE.md`) — how raw feeds become the reporting marts, and the reconciliation logic.
- **Dashboard pipeline documentation** (`BU1_Stock_Dashboard_Pipeline_Documentation.md`) — end-to-end data flow.
- **Dashboard setup guides** — Looker Studio (4-page setup, design system & palette) and Power BI setup.
- **Cost optimization & migration plan** (`bigquery_bi_cost_optimization_and_migration_plan.md`) — BigQuery BI cost tuning.

---

## Modeling highlights

- **Channel-symmetric reconciliation** — MT store stock and in-transit quantities are aligned across Watsons / Guardian / Sociolla so WOI & alert status are computed consistently.
- **WOI & alert logic** — weeks-of-inventory per SKU with status thresholds for slow-moving / at-risk stock.
- **Standardized taxonomy** — every SKU maps to a governed category/segment via `fact_category_bible`, so reporting is consistent regardless of source naming.
- **Layered marts** — raw → latest → reconciled → summary, so each layer is independently auditable.

## Tech stack

- **Warehouse:** Google BigQuery (views + scheduled queries)
- **BI:** Power BI and Looker Studio
- **Docs:** Markdown

## Notes

All dataset/project references use the `your-gcp-project-id` placeholder — substitute your own before reuse. This repo is documentation + SQL only; it is shared as a portfolio piece under the [MIT](LICENSE) license.

## Local verification (DuckDB + Streamlit, synthetic data)

The repository is SQL + docs only for the production path. To verify the WOI/alert
logic without GCP, a local port runs the same rules over a deterministic synthetic
dataset (40 SKUs, 3 brands, 4 accounts):

```bash
python demo/generate_stock_dataset.py   # 6 synthetic tables -> data/*.csv
python demo/build_stock_health.py       # DuckDB view -> data/stock_health_master.parquet
python -m pytest demo/test_stock_health.py -q
streamlit run demo/dashboard_app.py     # FM/-styled dashboard
```

Alert bands ported from the BigQuery view:

| Domain | OOS Risk | Healthy | Watch Out | Critical |
|---|---|---|---|---|
| WHS (`whs_woi`) | < 4 | <= 8 | <= 12 | > 12 |
| GT DB (`db_woi`) | < 6 | <= 10 | <= 12 | > 12 |
| MT store (`mt_woi`, 3 core accounts) | < 4 | <= 8 | <= 12 | > 12 |

WOI = stock / (L3M qty / 4.33), matching BigQuery `SAFE_DIVIDE(stock, l3m_qty / 4.33)`.
The DuckDB port uses an explicit `CASE WHEN weekly_velocity > 0 THEN stock / velocity ELSE NULL END`
so fractional velocities are never floored.

Deliberate deviations from the BigQuery CASE (per final QC requirements):

- Zero velocity → WOI `NULL` and alert `No Sales Data` (the BigQuery `ELSE` would
  fall through to `Critical`). Zero demand is separated from missing sales data.
- Negative stock or negative demand → WOI `NULL` and an explicit risk flag
  (`Negative Stock` / `Negative Demand`); the BigQuery view would compute a
  negative WOI and classify it as `OOS Risk`.
- Missing stock snapshot → stock 0 per BigQuery `COALESCE` plus risk flag `Missing Snapshot`.

| File | Role |
|---|---|
| `demo/generate_stock_dataset.py` | Deterministic synthetic stock/velocity data (seed=42) |
| `demo/build_stock_health.py` | DuckDB port of `v_summary_dashboard_master_v2`: WOI, alert bands, risk flags, MT account split |
| `demo/test_stock_health.py` | 16 pytest checks: WOI parity, alert bands, fractional/zero/negative demand, stockout, missing/duplicate snapshot, MT 3-account consistency |
| `demo/dashboard_app.py` | Streamlit dashboard (WOI distribution, alert mix, SKU detail) |
