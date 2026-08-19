# Blueprint Visual — BU1 Stock Dashboard (Power BI)

Blueprint authoring visual untuk 7 halaman dashboard. Semua nama field/measure persis seperti di model.

**Canvas size:** 1400×1500 (Page 0–4), 1600×1500 (Page 5).

**Cara set posisi:** klik visual → Format pane → tab **General** → **Properties** → isi **Position** (Horizontal=X, Vertical=Y) dan **Size** (Width, Height) dalam pixel. Aktifkan View → Gridlines + Snap to grid.

---

## Aturan Pakai Measure

| Halaman | Measure yang dipakai |
|---|---|
| Page 1 (Production) | Semua suffix **`(Prod)`** |
| Page 1-V2 (Staging V2) | **Tanpa suffix** (measure default mengacu `v_summary_dashboard_master_v2`) |
| Page 2–4 (Brand deep dive) | Pilih satu set, jangan campur. Rekomendasi: tanpa suffix (v2, lebih up-to-date) |
| Page 5 (Historical) | `* Value Share %` + kolom langsung `v_fact_stock_historical` |

## Conditional Formatting WOI (semua matrix)

1. Klik matrix → Format pane → **Cell elements** → pilih series (misal `WHS_WOI`) → aktifkan **Background color** → fx.
2. Format style: **Field value** → pilih measure warna yang sesuai → OK.

Pasangan series → measure warna:

| Series | Staging V2 | Production |
|---|---|---|
| WHS_WOI | `WHS_WOI_Color` | `WHS_WOI_Color (Prod)` |
| MT_SO_WOI | `MT_SO_WOI_Color` | `MT_SO_WOI_Color (Prod)` |
| DB_WOI | `DB_WOI_Color` | `DB_WOI_Color (Prod)` |
| GT_STORE_WOI | `GT_STORE_WOI_Color` | `GT_STORE_WOI_Color (Prod)` |

Skala warna (dari DAX): 🔴 < 4 minggu (OOS Risk), 🟢 4–8 (Healthy), 🟠 8–12 (Watch Out), 🛑 > 12 (Critical/overstock), abu gelap = blank/0.

---

## PAGE 0 — Portal Utama (Home)

| # | Visual | X,Y,W,H | Isi |
|---|---|---|---|
| 1 | Text box | 40,30,1320,80 | Judul "BU1 STOCK DASHBOARD" + subjudul "Executive Landing Hub". Warna `#F8FAFC` |
| 2 | Text box kecil | 40,130,400,40 | "🟢 BigQuery Live Sync" |
| 3 | Button (Page navigation) | 40,220,630,140 | "National Summary →" → target **Page 1** |
| 4 | Button (Page navigation) | 730,220,630,140 | "SKINTIFIC →" → target **Page 2** |
| 5 | Button (Page navigation) | 40,400,630,140 | "TIMEPHORIA →" → target **Page 3** |
| 6 | Button (Page navigation) | 730,400,630,140 | "FACERINNA →" → target **Page 4** |
| 7 | Table "Top 5 SKU OOS Risk Gudang" | 40,580,1320,280 | Kolom: `sku_code`, `standardize_name`, `brand`, `whs_stock_qty`, measure `WHS_WOI`. Filter visual: Top N = 5 by `WHS_WOI` ascending (paling sedikit minggu stok = paling berisiko) |
| 8 | Text box footer | 40,875,1320,20 | Link dokumen rujukan & Google Sheets staging |

## PAGE 1 — Summary Overview (Production)

Sumber: `v_summary_dashboard_master`. Semua measure suffix **(Prod)**.

| # | Visual | X,Y,W,H | Isi |
|---|---|---|---|
| 1 | Text box | 40,20,900,60 | "Summary Overview — Production (Live)" |
| 2 | Text box label | 1000,20,360,60 | "Environment: PRODUCTION" |
| 3–8 | 6 Card KPI | grid 2×3, tiap ±430×150, mulai y=100 | `WHS Stock Qty (Prod)`, `MT Store Stock Qty (Prod)`, `MT Transit Stock Qty (Prod)`, `DB Stock Qty (Prod)`, `GT Store Stock Qty (Prod)`, `Total Combined Store Stock Qty (Prod)` |
| 9 | Table konsolidasi per brand | 40,450,1320,600 | Kolom: `brand` + 6 measure qty (Prod) + `WHS_WOI (Prod)`, `Store_WOI (Prod)`. Conditional formatting background via measure warna (Prod) |
| 10 | Matrix SKU detail (opsional) | 40,1080,1320,400 | Rows: `brand` → `spu_name` → `sku_code`. Values: 6 measure qty (Prod) + `WHS_WOI (Prod)`, `MT_SO_WOI (Prod)`, `DB_WOI (Prod)`, `GT_STORE_WOI (Prod)` + conditional formatting |

## PAGE 1-V2 — Summary Overview (Staging V2)

Copy Page 1, ganti semua measure ke versi **tanpa suffix**. Judul: "Summary Overview — Staging V2 (per 12 Agu 2026, MT Roll-Forward)".

## PAGE 2 — Brand SKINTIFIC Deep Dive

| # | Visual | Isi |
|---|---|---|
| 1 | Text box | "SKINTIFIC — Deep Dive" |
| 2 | Slicer | `category` |
| 3 | Slicer | `sub_category` |
| 4 | 4 Card | `WHS Stock Qty`, `Total Combined Store Stock Qty`, `WHS_WOI`, `Store_WOI` |
| 5 | Matrix utama | Rows: `spu_name` → `standardize_name` → `sku_code`. Values: 6 measure qty + `WHS_WOI`, `MT_SO_WOI`, `DB_WOI`, `GT_STORE_WOI` + conditional formatting per WOI |
| 6 | Filter "Filters on this page" | `brand` = SKINTIFIC |

## PAGE 3 — Brand TIMEPHORIA Deep Dive

Copy Page 2. Ubah: page filter `brand` = TIMEPHORIA; matrix rows cukup `spu_name` → `sku_code` (subtotal SPU otomatis dari matrix); judul "TIMEPHORIA — Deep Dive".

## PAGE 4 — Brand FACERINNA Deep Dive

Copy Page 2. Ubah: page filter `brand` = FACERINNA; judul "FACERINNA — Deep Dive". Tambahan card `GT Store Stock Qty` untuk tracking ketersediaan stok.

## PAGE 5 — Stock Historical Trend

Sumber: `v_fact_stock_historical`.

| # | Visual | Isi |
|---|---|---|
| 1 | Text box | "Stock Historical Trend" |
| 2 | Slicer | `main_date` (between) |
| 3 | Slicer | `brand` |
| 4 | Line chart | X: `main_date`. Y: `whs_stock_val`, `db_stock_val`, `gt_store_stock_val`, `mt_stock_val`. Judul "Tren Nilai Stok per Domain (Rp)" |
| 5 | 100% Stacked column chart | X: `main_date`. Values: `WHS Value Share %`, `DB Value Share %`, `GT Store Value Share %`, `MT Value Share %`. Judul "Porsi Nilai Stok (% Value Share)" |
| 6 | Card | `Total Historical Stock Value` |
| 7 | Line chart qty (opsional) | X: `main_date`. Y: `whs_stock_qty`, `db_stock_qty`, `gt_store_stock_qty`, `mt_stock_qty` |

---

## Catatan Teknis

- Filter Top 5 OOS (Page 0): Filters pane pada visual → `WHS_WOI` → **Top N** → 5 → by value `WHS_WOI` (ascending).
- Measure `(Prod)` dan `* Value Share %` ditambahkan 13 Agu 2026 — kalau belum muncul di panel Data, tutup-buka ulang project.
- Button page navigation: Insert → Buttons → Blank → Format → Action = Page navigation → pilih target halaman.
- Backup project tersedia di `backup_pbip_20260813\` dan `backup_pbip_pre_tmdl\`.
