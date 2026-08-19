# ðŸš€ Panduan Lengkap Setup BU1 Stock Dashboard di Power BI Desktop

Panduan ini berisi langkah-langkah *end-to-end* untuk membangun **6 Halaman BU1 Stock Dashboard** di Power BI Desktop menggunakan data dari BigQuery View `your-gcp-project-id.reporting`.

---

## 1. Import Theme Dark Luxe di Power BI

1. Buka **Power BI Desktop**.
2. Masuk ke tab menu **View âž” Themes dropdown âž” Browse for themes**.
3. Pilih file [`powerbi_theme_dark.json`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/assets/powerbi_theme_dark.json) yang telah disediakan di folder `assets/`.
4. Tema visual (Canvas Background `#0F172A`, Card Background `#1E293B`, Font Slate) akan otomatis diterapkan ke seluruh halaman report.

---

## 2. Koneksi Data (Power Query M Code)

### Data Source 1: Master Summary View (`v_summary_dashboard_master_v2`)
1. Pilih **Get Data âž” Google BigQuery**.
2. Masuk ke **Advanced Options** atau buka **Power Query Editor âž” Advanced Editor**, lalu tempel kode M berikut:

```powerquery
let
    Source = GoogleBigQuery.Database(),
    #"your-gcp-project-id" = Source{[Name="your-gcp-project-id"]}[Data],
    reporting_Schema = #"your-gcp-project-id"{[Name="reporting",Kind="Schema"]}[Data],
    v_summary_dashboard_master_v2_View = reporting_Schema{[Name="v_summary_dashboard_master_v2",Kind="View"]}[Data]
in
    v_summary_dashboard_master_v2_View
```

### Data Source 2: Historical View (`v_fact_stock_historical`)

```powerquery
let
    Source = GoogleBigQuery.Database(),
    #"your-gcp-project-id" = Source{[Name="your-gcp-project-id"]}[Data],
    reporting_Schema = #"your-gcp-project-id"{[Name="reporting",Kind="Schema"]}[Data],
    v_fact_stock_historical_View = reporting_Schema{[Name="v_fact_stock_historical",Kind="View"]}[Data]
in
    v_fact_stock_historical_View
```

---

## 3. Kumpulan Formula DAX (Measures Script)

Buatlah **Table / Measure Group** baru di Power BI (misalnya dinamai `_Measures`) dan masukkan DAX berikut:

### A. Core Quantity Measures
```dax
WHS Stock Qty = SUM(v_summary_dashboard_master_v2[whs_stock_qty])

MT Store Stock Qty = SUM(v_summary_dashboard_master_v2[mt_store_stock_qty])

MT Transit Stock Qty = SUM(v_summary_dashboard_master_v2[mt_transit_stock_qty])

MT Total Inc Transit Qty = SUM(v_summary_dashboard_master_v2[mt_total_inc_transit_qty])

DB Stock Qty = SUM(v_summary_dashboard_master_v2[db_stock_qty])

GT Store Stock Qty = SUM(v_summary_dashboard_master_v2[gt_store_stock_qty])

Total Combined Store Stock Qty = SUM(v_summary_dashboard_master_v2[total_store_stock_qty])
```

### B. Weeks of Inventory (WOI) DAX Measures
> [!IMPORTANT]
> **Mencegah WOI Bengkak**: Kalkulasi WOI di Power BI **WAJIB** membagi `SUM(Stok)` dengan `(SUM(Sales L3M) / 4.33)` agar aman saat di-aggregate di level Brand maupun Total Nasional.

```dax
WHS_WOI = 
DIVIDE(
    [WHS Stock Qty],
    DIVIDE(SUM(v_summary_dashboard_master_v2[l3m_si_mt_gt_qty]), 4.33),
    0
)

MT_SI_WOI = 
DIVIDE(
    [MT Store Stock Qty],
    DIVIDE(SUM(v_summary_dashboard_master_v2[l3m_si_mt_qty]), 4.33),
    0
)

MT_SO_WOI = 
DIVIDE(
    [MT Store Stock Qty],
    DIVIDE(SUM(v_summary_dashboard_master_v2[l3m_so_mt_qty]), 4.33),
    0
)

DB_WOI = 
DIVIDE(
    [DB Stock Qty],
    DIVIDE(SUM(v_summary_dashboard_master_v2[l3m_st_gt_qty]), 4.33),
    0
)

GT_STORE_WOI = 
DIVIDE(
    [GT Store Stock Qty],
    DIVIDE(SUM(v_summary_dashboard_master_v2[l3m_so_gt_qty]), 4.33),
    0
)

Store_WOI = 
DIVIDE(
    [Total Combined Store Stock Qty],
    DIVIDE(SUM(v_summary_dashboard_master_v2[l3m_so_mt_gt_qty]), 4.33),
    0
)
```

### C. Dynamic Color Measures (Conditional Formatting Heatmap Alert)

Gunakan DAX berikut untuk memberikan pewarnaan otomatis pada latar belakang sel di Power BI Matrix / Table (**Cell elements âž” Background color âž” Field Value âž” pilih Measure ini**):

```dax
WHS_WOI_Color = 
VAR W = [WHS_WOI]
RETURN
SWITCH(
    TRUE(),
    ISBLANK(W) || W = 0, "#1E293B",
    W < 4.0, "#7F1D1D",  -- OOS Risk (Dark Red)
    W <= 8.0, "#064E3B", -- Healthy (Dark Green)
    W <= 12.0, "#78350F",-- Watch Out (Dark Amber)
    "#1E1B4B"             -- Critical / Overstock (Dark Indigo)
)

DB_WOI_Color = 
VAR W = [DB_WOI]
RETURN
SWITCH(
    TRUE(),
    ISBLANK(W) || W = 0, "#1E293B",
    W < 6.0, "#7F1D1D",  -- OOS Risk
    W <= 10.0, "#064E3B",-- Healthy
    W <= 12.0, "#78350F",-- Watch Out
    "#1E1B4B"             -- Critical
)

MT_SO_WOI_Color = 
VAR W = [MT_SO_WOI]
RETURN
SWITCH(
    TRUE(),
    ISBLANK(W) || W = 0, "#1E293B",
    W < 4.0, "#7F1D1D",
    W <= 8.0, "#064E3B",
    W <= 12.0, "#78350F",
    "#1E1B4B"
)

GT_STORE_WOI_Color = 
VAR W = [GT_STORE_WOI]
RETURN
SWITCH(
    TRUE(),
    ISBLANK(W) || W = 0, "#1E293B",
    W < 4.0, "#7F1D1D",
    W <= 8.0, "#064E3B",
    "#1E1B4B"
)
```

---

## 4. Panduan Layout 6 Halaman Dashboard di Power BI

### Page 0: Portal Utama (Home Landing Hub)
- **Ukuran Canvas**: `16:9` (1280 x 720) atau Custom (`1400 x 900 px`).
- **Visual Header**: Card Text `"BU1 CONSOLIDATED STOCK PORTAL"`.
- **4 Interactive Navigation Cards**:
  1. **National Summary Overview**: Button Page Navigation âž” Page 1.
  2. **Brand SKINTIFIC**: Button Page Navigation âž” Page 2. KPI: `[WHS Stock Qty]` (Filter: Brand = SKINTIFIC).
  3. **Brand TIMEPHORIA**: Button Page Navigation âž” Page 3. KPI: `[WHS Stock Qty]` (Filter: Brand = TIMEPHORIA).
  4. **Brand FACERINNA**: Button Page Navigation âž” Page 4. KPI: `[WHS Stock Qty]` (Filter: Brand = FACERINNA).
- **Quick OOS Health Check**: Table Visual (Columns: `sku_code`, `standardize_name`, `WHS_WOI`, Filter Level: `WHS_WOI < 4.0`).

### Page 1: Summary Overview (National Dashboard)
- **Scorecard Header**:
  - `[WHS Stock Qty]`
  - `[MT Store Stock Qty]`
  - `[MT Transit Stock Qty]`
  - `[DB Stock Qty]`
  - `[GT Store Stock Qty]`
  - `[Total Combined Store Stock Qty]`
- **Matrix Visual (Brand Summary)**:
  - **Rows**: `brand`
  - **Values**: `[WHS Stock Qty]`, `[WHS_WOI]`, `[MT Store Stock Qty]`, `[MT_SO_WOI]`, `[DB Stock Qty]`, `[DB_WOI]`, `[GT Store Stock Qty]`, `[GT_STORE_WOI]`, `[Total Combined Store Stock Qty]`, `[Store_WOI]`.
  - **Conditional Formatting**: Background Color untuk `[WHS_WOI]` di-set berdasarkan Field Value `[WHS_WOI_Color]`.

### Page 2 - 4: Brand Deep Dives (SKINTIFIC, TIMEPHORIA, FACERINNA)
- **Slicer Page**: Set Filter `brand` pada Page Level Filters sesuai nama brand.
- **Master SKU Matrix**:
  - **Rows**: `spu_name`, `sku_code`, `standardize_name`
  - **Values**: `[WHS Stock Qty]`, `[WHS_WOI]`, `[MT Store Stock Qty]`, `[MT_SO_WOI]`, `[DB Stock Qty]`, `[DB_WOI]`, `[GT Store Stock Qty]`, `[GT_STORE_WOI]`.
  - **Formatting**: Cell elements âž” Background color Heatmap untuk tiap-tiap kolom WOI.

### Page 5: Stock Historical Trend
- **Line Chart 1**: Total Stock Value Trend over Time (`main_date` vs `Total_Historical_Stock_Value`).
- **Line Chart 2**: Stock Qty Breakdown per Domain (`whs_stock_qty`, `db_stock_qty`, `gt_store_stock_qty`, `mt_stock_qty`).

---

## 5. Ringkasan & Langkah Selanjutnya

Seluruh aset pendukung (Tema JSON & DAX Code) telah siap di folder proyek ini. Anda dapat mengunduh/membuka file `powerbi_theme_dark.json` (di folder `assets/`) langsung dari Power BI Desktop Anda!
