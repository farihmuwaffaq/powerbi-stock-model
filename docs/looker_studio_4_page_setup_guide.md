# ðŸš€ Panduan Setup 6 Halaman Dashboard Stock di Looker Studio

Dokumen ini berisi panduan lengkap tata letak (*layout*), konfigurasi tabel, chart, dan formula *Calculated Field* untuk membangun **6 Halaman Dashboard Stock** (termasuk Portal Utama / Home Page dan Halaman Tren Historis) di Looker Studio.

Sumber Data Utama:
*   Halaman 0 - 4 Production (Live): **`your-gcp-project-id.reporting.v_summary_dashboard_master`**
*   Halaman 0 - 4 Staging V2 (Up-to-Date Testing): **`your-gcp-project-id.reporting.v_summary_dashboard_master_v2`**
*   Halaman 5: **`your-gcp-project-id.reporting.v_fact_stock_historical`** (Untuk analisis tren historis)

---

## ðŸ“ Konfigurasi Ukuran Kanvas (Page Size / Canvas Size)

Atur ukuran kanvas (*Page Size*) masing-masing halaman di Looker Studio secara independen melalui menu **Page âž” Current Page Settings âž” Style** agar seluruh kolom data dapat dibaca tanpa scrollbar horizontal yang mengganggu:

| Halaman | Lebar (*Width*) | Tinggi (*Height*) | Justifikasi Desain |
|---|---|---|---|
| **Page 0: Portal Utama (Home)** | `1400 px` | `900 px` | Rasio 16:9 widescreen bersih untuk dashboard landing page / navigation hub. |
| **Page 1: Summary Overview** | `1400 px` | `1500 px` | Muat 13 kolom metrik, 4 tabel ringkasan vertikal (termasuk Exchange Plan), beserta KPI Scorecard. |
| **Page 2: Brand SKINTIFIC** | `2000 px` | `1500 px` | Mengakomodasi 21 kolom taksonomi & metrik SKU secara mendatar. |
| **Page 3: Brand TIMEPHORIA** | `2000 px` | `1800 px` | Mengakomodasi 21 kolom SKU serta 2 tabel (Tabel SPU Subtotal + Tabel SKU rincian). |
| **Page 4: Brand FACERINNA** | `2000 px` | `1500 px` | Konsisten dengan layout Page 2 (SKINTIFIC). |
| **Page 5: Stock Historical Trend** | `1600 px` | `1500 px` | Mengakomodasi 2 Time-Series Line Chart, tabel detail historis, dan tabel top 5 changes per channel. |

---

## ðŸ“Œ Daftar Formula Calculated Fields di Looker Studio

Sebelum menyusun tabel atau scorecard, pastikan formula **Calculated Field** berikut dibuat pada Data Source (`v_summary_dashboard_master` untuk Production atau `v_summary_dashboard_master_v2` untuk Staging V2) di Looker Studio:

| Nama Calculated Field | Formula di Looker Studio | Keterangan & Tujuan |
|---|---|---|
| **`WHS_WOI`** | `SUM(whs_stock_qty) / (SUM(l3m_si_mt_gt_qty) / 4.33)` | Weeks of Inventory Gudang Nasional |
| **`MT_SI_WOI`** | `SUM(mt_store_stock_qty) / (SUM(l3m_si_mt_qty) / 4.33)` | WOI Sell-In MT |
| **`MT_SO_WOI`** | `SUM(mt_store_stock_qty) / (SUM(l3m_so_mt_qty) / 4.33)` | WOI Sell-Out MT Toko |
| **`DB_WOI`** | `SUM(db_stock_qty) / (SUM(l3m_st_gt_qty) / 4.33)` | WOI Stok Distributor GT |
| **`GT_STORE_WOI`** | `SUM(gt_store_stock_qty) / (SUM(l3m_so_gt_qty) / 4.33)` | WOI Stok Toko GT |
| **`Store_WOI`** | `SUM(total_store_stock_qty) / (SUM(l3m_so_mt_gt_qty) / 4.33)` | WOI Combined Store (MT+GT) |
| **`MT_Transit_Ratio`** | `SUM(mt_transit_stock_qty) / SUM(mt_total_inc_transit_qty)` | % Stok MT dalam Transit |

> [!IMPORTANT]
> **Catatan Troubleshooting Scorecard WOI (Mencegah Angka Bengkak/0.0)**:
> 1. **Mencegah Angka Ratusan Ribu (Misal `645.5k`)**: WOI Scorecard **WAJIB** menggunakan formula Calculated Field di atas (`SUM(Stok) / (SUM(Sales) / 4.33)`). **Jangan pernah** menyambungkan scorecard langsung ke kolom tunggal SKU (misal `watsons_woi`) dengan agregasi `SUM`, karena Looker Studio akan menjumlahkan nilai WOI seluruh 700+ SKU secara total.
> 2. **Mencegah Angka `0.0` saat Membuat Data Source Baru**: Saat membuat Data Source baru (seperti `v_summary_dashboard_master_v2`), Calculated Field di atas harus dibuat ulang melalui menu **Resource âž” Manage added data sources âž” Edit âž” Add Field**.
> 3. **Penyelarasan Filter Brand**: Pastikan filter Brand (e.g., `SKINTIFIC` vs `All Brands`) pada Halaman Staging V2 terpasang identik dengan Halaman Production agar perbandingan scorecard bernilai simetris 1-to-1.


### ðŸ“ˆ Calculated Fields khusus Data Source `v_fact_stock_historical` (Halaman 5)

Buat formula berikut pada Data Source `v_fact_stock_historical` di Looker Studio untuk menghitung agregasi total dan porsi distribusi stok di seluruh supply chain:

| Nama Calculated Field | Formula di Looker Studio | Keterangan |
|---|---|---|
| **`Total_Historical_Stock_Value`** | `IFNULL(whs_stock_val, 0) + IFNULL(db_stock_val, 0) + IFNULL(gt_store_stock_val, 0) + IFNULL(mt_stock_val, 0)` | Menjumlahkan seluruh nilai rupiah stok di 4 domain secara aman (mengabaikan null) |
| **`Total_Historical_Stock_Qty`** | `IFNULL(whs_stock_qty, 0) + IFNULL(db_stock_qty, 0) + IFNULL(gt_store_stock_qty, 0) + IFNULL(mt_stock_qty, 0)` | Menjumlahkan seluruh kuantitas unit stok di 4 domain secara aman (mengabaikan null) |
| **`WHS_Value_Share`** | `IFNULL(whs_stock_val, 0) / (IFNULL(whs_stock_val, 0) + IFNULL(db_stock_val, 0) + IFNULL(gt_store_stock_val, 0) + IFNULL(mt_stock_val, 0))` | % Porsi Nilai Stok di Gudang Nasional (Ubah format metric ke: **Percent**) |
| **`DB_Value_Share`** | `IFNULL(db_stock_val, 0) / (IFNULL(whs_stock_val, 0) + IFNULL(db_stock_val, 0) + IFNULL(gt_store_stock_val, 0) + IFNULL(mt_stock_val, 0))` | % Porsi Nilai Stok di GT Distributor (Ubah format metric ke: **Percent**) |
| **`GT_Store_Value_Share`** | `IFNULL(gt_store_stock_val, 0) / (IFNULL(whs_stock_val, 0) + IFNULL(db_stock_val, 0) + IFNULL(gt_store_stock_val, 0) + IFNULL(mt_stock_val, 0))` | % Porsi Nilai Stok di Toko GT (Ubah format metric ke: **Percent**) |
| **`MT_Store_Value_Share`** | `IFNULL(mt_stock_val, 0) / (IFNULL(whs_stock_val, 0) + IFNULL(db_stock_val, 0) + IFNULL(gt_store_stock_val, 0) + IFNULL(mt_stock_val, 0))` | % Porsi Nilai Stok di Toko MT (Ubah format metric ke: **Percent**) |

---

## ðŸ“„ Halaman 0: Portal Utama (Home Page)

- **Ukuran Kanvas**: `1400 px` (Width) x `900 px` (Height)
- **Visual Style**: Clean, modern, executive landing page portal.

### 1. Title Banner (Header Kiri Atas)
- **Title**: `BU1 CONSOLIDATED STOCK PORTAL` (Font size `32px`, bold, warna Slate 50)
- **Subtitle**: `Single Source of Truth for Warehouse, Modern Trade, and General Trade Inventory` (Font size `14px`, Slate 400)
- **Data Status Card**: Container dengan teks `"BigQuery Data Sync: Live ðŸŸ¢"` untuk konfirmasi status pipeline.

### 2. Grid Navigasi Utama (4 Large Interactive Cards)
Buat 4 container Card (Slate 800, Border Slate 700) yang masing-masing memiliki tombol / teks yang di-link ke halaman terkait di Looker Studio (menggunakan opsi **Page Link**):

#### Card A: ðŸ¢ National Summary Overview
- **Target Link**: Page 1 (Summary Overview)
- **Description**: Konsolidasi stok nasional lintas 4 domain (Gudang, GT DB, GT Store, MT Store) & analisis WOI.
- **Embedded KPI Scorecard**: `SUM(total_store_stock_qty)` (Total Combined Store Stock).
- **Style Accent**: Border gradient Blue-Green.

#### Card B: ðŸ”µ Brand SKINTIFIC Deep Dive
- **Target Link**: Page 2 (Brand SKINTIFIC)
- **Description**: Detail stok per SKU, rincian online/offline, status alert, dan action plan produk SKINTIFIC.
- **Embedded KPI Scorecard**: `SUM(whs_stock_qty)` khusus untuk brand SKINTIFIC (tambahkan Filter: `brand = SKINTIFIC`).
- **Style Accent**: Border biru muda `#0EA5E9`.

#### Card C: ðŸŸ£ Brand TIMEPHORIA Deep Dive
- **Target Link**: Page 3 (Brand TIMEPHORIA)
- **Description**: Analisis SPU (Hierarchy) dengan subtotal, serta monitoring WOI retail dan distributor untuk TIMEPHORIA.
- **Embedded KPI Scorecard**: `SUM(whs_stock_qty)` khusus untuk brand TIMEPHORIA (tambahkan Filter: `brand = TIMEPHORIA`).
- **Style Accent**: Border ungu `#A855F7`.

#### Card D: ðŸŒ¸ Brand FACERINNA Deep Dive
- **Target Link**: Page 4 (Brand FACERINNA)
- **Description**: Pemantauan stok SKU-level, status alert, dan tracking ketersediaan untuk FACERINNA.
- **Embedded KPI Scorecard**: `SUM(whs_stock_qty)` khusus untuk brand FACERINNA (tambahkan Filter: `brand = FACERINNA`).
- **Style Accent**: Border coral-pink `#F43F5E`.

### 3. Quick Health Check Panel (Bawah Kiri)
Tabel mini untuk mendeteksi stok bermasalah secara instan tanpa perlu masuk ke tab deep-dive.
- **Tabel 1: Top 5 SKU OOS Risk (Warehouse)**
  - **Filter**: `WHS_WOI < 4.0` AND `whs_stock_qty > 0`
  - **Dimensions**: `sku_code`, `standardize_name`
  - **Metrics**: `WHS_WOI`
  - **Sorting**: `WHS_WOI` (Ascending)

### 4. Pipeline Metadata & Source Docs (Bawah Rapat Kanan)
Container teks berisi tautan cepat (*quick links*) ke Google Sheets staging/manual untuk admin jika ingin memperbarui data:
- ðŸ“ [PRODUCT DATABASE](https://docs.google.com/spreadsheets/d/YOUR_DOC_OR_SHEET_ID)
- ðŸ“Š [MT Stock Manual Input](https://docs.google.com/spreadsheets/d/YOUR_DOC_OR_SHEET_ID)
- ðŸšš [Warehouse Stock Staging](https://docs.google.com/spreadsheets/d/YOUR_DOC_OR_SHEET_ID)

---

## ðŸ“„ Halaman 1: Summary Overview (National Dashboard)

- **Ukuran Kanvas**: `1400 px` (Width) x `1500 px` (Height)

### 0. Teks & Copywriting Halaman
* **Judul Utama (Title)**: `NATIONAL STOCK SUMMARY & OVERVIEW` (Font size `24px`, bold, warna Slate 50)
* **Sub-judul (Subtitle)**: `Consolidated National Stock Metrics & Inventory Health Analysis (Warehouse, GT, MT)` (Font size `12px`, Slate 400)
* **Catatan/Disclaimer (Help Text)**: `"Informasi: Metrik Weeks of Inventory (WOI) dihitung berdasarkan total stok dibagi rata-rata penjualan mingguan selama 3 bulan terakhir (L3M Average / 4.33). Status OOS Risk/Healthy merujuk pada aturan resmi threshold per domain."` (Font size `10px`, Slate 400, letakkan dekat info tanggal sync).

### 1. Scorecard KPI (Header Atas)
- **WHS Stock**: `SUM(whs_stock_qty)`
- **MT Store Stock (On Hand)**: `SUM(mt_store_stock_qty)`
- **MT Transit Stock**: `SUM(mt_transit_stock_qty)`
- **DB Stock (Distributor)**: `SUM(db_stock_qty)`
- **GT Store Stock**: `SUM(gt_store_stock_qty)`
- **Total Combined Store Stock**: `SUM(total_store_stock_qty)`

---

### 2. Tabel 1: Brand Overview
- **Dimension**: `brand`
- **Metrics (Urutan WHS â†’ MT â†’ DB â†’ DB Store â†’ Store Combined)**:
  1. `SUM(whs_stock_qty)` (WHS Stock)
  2. `WHS_WOI`
  3. `SUM(mt_store_stock_qty)` (MT Store Stock)
  4. `SUM(mt_transit_stock_qty)` (MT Transit)
  5. `SUM(mt_total_inc_transit_qty)` (MT Total Inc Transit)
  6. `MT_SO_WOI`
  7. `SUM(db_stock_qty)` (DB Stock)
  8. `DB_WOI`
  9. `SUM(gt_store_stock_qty)` (GT Store Stock)
  10. `GT_STORE_WOI`
  11. `SUM(total_store_stock_qty)` (Store Stock Combined)
  12. `Store_WOI`

---

### 3. Tabel 2: Segment Overview
- **Dimension**: `segment` (Menggunakan segmen terstandarisasi: `1. BASE MAKEUP`, `2. MAKE UP REMOVER`, `3. FACE`, `4. EYES`, `5. LIPS`, `6. SET`).
- **Metrics**: Gunakan susunan metric persis sama dengan Tabel 1.

---

### 4. Tabel 3: Product Status Overview
- **Dimension**: `product_status` (`Normal`, `NPD`, `Discontinued`).
- **Metrics**: Gunakan susunan metric persis sama dengan Tabel 1.

---

### 5. Tabel 4: SKU Stock Exchange Plan (Reallocation Action List)
Tabel prioritas tinggi ini menyaring SKU yang mengalami kelebihan stok di distributor (DB Critical) sementara stok pusat menipis (WHS OOS Risk) untuk segera dilakukan mutasi/pemindahan stok.
- **Tipe Chart**: **Table**.
- **Dimensions**: `brand`, `sku_code`, `standardize_name`, `whs_alert_status`, `db_alert_status`, `stock_exchange_plan_status` (Label: `Exchange Action Plan`).
- **Metrics**:
  1. `whs_stock_qty` (WHS Stock)
  2. `WHS_WOI`
  3. `db_stock_qty` (Distributor Stock)
  4. `DB_WOI`
- **Filter Chart (Penting)**:
  * Di panel Setup kanan, scroll ke bawah ke bagian **Filter**, klik **Add a Filter** âž” **Create a Filter**.
  * Name: `Filter Stock Exchange Plan`
  * Rule: **`Include` âž” `stock_exchange_plan_status` âž” `Equal to (=)` âž” `âš ï¸ REALLOCATE: Recall from GT DB to WHS`**
  * Klik **Save**.
*Tabel ini sekarang hanya akan menampilkan produk-produk yang memenuhi kriteria kritis tersebut secara otomatis.*

---

## ðŸ“„ Halaman 2: Brand SKINTIFIC (Deep Dive SKU Level)

- **Ukuran Kanvas**: `2000 px` (Width) x `1500 px` (Height)

### 0. Teks & Copywriting Halaman
* **Judul Utama (Title)**: `SKINTIFIC INVENTORY DEEP DIVE` (Font size `24px`, bold, warna Slate 50, aksen garis biru muda `#0EA5E9`)
* **Sub-judul (Subtitle)**: `SKU-Level Stock Breakdown, Warehouse Availability, Modern Trade Details, and Distributor Levels` (Font size `12px`, Slate 400)
* **Legenda Heatmap (Heatmap Legend)**: `ðŸ”´ OOS Risk (< 4.0 Minggu)  |  ðŸŸ¢ Healthy (4.0 - 8.0 Minggu)  |  ðŸŸ  Watch Out (8.0 - 12.0 Minggu)  |  ðŸ›‘ Critical / Overstock (> 12.0 Minggu)` (Font size `10px`, letakkan sebagai sub-header di atas tabel master).

### 1. Filter Controls (Header Atas)
- Filter `brand` = **SKINTIFIC** (Default Page Filter).
- Filter `category`, `segment`, `subsegment`, `product_status`, `variant`, `skin_concern`, `active_ingredient`.
- Search Control: `sku_code` & `description`.

### 2. Master SKU Table SKINTIFIC (Tabel 1-to-1 SKU)
- **Dimensions**: `sku_code`, `description`, `segment`, `subsegment`, `variant`, `skin_concern`, `active_ingredient`, `product_status`.
- **Metrics**: 
  - `whs_stock_qty`, `WHS_WOI`
  - `mt_offline_stock_qty`, `mt_online_stock_qty`, `mt_transit_stock_qty`, `mt_store_stock_qty`, `MT_SO_WOI`
  - **MT Channel Breakdown (Optional)**:
    *   Watsons: `watsons_stock_qty`, `watsons_stock_val`, `l3m_so_watsons_qty`, `watsons_woi`
    *   Guardian: `guardian_stock_qty`, `guardian_stock_val`, `l3m_so_guardian_qty`, `guardian_woi`
    *   Sociolla: `sociolla_stock_qty`, `sociolla_stock_val`, `l3m_so_sociolla_qty`, `sociolla_woi`
  - `db_stock_qty`, `DB_WOI`
  - `gt_store_stock_qty`, `GT_STORE_WOI`
  - `total_store_stock_qty`, `Store_WOI`

---

## ðŸ“„ Halaman 3: Brand TIMEPHORIA (Deep Dive SKU & SPU Level)

- **Ukuran Kanvas**: `2000 px` (Width) x `1800 px` (Height)

### 0. Teks & Copywriting Halaman
* **Judul Utama (Title)**: `TIMEPHORIA PRODUCT FAMILY & SPU ANALYSIS` (Font size `24px`, bold, warna Slate 50, aksen garis ungu `#A855F7`)
* **Sub-judul (Subtitle)**: `SPU Grouping & Subtotaled SKU Analysis with Retail Store vs. Distributor Inventory Levels` (Font size `12px`, Slate 400)
* **Label Section 1 (SPU Table)**: `ðŸ“Š SPU (Product Family) Roll-up View` (Font size `14px`, bold, warna Cosmic Purple `#C084FC`)
* **Label Section 2 (SKU Table)**: `ðŸ“‹ Detailed Variant & SKU Inventory Status` (Font size `14px`, bold, warna Cosmic Purple `#C084FC`)

### 1. Filter Controls (Header Atas)
- Filter `brand` = **TIMEPHORIA** (Default Page Filter).
- Filter `sku_grouping` (Filter SPU, misal: `TCC131XXX`, `TRY141XXX`), `segment`, `subsegment`, `product_status`.

---

### 2. Tabel Khusus Tambahan: TPH BY SPU (Sesuai Spreadsheet `TPH by SPU`)
- **Tipe Chart**: **Pivot Table** atau **Table dengan Subtotal**.
- **Dimensions (Hierarchy)**:
  1. `sku_grouping` (Sebagai kode SPU, misal: `TCC131XXX`, `TRY141XXX`)
  2. `sku_code`
  3. `description`
- **Pengaturan Subtotal**: Aktifkan **Show Subtotals** pada Dimension `sku_grouping`.
- **Metrics (Urutan Sesuai Spreadsheet `TPH by SPU` dengan Konfigurasi Aggregation)**:
  1. `whs_stock_qty` (Warehouse Stock) âž” Aggregation: **`SUM`**
  2. `WHS_WOI` (Calculated Field) âž” Aggregation: **`Auto`** *(otomatis dihitung ulang di tingkat SPU)*
  3. `l3m_si_mt_qty` (L3M SI MT) âž” Aggregation: **`SUM`**
  4. `MT_SI_WOI` (Calculated Field) âž” Aggregation: **`Auto`** *(otomatis dihitung ulang di tingkat SPU)*
  5. `l3m_si_gt_qty` (L3M SI GT) âž” Aggregation: **`SUM`**
  6. `gt_store_stock_qty` (GT Store Stock) âž” Aggregation: **`SUM`**
  7. `l3m_so_gt_qty` (L3M SO GT) âž” Aggregation: **`SUM`**
  8. `l3m_so_mt_gt_qty` (Total L3M Sell Out) âž” Aggregation: **`SUM`**

---

### 3. Master SKU Table TIMEPHORIA
Tabel rinci SKU-level sama seperti pada Halaman SKINTIFIC.

---

## ðŸ“„ Halaman 4: Brand FACERINNA (Deep Dive SKU Level)

- **Ukuran Kanvas**: `2000 px` (Width) x `1500 px` (Height)

### 0. Teks & Copywriting Halaman
* **Judul Utama (Title)**: `FACERINNA VARIANT & STOCK PERFORMANCE` (Font size `24px`, bold, warna Slate 50, aksen garis coral-pink `#F43F5E`)
* **Sub-judul (Subtitle)**: `SKU Performance, Warehouse Stock, Modern Trade Availability, and Weeks of Inventory Metrics` (Font size `12px`, Slate 400)

### 1. Filter Controls (Header Atas)
- Filter `brand` = **FACERINNA** (Default Page Filter).
- Filter `category`, `segment`, `subsegment`, `product_status`.

### 2. Master SKU Table FACERINNA
- **Dimensions**: `sku_code`, `description`, `segment`, `subsegment`, `variant`, `product_status`.
- **Metrics**: Seluruh metric WHS, MT (Offline, Online, Transit), DB, GT Store, dan WOI.

---

## ðŸ“„ Halaman 5: Stock Historical Trend (Consolidated Trend Analysis)

- **Sumber Data (Data Source)**: **`your-gcp-project-id.reporting.v_fact_stock_historical`**
- **Ukuran Kanvas**: `1600 px` (Width) x `1500 px` (Height)

### 0. Teks & Copywriting Halaman
* **Judul Utama (Title)**: `CONSOLIDATED STOCK HISTORICAL TREND` (Font size `24px`, bold, warna Slate 50, aksen garis teal `#14B8A6`)
* **Sub-judul (Subtitle)**: `Historical Stock Quantity and Value Trends across Warehouse, Distributor GT, GT Store, and Modern Trade Store` (Font size `12px`, Slate 400)
* **Keterangan/Note**: `*Catatan: Tanggal rekam data aktual masing-masing domain dapat berbeda (asinkron) karena frekuensi update source data. Detail tanggal per domain tertera pada tabel rincian.*` (Font size `10px`, Slate 400, italic, letakkan di dekat filter tanggal).

### 1. Filter Controls (Header Atas)
- **Date Range Control**: Menggunakan kolom **`main_date`** (Default: 30 hari terakhir).
- **List-box Filter**: `brand` (Bisa pilih multi-brand atau filter per brand tunggal), `category`, `segment`, `sku_grouping` (SPU), `sku_code`.

### 2. Chart 1: Stock Value Historical Trend (Line Chart)
* **Tipe Chart**: **Time Series Chart** (Line Chart).
* **Dimension**: `main_date` (Tipe: `Date`).
* **Metrics**:
  1. `whs_stock_val` (Label: `Warehouse Stock Value`)
  2. `db_stock_val` (Label: `GT DB Stock Value`)
  3. `gt_store_stock_val` (Label: `GT Store Stock Value`)
  4. `mt_stock_val` (Label: `MT Store Stock Value`)
* **Styling**: Tampilkan 4 garis warna berbeda (Teal, Amber, Rose, Blue) untuk membandingkan pergerakan nilai stok masing-masing channel.

### 3. Chart 2: Stock Quantity Historical Trend (Line Chart)
* **Tipe Chart**: **Time Series Chart** (Line Chart).
* **Dimension**: `main_date` (Tipe: `Date`).
* **Metrics**:
  1. `whs_stock_qty` (Label: `Warehouse Qty`)
  2. `db_stock_qty` (Label: `GT DB Qty`)
  3. `gt_store_stock_qty` (Label: `GT Store Qty`)
  4. `mt_stock_qty` (Label: `MT Store Qty`)
* **Styling**: Pola garis putus-putus atau ketebalan sedang untuk membedakan dengan grafik Value.

### 4. Tabel Rincian: Side-by-Side Historical Detail Table
Tabel ini menampilkan log pergerakan persis pada level SKU:
- **Dimensions**:
  1. `main_date` (Urutkan dari yang terbaru / Descending)
  2. `brand`
  3. `sku_code`
  4. `standardize_name`
  5. `whs_as_of_date` (Tanggal rekam Warehouse)
  6. `db_snapshot_date` (Tanggal rekam GT DB)
  7. `gt_store_as_of_date` (Tanggal rekam GT Store)
  8. `mt_as_of_date` (Tanggal rekam MT Store)
- **Metrics**:
  1. `whs_stock_qty` (Warehouse Qty)
  2. `db_stock_qty` (GT DB Qty)
  3. `gt_store_stock_qty` (GT Store Qty)
  4. `mt_stock_qty` (MT Store Qty)
  5. **MT Channel Breakdown (Optional)**: `watsons_stock_qty`, `guardian_stock_qty`, `sociolla_stock_qty`

---

### 5. Tabel Khusus: Dynamic Top 5 Stock Changes per Channel Table
Tabel khusus untuk melihat SKU mana saja yang mengalami kenaikan (increase) atau penurunan (decrease) terbesar pada rentang tanggal yang dipilih untuk masing-masing channel.
- **Tipe Chart**: **Table** (1 tabel terintegrasi dengan interaktivitas pengurutan delta).
- **Dimensions**: `brand`, `sku_code`, `standardize_name`.
- **Metrics (Menggunakan Kolom Delta Riil Database)**:
  1. `whs_stock_qty_change` (Label: `WHS Qty Delta`)
  2. `mt_stock_qty_change` (Label: `MT Qty Delta`)
  3. `db_stock_qty_change` (Label: `GT DB Qty Delta`)
  4. `gt_store_stock_qty_change` (Label: `GT Store Qty Delta`)
  5. `watsons_stock_qty_change` (Label: `Watsons Qty Delta`)
  6. `guardian_stock_qty_change` (Label: `Guardian Qty Delta`)
  7. `sociolla_stock_qty_change` (Label: `Sociolla Qty Delta`)
- **Interaktivitas Pengurutan (Sorting Control)**:
  * Untuk melihat **Top 5 Increase** pada channel tertentu (misal **Watsons**): Klik pada header kolom **`Watsons Qty Delta`** hingga terurut secara **Descending** (simbol `â–¼`).
  * Untuk melihat **Top 5 Decrease** pada channel tersebut: Klik sekali lagi pada header kolom tersebut hingga terurut secara **Ascending** (simbol `â–²`).
  * Lakukan hal yang sama pada kolom metric channel lain (WHS, MT, GT DB, GT Store, Guardian, Sociolla) untuk melihat top 5 increase/decrease masing-masing channel secara instan.
