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
