# Pipeline & Business Logic Documentation: BU1 Stock Dashboard 4-Page

Dokumentasi ini menjelaskan arsitektur data pipeline, skema BigQuery View, aturan transformasi data, serta *business logic* untuk **BU1 Stock Dashboard (4-Page Setup)** yang mencakup 3 brand utama (**SKINTIFIC**, **TIMEPHORIA**, **FACERINNA**) di seluruh domain persediaan (**Warehouse**, **Distributor GT**, **Store GT**, dan **Modern Trade - MT**).

---

## 1. Ringkasan Arsitektur & Alur Data Pipeline

Data diolah dari sumber mentah (BigQuery raw tables & Google Sheets) melalui serangkaian BigQuery View di dataset `reporting`, kemudian disajikan ke Looker Studio yang terdiri dari **6 Halaman Dashboard** (Portal Utama + Summary Overview + Deep Dive per Brand + Historical Trend).

### Diagram Alur Data Visual
Diagram visual Mermaid interaktif tersedia pada file HTML: [bu1_stock_pipeline_architecture.html](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/bu1_stock_pipeline_architecture.html).

---

## 2. Pemetaan Sumber Data (Data Ingestion & Marts)

### 2.1 Domain Stok Warehouse (Gudang Nasional)
* **Sumber Data**: Google Sheets `Stock status-*` (format sheet yang di-update berkala oleh tim Logistik).
* **Tabel Staging**: `fact_stock_warehouse` di-ingest via `IMPORTRANGE`.
* **View Pelaporan**: `v_fact_stock_warehouse_latest` & `v_fact_stock_warehouse_l3m_summary`.

### 2.2 Domain Stok Distributor GT (Grand Total Distributor)
* **Sumber Data**: BigQuery `rsa.stock_analysis` & `rsa.si_st_so_target_data_all`.
* **View Pelaporan**: `v_fact_stock_distributor_gt` (menghitung `l3m_st_qty`, `l3m_st_value`, WOI, dan `sob_pct`).

### 2.3 Domain Stok Store GT (Toko Fisik GT / Direct Store)
* **Sumber Data**: BigQuery Repsly Forms `repsly.repsly_stock_forms_matrix` (mencakup 3.400+ toko GT).
* **Summary Mart**: `fact_stock_store_gt_summary` (ter-partition per tanggal).
* **View Pelaporan**: `v_fact_stock_store_gt_summary_latest`.

### 2.4 Domain Stok Modern Trade (MT Store Stock)
* **Sumber Data**: BigQuery `mt_schema.mt_mart_stock_current_v` (Feed Resmi HQ Watsons, Guardian, Sociolla).
* **View Pelaporan Production**: `v_fact_stock_mt_latest`.

---

## 2.5 Dual-Environment Architecture MT: Production Active vs Staging V2

Untuk menjamin **keamanan 100% pada Dashboard Looker Studio Production** yang sedang digunakan tim bisnis, arsitektur pipeline MT dipisahkan menjadi dua layer terisolasi:

```
[ Looker Studio Production (Active) ] â”€â”€> reads â”€â”€> v_summary_dashboard_master (Original Feed)
                                                      v_fact_stock_mt_latest (Original Feed)

[ Looker Studio Staging / Testing ] â”€â”€â”€> reads â”€â”€> v_summary_dashboard_master_v2 (Solution 1 Roll-Forward)
                                                      v_fact_stock_mt_latest_v2 (Solution 1 Roll-Forward)
                                                      v_fact_stock_mt_reconciled (Engine)
```

### Formulasi Solution 1 (National Chain-Level Roll-Forward Engine di V2)
Untuk mencegah penurunan nilai stok akibat *sampling gap* toko Repsly, Staging V2 menggunakan formulasi **National Chain-Level Roll-Forward**:

$$\text{National MT Offline Stock}(T) = \max\left(0, \text{HQ Baseline}(T_0) + \sum_{t=T_0+1}^{T} \text{National SI}_t - \sum_{t=T_0+1}^{T} \text{National SO}_t\right)$$

* **100% National Store Coverage**: Menjangkau seluruh jaringan toko Watsons, Guardian, Sociolla, Dan+Dan se-Indonesia.
* **Data Freshness 12 Agustus 2026**: Mengeskalasi posisi stok ke tanggal transaksi terbaru (11â€“12 Agustus 2026).
* **Metrik Suplemen Repsly**: Menampilkan `repsly_audited_store_qty` secara berdampingan untuk perbandingan stok fisik toko ter-audit.

---

## 3. Daftar View & Schema BigQuery (`reporting` Dataset)

### Dimension View
* `dim_product`: Master SKU, deskripsi, brand, SRP, SIP, STP.

### Fact â€” BigQuery View (`your-gcp-project-id.reporting`)

| View | Grain | Isi utama |
|---|---|---|
| `v_fact_stock_mt_latest` | account, sku_code, brand | **Production MT Latest**: Snapshot stok MT terintegrasi dari `mt_schema.mt_mart_stock_current_v`. |
| `v_fact_stock_mt_latest_v2` | account, sku_code, brand | **Staging V2 MT Latest**: Snapshot stok MT *up-to-date* (Agustus 2026) berbasis Solution 1 National Roll-Forward. |
| `v_fact_stock_mt_reconciled` | account, sku_code, brand | **Reconciled Engine V2**: Engine rekonsiliasi Solution 1 ($\text{HQ Baseline} + \text{SI} - \text{SO}$). |
| `v_fact_stock_mt_historical` | date, account, brand, sku_code, store/dc, attribute | Log tren historis pergerakan stok MT harian/periodik dari `mt_schema.mt_mart_stock_t`. |
| `v_fact_stock_historical` | main_date, sku_code, brand | Wide-Format Consolidated Historical Stock 4 Domain. |
| `v_fact_sell_in_mt` | calendar_month, week, account, brand, sku_code | Order & outbound qty/value MT. |
| `v_fact_sell_out_mt` | calendar_month, week, account, platform, trader_flag, sku_code | Qty & value sell-out MT (Watsons, Guardian, Sociolla). |
| `v_fact_stock_distributor_gt` | region, distributor_code, brand, sku | Stock qty/value, L3M ST, WOI, `sob_pct`. |
| `v_fact_si_st_so_gt` | calendar_month, brand_of, sku_code | SI/ST/SO GT qty & value rolling 13 bulan. |
| `v_summary_l3m_sku` | sku_code | **Summary utama level SKU**: L3M SI/SO (MT+GT), L3M SO per channel (Watsons/Guardian/Sociolla). |
| `v_summary_dashboard_master` | sku_code | **Production Master View**: Konsolidasi 4 Domain Stok (Warehouse, GT DB, MT Store 3 Channel, GT Store) untuk Production. |
| `v_summary_dashboard_master_v2` | sku_code | **Staging Master View V2**: Konsolidasi 4 Domain Stok dengan Solution 1 MT Roll-Forward Up-to-Date (Agustus 2026). |

---

## 4. Business Logic & Setup 4 Halaman Looker Studio

### 4.1 L3M Average (Last 3 Months, rolling)
Semua metric "L3M" dihitung sebagai **rata-rata 3 bulan kalender penuh terakhir** (bukan termasuk bulan berjalan). Bulan ini otomatis geser setiap kali query di-refresh â€” tidak perlu update manual.

### 4.2 WOI (Weeks of Inventory) & Aturan Alert Thresholds Resmi

Rumus umum: `WOI = Stock Ã· Avg Weekly Sell-Through/Out(L3M)`, di mana `Avg Weekly = Avg Monthly L3M Ã· 4.33`.

Aturan Resmi SKU Position Definition, Status Alert, Kode Warna, dan Action Plan per Domain:

#### A. National / Warehouse Stock
- **WOI < 4.0**: ðŸ”´ `OOS Risk` | Action Plan: *Order to plant*
- **WOI 4.0 - 8.0**: ðŸŸ¢ `Healthy` | Action Plan: *Normal*
- **WOI 8.0 - 12.0**: ðŸŸ  `Watch Out` | Action Plan: *Adjust Next Batch Volume*
- **WOI > 12.0**: ðŸ›‘ `Critical` | Action Plan: *Stop Production*

#### B. GT DB (Distributor GT)
- **WOI < 6.0**: ðŸ”´ `OOS Risk` | Action Plan: *Order PO*
- **WOI 6.0 - 10.0**: ðŸŸ¢ `Healthy` | Action Plan: *Normal*
- **WOI 10.0 - 12.0**: ðŸŸ  `Watch Out` | Action Plan: *Adjust Next Incoming*
- **WOI > 12.0**: ðŸ›‘ `Critical` | Action Plan: *Watchout Sell in, Accelerate ST*

#### C. GT STORE
- **WOI < 4.0**: ðŸ”´ `OOS Risk` | Action Plan: *Order PO*
- **WOI 4.0 - 8.0**: ðŸŸ¢ `Healthy` | Action Plan: *Normal*
- **WOI > 8.0**: ðŸ›‘ `Critical` | Action Plan: *Watchout Sell in, Accelerate SO*

#### D. MT (Modern Trade)
- **WOI < 4.0**: ðŸ”´ `OOS Risk` | Action Plan: *Order PO*
- **WOI 4.0 - 8.0**: ðŸŸ¢ `Healthy` | Action Plan: *Normal*
- **WOI 8.0 - 12.0**: ðŸŸ  `Watch Out` | Action Plan: *Adjust Next Incoming*
- **WOI > 12.0**: ðŸ›‘ `Critical` | Action Plan: *Watchout Sell in, Accelerate SO*

---

## 5. Aset & Lokasi File

| Aset | Lokasi |
|---|---|
| Query Master View Production (Live) | `BU1_Stock_Dashboard_Summary_Master_View.sql` |
| Query MT Latest View Production (Live) | `BU1_Stock_Dashboard_MT_Latest_View.sql` |
| Query Master View V2 (Staging Up-to-Date) | `BU1_Stock_Dashboard_Summary_Master_V2_View.sql` |
| Query MT Latest View V2 (Staging Up-to-Date) | `BU1_Stock_Dashboard_MT_Latest_V2_View.sql` |
| Query MT Reconciled Engine (Solution 1) | `BU1_Stock_Dashboard_MT_Reconciled_View.sql` |
| Query Warehouse L3M View | `BU1_Stock_Dashboard_Warehouse_L3M_View.sql` |
| Query Historical View BigQuery | `BU1_Stock_Dashboard_Historical_View.sql` |
| Plan Technical Pipeline MT Up-to-Date | `mt_stock_pipeline_up_to_date_plan.md` |
| Backup SQL MT Latest (Restore Live) | `backup_BU1_Stock_Dashboard_MT_Latest_View_20260812.sql` |
| Backup SQL Master View (Restore Live) | `backup_BU1_Stock_Dashboard_Summary_Master_View_20260812.sql` |
| Panduan Looker Studio 4-Page Setup | `looker_studio_4_page_setup_guide.md` |
| Diagram Visual Arsitektur HTML | `bu1_stock_pipeline_architecture.html` |

---

## 6. Change Log
* **12 Agustus 2026**: Implementasi Dual-Environment Architecture (Production Active vs Staging V2), penyesuaian simetris 3 Channel MT (Watsons, Guardian, Sociolla) pada Production View (`1.437.179` Pcs), serta integrasi Solusi 1 (National Chain Roll-Forward Engine) pada Staging V2 (`1.416.103` Pcs per 12 Agustus 2026).

