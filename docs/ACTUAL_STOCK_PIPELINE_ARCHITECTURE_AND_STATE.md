# Master Dokumentasi Architecture & Keadaan Aktual Stock Pipeline (4 Domain)

Dokumen ini merupakan **Master Single Source of Truth (SSOT)** resmi yang memetakan keadaan aktual (*as-is active state*), arsitektur *data engineering end-to-end*, skema tabel BigQuery, serta *business logic* dari seluruh **4 Domain Persediaan Stok** (**Warehouse**, **Distributor GT**, **Store GT**, dan **Modern Trade - MT**) untuk 3 brand utama: **SKINTIFIC**, **TIMEPHORIA**, dan **FACERINNA**.

---

## 1. Ringkasan Eksekutif & High-Level Architecture

Seluruh data persediaan diolah dari sumber mentah (BigQuery raw tables & Google Sheets) melalui serangkaian BigQuery View & Stored Procedure di dataset `your-gcp-project-id.reporting`, kemudian disajikan ke Looker Studio (4-Page Setup + Overview + Deep-Dive per Brand) dan Power BI (`BU1_Stock_Dashboard.pbip`).

### Diagram End-to-End Visual Architecture

```mermaid
graph TB
  subgraph RAW["1. Raw Data Sources & Upstream Ingestion"]
    R1["Google Sheets:<br/>Stock status-* (Warehouse)"]
    R2["BigQuery RSA:<br/>rsa.stock_analysis & si_st_so_target"]
    R3["BigQuery Repsly Forms:<br/>repsly.repsly_stock_forms_matrix (3.4k+ GT Stores)"]
    R4["BigQuery MT HQ Feed:<br/>mt_schema.mt_mart_stock_current_v"]
    R5["BigQuery Transaction Logs:<br/>mt_schema.si_preatlas_v2_v & so_preatlas_v2_v"]
    R6["Master Bible Taxonomy:<br/>category.fact_category_bible"]
  end

  subgraph BQ_DOMAINS["2. Core Domain Marts & Processing Layers"]
    D1["Domain 1: Warehouse<br/>v_fact_stock_warehouse_latest"]
    D2["Domain 2: Distributor GT<br/>v_fact_stock_distributor_gt"]
    D3["Domain 3: Store GT (100% BQ Native)<br/>sp_reconcile_fact_stock_store_gt_summary<br/>âž” fact_stock_store_gt_summary"]
    D4_PROD["Domain 4A: MT Production Feed<br/>v_fact_stock_mt_latest (1.437.179 Pcs)"]
    D4_STG["Domain 4B: MT Staging V2 Engine<br/>v_fact_stock_mt_reconciled (1.416.103 Pcs)<br/>(Solution 1: HQ Baseline + SI - SO)"]
  end

  subgraph BQ_MASTER["3. Consolidated Master Read Layer (reporting Dataset)"]
    M1["v_summary_dashboard_master<br/>(Production Live Active Feed)"]
    M2["v_summary_dashboard_master_v2<br/>(Staging V2 Up-to-Date Engine)"]
    M3["v_fact_stock_historical<br/>(Wide Consolidated Historical Log)"]
  end

  subgraph CONSUMERS["4. Downstream BI & Analytics Consumers"]
    BI_PROD["Looker Studio Production<br/>(Page 1 Summary + Page 2-4 Brand Pages)"]
    BI_STG["Looker Studio Staging<br/>(V2 Testing Up-to-Date Dashboard)"]
    PBI["Power BI Dashboard<br/>(BU1_Stock_Dashboard.pbip)"]
  end

  R1 --> D1
  R2 --> D2
  R3 --> D3
  R4 --> D4_PROD
  R4 --> D4_STG
  R5 --> D4_STG

  D1 --> M1
  D2 --> M1
  D3 --> M1
  D4_PROD --> M1
  R6 --> M1

  D1 --> M2
  D2 --> M2
  D3 --> M2
  D4_STG --> M2
  R6 --> M2

  M1 --> BI_PROD
  M2 --> BI_STG
  M1 --> PBI
  M2 --> PBI
```

---

## 2. Keadaan Aktual Domain 1: Warehouse Stock (Gudang Nasional)

* **Scope**: Persediaan stok nasional di gudang pusat/nasional.
* **Sumber Data Mentah**: File Google Sheets `Stock status-*` (format sheet resmi yang di-update secara periodik oleh tim Logistik).
* **Alur Staging**: Data di-ingest via `IMPORTRANGE` ke tabel staging `your-gcp-project-id.reporting.fact_stock_warehouse`.
* **View Pelaporan**:
  * `v_fact_stock_warehouse_latest`: Snapshot stok mutakhir per SKU.
  * `v_fact_stock_warehouse_l3m_summary`: Ringkasan rata-rata konsumsi Sell-In 3 bulan terakhir (L3M) untuk perhitungan WOI.

---

## 3. Keadaan Aktual Domain 2: Distributor GT Stock (Distributor Utama)

* **Scope**: Stok fisik yang berada di tangan jaringan Distributor GT (Grand Total Distributor) di seluruh wilayah Indonesia.
* **Sumber Data Mentah**: Tabel BigQuery `your-gcp-project-id.rsa.stock_analysis` dan `your-gcp-project-id.rsa.si_st_so_target_data_all`.
* **View Pelaporan**:
  * `v_fact_stock_distributor_gt`: Mengolah metrik stok distributor per wilayah/region (`total_stock_qty`, `l3m_st_qty`, `l3m_st_value`), serta menghitung **WOI Distributor** dan **Share of Business (`sob_pct`)**.

---

## 4. Keadaan Aktual Domain 3: Store GT Stock (Toko Fisik GT / Direct Store)

* **Scope**: Persediaan stok di tingkat outlet/toko fisik tradisional GT (mencakup **3.400+ toko GT**).
* **Sumber Data Mentah**: BigQuery Repsly Forms `your-gcp-project-id.repsly.repsly_stock_forms_matrix` (Form audit bulanan/mingguan BA GT & MD GT).
* **Status Arsitektur**: **100% BigQuery Native Architecture** (*Completed & Deployed 11 Agustus 2026*).
* **Arsitektur Objek BQ Native**:
  1. `reporting.v_fact_stock_store_gt_latest`: View level toko yang menerapkan *Last Known Visit Fallback* (Lookback <= 60 Hari) & *Outlier Guard*.
  2. `reporting.sp_reconcile_fact_stock_store_gt_summary`: Stored Procedure atomik yang menggantikan peran script lokal Python (`Gabungan.ipynb`) + Apps Script 100% di cloud.
  3. `reporting.fact_stock_store_gt_summary`: Base table fact ter-partition per `as_of_date` (603 SKU aktif).
  4. `reporting.v_fact_stock_store_gt_summary_latest`: View read model SKU summary mutakhir.
* **Status Komponen Legacy**: Workflow lama `Gabungan.ipynb` âž” Google Sheets `1scq9...` âž” Apps Script `GT_Store_to_BigQuery.js` telah resmi **RETIRED / DECOMMISSIONED**.

---

## 5. Keadaan Aktual Domain 4: Modern Trade / MT Stock (Stores & HQ)

* **Scope**: Persediaan stok jaringan Modern Trade (Watsons, Guardian, Sociolla, Dan+Dan, Boots, AEON, dll).
* **Status Arsitektur**: **Dual-Environment Architecture** (*Production Active vs Staging V2 per 12 Agustus 2026*).

### A. Production Environment (Live Active)
* **Sumber Data Feed**: HQ Feed Resmi `mt_schema.mt_mart_stock_current_v`.
* **View Pelaporan**: `reporting.v_fact_stock_mt_latest` (Total Stok Store: **`1.437.179` Pcs**).

### B. Staging Environment V2 (Solution 1 National Chain-Level Roll-Forward Engine)
* **Formulasi Engine**:
  $$\text{National MT Offline Stock}(T) = \max\left(0, \text{HQ Baseline}(T_0) + \sum_{t=T_0+1}^{T} \text{National SI}_t - \sum_{t=T_0+1}^{T} \text{National SO}_t\right)$$
* **View Pelaporan**:
  * Engine Reconciled: `reporting.v_fact_stock_mt_reconciled`
  * Latest Snapshot V2: `reporting.v_fact_stock_mt_latest_v2` (Total Stok Store: **`1.416.103` Pcs per 12 Agustus 2026**).
* **Keunggulan Staging V2**:
  1. **100% National Chain Coverage**: Menjangkau seluruh jaringan toko Watsons, Guardian, Sociolla, Dan+Dan se-Indonesia tanpa *sampling gap*.
  2. **Data Freshness 12 Agustus 2026**: Mengeskalasi posisi stok ke transaksi harian terbaru (*FRESH*).
  3. **Suplemen Repsly**: Menampilkan metrik stok fisik ter-audit Repsly (`repsly_audited_store_qty`) secara berdampingan.

---

## 6. Layer Konsolidasi Master & Dual-Environment Master Views

Data dari ke-4 domain dikonsolidasikan pada layer master view di dataset `reporting`:

### 1. Production Master View (`v_summary_dashboard_master`)
* Menggabungkan Warehouse, Distributor GT, Store GT (Native), dan MT Production Feed.
* Digunakan langsung oleh Looker Studio Production (Halaman 1 s/d 4) & Power BI.

### 2. Staging Master View V2 (`v_summary_dashboard_master_v2`)
* Menggabungkan Warehouse, Distributor GT, Store GT (Native), dan MT Staging V2 Engine (Solution 1 Roll-Forward).
* Digunakan untuk testing dan validasi dashboard *up-to-date*.

### 3. Consolidated Historical Log View (`v_fact_stock_historical`)
* Mengonsolidasikan log tren pergerakan stok historis harian dari 4 domain secara *side-by-side* (*wide format*) beserta delta perubahan kuantitas (`stock_qty_change`) dan nilai rupiah stok (`stock_val_change`).

---

## 7. Katalog Guardrails & Anomaly Prevention Logic (8 Safeguards)

Seluruh pipeline dilengkapi 8 lapis proteksi untuk mengantisipasi data kotor, error input, atau anomali transaksi:

| # | Nama Safeguard | Penerapan SQL & Lokasi | Penjelasan & Manfaat |
|---|---|---|---|
| **1** | **Division by Zero Protection** | `SAFE_DIVIDE(stock_qty, (l3m_so_qty / 4.33))` | Mencegah crash pembagian dengan angka 0 pada perhitungan WOI. Hasil menjadi `NULL` secara aman. |
| **2** | **Negative Stock Guard & Discrepancy Flag** | `GREATEST(0, hq_offline + cum_si - cum_so)` | Mencegah stok minus jika Sell-Out melebihi Sell-In. Menandai row dengan `discrepancy_flag = 'NEGATIVE_GUARDED'`. |
| **3** | **Outlier Range Cap (Repsly Input)** | `WHERE stock_qty >= 0 AND stock_qty <= 100000` | Membuang angka anomali akibat *typo* input manual petugas lapangan di aplikasi Repsly. |
| **4** | **Audit Deduplication Ranking** | `QUALIFY ROW_NUMBER() OVER (PARTITION BY store_code, sku_code ORDER BY stock_as_of_date DESC, CASE WHEN stock_source = 'BA' THEN 1 ELSE 2 END)` | Mencegah stok terhitung ganda (*double counting*) jika 1 toko di-audit lebih dari sekali. Mengutamakan audit BA dibanding MD. |
| **5** | **Recency & Lookback Window Filtering** | `DATE_DIFF(CURRENT_DATE(), stock_as_of_date, DAY) <= 14` (GT Store) & `<= 60` (Store Level Lookback) | Membuang stok toko pasif yang sudah lama tidak dikunjungi agar tidak menjadi "stok hantu". |
| **6** | **Sampling Gap Roll-Forward** | Solution 1 Engine ($\text{HQ Baseline} + \text{SI} - \text{SO}$) | Mencegah penurunan stok buatan pada level nasional akibat sampling auditReply yang terbatas. |
| **7** | **Null Coalescing Fallback** | `COALESCE(whs_stock_qty, 0)` | Mengubah nilai `NULL` menjadi `0` agar perhitungan total stok gabungan (MT + GT Store) tidak terputus. |
| **8** | **Stock Exchange Plan Alert** | `CASE WHEN whs_woi < 4 AND db_woi > 12 THEN 'âš ï¸ REALLOCATE: Recall from GT DB to WHS'` | Otomatis mendeteksi anomali penumpukan stok di distributor saat gudang nasional mengalami risiko *Out of Stock*. |

---

## 8. Inventaris File SQL, Datasets, & BI Connections

### Berkas SQL di Workspace (`sql/`)

| File SQL | Path Relatif | Fungsi & Environment |
|---|---|---|
| Master Production | [`sql/BU1_Stock_Dashboard_Summary_Master_View.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/sql/BU1_Stock_Dashboard_Summary_Master_View.sql) | View `v_summary_dashboard_master` (Production Live Active) |
| Master Staging V2 | [`sql/BU1_Stock_Dashboard_Summary_Master_V2_View.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/sql/BU1_Stock_Dashboard_Summary_Master_V2_View.sql) | View `v_summary_dashboard_master_v2` (Staging V2 Up-to-Date) |
| MT Latest Production | [`sql/BU1_Stock_Dashboard_MT_Latest_View.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/sql/BU1_Stock_Dashboard_MT_Latest_View.sql) | View `v_fact_stock_mt_latest` (Original Feed) |
| MT Latest Staging V2 | [`sql/BU1_Stock_Dashboard_MT_Latest_V2_View.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/sql/BU1_Stock_Dashboard_MT_Latest_V2_View.sql) | View `v_fact_stock_mt_latest_v2` (Solution 1 Engine) |
| MT Reconciled Engine | [`sql/BU1_Stock_Dashboard_MT_Reconciled_View.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/sql/BU1_Stock_Dashboard_MT_Reconciled_View.sql) | Engine Reconciled Solution 1 ($\text{Baseline} + \text{SI} - \text{SO}$) |
| Warehouse L3M View | [`sql/BU1_Stock_Dashboard_Warehouse_L3M_View.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/sql/BU1_Stock_Dashboard_Warehouse_L3M_View.sql) | View `v_fact_stock_warehouse_l3m_summary` |
| Historical Log View | [`sql/BU1_Stock_Dashboard_Historical_View.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/sql/BU1_Stock_Dashboard_Historical_View.sql) | View `v_fact_stock_historical` |
| Materialization Query | [`BU1_Stock_Dashboard_Materialization_Scheduled_Query.sql`](file:///c:/Users/Farih%20Muwaffaq/Documents/Category/Stock%20Documentation/BU1_Stock_Dashboard_Materialization_Scheduled_Query.sql) | Scheduled Query BI Cost Optimization |

---

*Dokumen Master SSOT ini dipelihara dan diperbarui secara berkala sesuai perkembangan arsitektur pipeline persediaan stok.*
