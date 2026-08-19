# 🎨 Looker Studio Visual Design System & Color Palette Guide

Panduan ini berisi aturan desain visual, palet warna (*color palette*), aturan *conditional formatting*, serta tata letak komponen UI untuk membangun **6 Halaman Dashboard Stock** (termasuk Portal Utama / Home Page dan Halaman Tren Historis) yang bernilai estetika tinggi, modern, dan mudah dibaca di Looker Studio.

---

## 🌗 1. Core Theme & Design Tokens

### A. Dark Mode / Modern Executive Luxe (Rekomendasi Utama)
Desain berlatar gelap memberikan kesan premium, kontras tinggi, dan nyaman dipandang mata untuk monitoring harian.

| Elemen UI | Kode Warna HEX | Contoh Penggunaan |
|---|---|---|
| **Canvas Background** | `#0F172A` *(Slate 900)* | Background utama seluruh halaman Looker Studio |
| **Card / Component Container** | `#1E293B` *(Slate 800)* | Background tabel, scorecards, dan container chart |
| **Card Border / Divider** | `#334155` *(Slate 700)* | Garis tepi (*border*) dengan corner radius `8px` |
| **Primary Text** | `#F8FAFC` *(Slate 50)* | Judul, angka KPI utama, nama SKU |
| **Secondary / Muted Text** | `#94A3B8` *(Slate 400)* | Label sub-header, unit satuan, keterangan |
| **Hover / Active State** | `#3B82F6` *(Blue 500)* | Highlighting baris tabel atau tombol filter |

---

## 🎨 2. Palette Warna per Brand & Domain Stok

### A. Palet Warna Resmi per Brand (Brand Accent Colors)
Gunakan warna aksen ini pada header halaman, chart pembanding brand, dan penanda tab di Looker Studio:

```
SKINTIFIC  : #0EA5E9 ➔ #38BDF8  (Ocean Sky Blue)
TIMEPHORIA : #A855F7 ➔ #C084FC  (Cosmic Orchid Purple)
FACERINNA  : #F43F5E ➔ #FB7185  (Blush Coral Rose)
```

| Brand | Color Primary | Color Secondary | Dark Fill | Contoh Penggunaan |
|---|---|---|---|---|
| 🔵 **SKINTIFIC** | `#0EA5E9` | `#38BDF8` | `#0C4A6E` | Page 2 Header, Bar Chart SKINTIFIC, Highlight SKU |
| 🟣 **TIMEPHORIA** | `#A855F7` | `#C084FC` | `#581C87` | Page 3 Header, SPU Table Highlight, Bar Chart TPH |
| 🌸 **FACERINNA** | `#F43F5E` | `#FB7185` | `#881337` | Page 4 Header, Bar Chart FR, Highlight SKU |

---

### B. Palet Warna per Domain Stok (Stock Domain Color Coding)
Di seluruh halaman dashboard, konsistenkan warna kolom/chart stok berdasarkan domainnya:

| Domain Stok | Kode HEX | Icon / Label | Makna Domain |
|---|---|---|---|
| **Warehouse Stock** | `#3B82F6` *(Royal Blue)* | 🏢 **WHS** | Stok Gudang Nasional |
| **MT Store Stock (On Hand)** | `#10B981` *(Emerald Green)* | 🏪 **MT Store** | Stok Toko MT (Offline + Online) |
| **MT Transit Stock** | `#F59E0B` *(Amber Gold)* | 🚚 **MT Transit** | Stok MT dalam perjalanan |
| **DB Stock (Distributor GT)** | `#8B5CF6` *(Violet Purple)* | 🏭 **DB Stock** | Stok Distributor General Trade |
| **GT Store Stock** | `#EC4899` *(Pink Rose)* | 🛍️ **GT Store** | Stok Toko General Trade |

---

## 🚨 3. Aturan Conditional Formatting (WOI Heatmap Alert per Domain)

Karena setiap domain stok memiliki ambang batas (*threshold*) dan implikasi bisnis yang berbeda, terapkan aturan pewarnaan otomatis (*Conditional Formatting*) di Looker Studio secara terpisah untuk masing-masing metrik WOI:

### A. Principal / Warehouse WOI (`WHS_WOI`)
*Terapkan pada kolom `WHS_WOI` di halaman Summary dan Master SKU.*

| Status / Alert | Ambang Batas (WOI) | Background Color HEX | Text Color HEX | Tindakan Bisnis |
|---|---|---|---|---|
| 🔴 **OOS Risk** | `WOI < 4.0` | `#7F1D1D` *(Dark Red)* | `#FCA5A5` | Order ke Pabrik (Order to Plant) |
| 🟢 **Healthy** | `WOI 4.0 - 8.0` | `#064E3B` *(Dark Green)* | `#6EE7B7` | Kondisi Normal |
| 🟠 **Watch Out** | `WOI 8.0 - 12.0` | `#78350F` *(Dark Amber)* | `#FDE68A` | Sesuaikan Volume Batch Berikutnya |
| 🛑 **Critical (Overstock)** | `WOI > 12.0` | `#1E1B4B` *(Dark Indigo)* | `#A5B4FC` | Hentikan Produksi |

### B. GT Distributor WOI (`DB_WOI`)
*Terapkan pada kolom `DB_WOI` di halaman Summary dan Master SKU.*

| Status / Alert | Ambang Batas (WOI) | Background Color HEX | Text Color HEX | Tindakan Bisnis |
|---|---|---|---|---|
| 🔴 **OOS Risk** | `WOI < 6.0` | `#7F1D1D` *(Dark Red)* | `#FCA5A5` | Buat Purchase Order (Order PO) |
| 🟢 **Healthy** | `WOI 6.0 - 10.0` | `#064E3B` *(Dark Green)* | `#6EE7B7` | Kondisi Normal |
| 🟠 **Watch Out** | `WOI 10.0 - 12.0` | `#78350F` *(Dark Amber)* | `#FDE68A` | Sesuaikan Barang Masuk Berikutnya |
| 🛑 **Critical (Overstock)** | `WOI > 12.0` | `#1E1B4B` *(Dark Indigo)* | `#A5B4FC` | Pantau Sell-In, Akselerasi Sell-Through |

### C. GT Store WOI (`GT_STORE_WOI`)
*Terapkan pada kolom `GT_STORE_WOI` di halaman Summary dan Master SKU.*

| Status / Alert | Ambang Batas (WOI) | Background Color HEX | Text Color HEX | Tindakan Bisnis |
|---|---|---|---|---|
| 🔴 **OOS Risk** | `WOI < 4.0` | `#7F1D1D` *(Dark Red)* | `#FCA5A5` | Buat Purchase Order (Order PO) |
| 🟢 **Healthy** | `WOI 4.0 - 8.0` | `#064E3B` *(Dark Green)* | `#6EE7B7` | Kondisi Normal |
| 🛑 **Critical (Overstock)** | `WOI > 8.0` | `#1E1B4B` *(Dark Indigo)* | `#A5B4FC` | Pantau Sell-In, Akselerasi Sell-Out |

### D. MT Store WOI (`MT_SO_WOI` & `MT_SI_WOI` serta WOI Channel Watsons/Guardian/Sociolla)
*Terapkan pada kolom `MT_SO_WOI`, `MT_SI_WOI`, `watsons_woi`, `guardian_woi`, dan `sociolla_woi` di halaman Summary dan Master SKU.*

| Status / Alert | Ambang Batas (WOI) | Background Color HEX | Text Color HEX | Tindakan Bisnis |
|---|---|---|---|---|
| 🔴 **OOS Risk** | `WOI < 4.0` | `#7F1D1D` *(Dark Red)* | `#FCA5A5` | Buat Purchase Order (Order PO) |
| 🟢 **Healthy** | `WOI 4.0 - 8.0` | `#064E3B` *(Dark Green)* | `#6EE7B7` | Kondisi Normal |
| 🟠 **Watch Out** | `WOI 8.0 - 12.0` | `#78350F` *(Dark Amber)* | `#FDE68A` | Sesuaikan Barang Masuk Berikutnya |
| 🛑 **Critical (Overstock)** | `WOI > 12.0` | `#1E1B4B` *(Dark Indigo)* | `#A5B4FC` | Pantau Sell-In, Akselerasi Sell-Out |

---

## 📄 4. Detail Visual per Halaman Dashboard

---

### 📄 Page 0: Portal Utama (Home Page)
- **Ukuran Kanvas**: `1400 px` (Width) x `900 px` (Height)
- **Warna Background**: `#0F172A` *(Slate 900)*
- **Visual Style**: Minimalist Executive Portal.
- **Teks & Copywriting Halaman**:
  * **Judul Utama**: `BU1 CONSOLIDATED STOCK PORTAL` (Font size `32px`, bold, warna `#F8FAFC`)
  * **Sub-judul**: `Single Source of Truth for Warehouse, Modern Trade, and General Trade Inventory` (Font size `14px`, warna `#94A3B8`)
  * **Sync Status**: `BigQuery Data Sync: Live 🟢` (Font size `12px`, warna `#94A3B8`)
  * **Navigation Subtext**:
    * Card A (Summary): `Consolidated view of warehouse, distributor, and retail store stock with alert status analysis.`
    * Card B (SKINTIFIC): `SKU-level tracking, online/offline breakdown, and operational action plans for SKINTIFIC.`
    * Card C (TIMEPHORIA): `SPU-level product hierarchy analysis with subtotal views and retail/distributor stock comparison.`
    * Card D (FACERINNA): `Inventory health analysis, variant tracking, and demand-supply matching for FACERINNA.`
  * **Panel Alert Header**: `🚨 CRITICAL OOS ALERT CENTER (WAREHOUSE)` (Font size `14px`, bold, warna `#F8FAFC`)
  * **Panel Alert Subtext**: `Top 5 SKUs with Weeks of Inventory (WOI) under 4.0 weeks. Urgent restock suggested.` (Font size `11px`, warna `#94A3B8`)
  * **Quick Links Header**: `🔗 DATA SOURCE QUICK ACCESS` (Font size `14px`, bold, warna `#F8FAFC`)
- **Header Section Layout**:
  - Background container di belakang judul: `#1E293B` *(Slate 800)*
  - Dot status hijau `🟢` untuk `"Live"` menggunakan warna hex `#10B981` *(Emerald Green)*.
- **Card Navigasi (4 Cards Grid)**:
  - Gunakan layout grid horizontal 4 kolom (atau 2x2 jika kanvas lebih tinggi).
  - Background Card: `#1E293B` *(Slate 800)*
  - Border: Tebal `1.5px` dengan aksen warna brand masing-masing (SKINTIFIC: `#0EA5E9`, TIMEPHORIA: `#A855F7`, FACERINNA: `#F43F5E`, Summary: `#10B981`).
  - Efek Hover di Looker Studio (jika didukung) atau visual indicator (tambahkan icon panah `➔` kecil di pojok kanan bawah tiap card) untuk memberi kesan interaktif.
- **Quick Health Check Panel**:
  - Tabel diletakkan di sebelah kiri bawah dengan lebar sekitar 55% lebar halaman.
  - Terapkan conditional formatting warna merah gelap `#7F1D1D` pada kolom metrik `WHS_WOI` jika nilainya `< 4.0`.

---

### 📄 Page 1: Summary Overview (National Dashboard)
- **Ukuran Kanvas**: `1400 px` (Width) x `1500 px` (Height)
- **Warna Background**: `#0F172A` *(Slate 900)*
- **Visual Style**: Executive KPI Dashboard.
- **Teks & Copywriting Halaman**:
  * **Judul Utama**: `NATIONAL STOCK SUMMARY & OVERVIEW` (Font size `24px`, bold, warna `#F8FAFC`)
  * **Sub-judul**: `Consolidated National Stock Metrics & Inventory Health Analysis (Warehouse, GT, MT)` (Font size `12px`, warna `#94A3B8`)
  * **Help/Disclaimer Text**: `"Informasi: Metrik Weeks of Inventory (WOI) dihitung berdasarkan total stok dibagi rata-rata penjualan mingguan selama 3 bulan terakhir (L3M Average / 4.33). Status OOS Risk/Healthy merujuk pada aturan resmi threshold per domain."` (Font size `10px`, warna `#94A3B8`, letakkan di sebelah kanan atas dekat info tanggal sync).
- **Top Scorecards Layout (6 Cards Grid)**:
  - Kotak 1: `WHS Stock` (Border `#3B82F6`, Angka Putih Besar)
  - Kotak 2: `MT Store Stock` (Border `#10B981`, Sub-label: `Offline` + `Online`)
  - Kotak 3: `MT Transit Stock` (Border `#F59E0B`, Sub-label: `In-Transit`)
  - Kotak 4: `DB Stock` (Border `#8B5CF6`)
  - Kotak 5: `GT Store Stock` (Border `#EC4899`)
  - Kotak 6: `Combined Store Stock` (Border Gradient Blue-Green)
- **Tabel Brand Overview**:
  - Kolom disusun berurutan: `brand` ➔ `WHS` ➔ `MT` ➔ `DB` ➔ `GT Store` ➔ `Combined Store`.
  - Menggunakan conditional formatting pada kolom `WHS_WOI`, `MT_SO_WOI`, `DB_WOI`, `GT_STORE_WOI`, dan `Store_WOI`.
- **Tabel SKU Stock Exchange Plan (Reallocation)**:
  - Background header tabel: `#451A03` (Warna coklat/amber gelap untuk memberi aksen alert taktis) dengan teks kuning cerah `#F59E0B`.
  - Kolom `stock_exchange_plan_status` diberi **Conditional Formatting**: jika berisi teks `⚠️ REALLOCATE: Recall from GT DB to WHS`, maka beri latar belakang `#991B1B` (Merah Gelap) dan teks putih tebal `#F8FAFC` untuk menarik perhatian secara langsung.
  - Border radius kartu pembungkus tabel: `8px`, dengan garis tepi `#EF4444` (Merah).

---

### 📄 Page 2: Brand SKINTIFIC (Deep Dive SKU Level)
- **Ukuran Kanvas**: `2000 px` (Width) x `1500 px` (Height)
- **Warna Background**: `#0F172A` *(Slate 900)*
- **Visual Style**: Ocean Aqua Theme (`#0EA5E9`).
- **Teks & Copywriting Halaman**:
  * **Judul Utama**: `SKINTIFIC INVENTORY DEEP DIVE` (Font size `24px`, bold, warna `#F8FAFC`, aksen garis biru muda `#0EA5E9`)
  * **Sub-judul**: `SKU-Level Stock Breakdown, Warehouse Availability, Modern Trade Details, and Distributor Levels` (Font size `12px`, warna `#94A3B8`)
  * **Teks Legenda**: `🔴 OOS Risk (< 4.0 Minggu)  |  🟢 Healthy (4.0 - 8.0 Minggu)  |  🟠 Watch Out (8.0 - 12.0 Minggu)  |  🛑 Critical / Overstock (> 12.0 Minggu)` (Font size `10px`, warna `#94A3B8`, letakkan sebagai sub-header di atas tabel master).
- **Header Accent Bar**: Garis aksen biru muda `#0EA5E9` di bawah judul halaman.
- **Master SKU Table**:
  - Background baris selang-seling (*Zebra Striping*): `#1E293B` dan `#0F172A`.
  - Kolom harga (`srp`, `sip`, `stp`) diformat currency (`Rp`).
  - Column Heatmap pada `whs_stock_qty` & `mt_store_stock_qty` menggunakan gradasi warna Biru Muda (`#0C4A6E` ke `#0EA5E9`).

---

### 📄 Page 3: Brand TIMEPHORIA (Deep Dive SKU & SPU Level)
- **Ukuran Kanvas**: `2000 px` (Width) x `1800 px` (Height)
- **Warna Background**: `#0F172A` *(Slate 900)*
- **Visual Style**: Cosmic Violet Theme (`#A855F7`).
- **Teks & Copywriting Halaman**:
  * **Judul Utama**: `TIMEPHORIA PRODUCT FAMILY & SPU ANALYSIS` (Font size `24px`, bold, warna `#F8FAFC`, aksen garis ungu `#A855F7`)
  * **Sub-judul**: `SPU Grouping & Subtotaled SKU Analysis with Retail Store vs. Distributor Inventory Levels` (Font size `12px`, warna `#94A3B8`)
  * **Label Tabel SPU**: `📊 SPU (Product Family) Roll-up View` (Font size `14px`, bold, warna `#C084FC`)
  * **Label Tabel SKU**: `📋 Detailed Variant & SKU Inventory Status` (Font size `14px`, bold, warna `#C084FC`)
- **Header Accent Bar**: Garis aksen ungu `#A855F7`.
- **Tabel Khusus 1: TPH BY SPU Table (Sesuai Spreadsheet `TPH by SPU`)**:
  - Tipe Chart: **Table with Subtotals**.
  - Baris **TOTAL SPU** (`TOTAL TQD113XXX`, `TOTAL TCC153XXX`) diformat dengan **Background Ungu Gelap (`#3B0764`)** dan **Teks Tebal Putih (`#F8FAFC`)**.
  - Memberikan pemisahan visual yang sangat tegas antar kelompok SPU.

---

### 📄 Page 4: Brand FACERINNA (Deep Dive SKU Level)
- **Ukuran Kanvas**: `2000 px` (Width) x `1500 px` (Height)
- **Warna Background**: `#0F172A` *(Slate 900)*
- **Visual Style**: Blush Rose Theme (`#F43F5E`).
- **Teks & Copywriting Halaman**:
  * **Judul Utama**: `FACERINNA VARIANT & STOCK PERFORMANCE` (Font size `24px`, bold, warna `#F8FAFC`, aksen garis coral-pink `#F43F5E`)
  * **Sub-judul**: `SKU Performance, Warehouse Stock, Modern Trade Availability, and Weeks of Inventory Metrics` (Font size `12px`, warna `#94A3B8`)
- **Header Accent Bar**: Garis aksen coral-pink `#F43F5E`.
- **Master SKU Table**:
  - Diformat dengan tema aksen rose-pink.
  - Filter control khusus di bagian atas untuk menyaring produk berdasarkan `segment` & `subsegment`.

---

### 📄 Page 5: Stock Historical Trend (Consolidated Trend Analysis)
- **Ukuran Kanvas**: `1600 px` (Width) x `1500 px` (Height)
- **Warna Background**: `#0F172A` *(Slate 900)*
- **Visual Style**: Emerald Teal Theme (`#14B8A6`).
- **Teks & Copywriting Halaman**:
  * **Judul Utama**: `CONSOLIDATED STOCK HISTORICAL TREND` (Font size `24px`, bold, warna `#F8FAFC`, aksen garis teal `#14B8A6`)
  * **Sub-judul**: `Historical Stock Quantity and Value Trends across Warehouse, Distributor GT, GT Store, and Modern Trade Store` (Font size `12px`, warna `#94A3B8`)
  * **Keterangan/Note**: `*Catatan: Tanggal rekam data aktual masing-masing domain dapat berbeda (asinkron) karena frekuensi update source data. Detail tanggal per domain tertera pada tabel rincian.*` (Font size `10px`, warna `#94A3B8`, italic).
- **Header Accent Bar**: Garis aksen teal `#14B8A6`.
- **Layout & Visual Elements**:
  - **KPI Scorecards (Top)**: 4 Scorecards horizontal untuk rata-rata / total quantity stok terbaru per domain.
  - **Chart 1 (Left - 50% Width)**: Stock Value Line Chart. 4 garis berwarna kontras:
    - Warehouse Stock Value: Teal (`#14B8A6`)
    - GT DB Stock Value: Amber (`#F59E0B`)
    - GT Store Stock Value: Rose (`#F43F5E`)
    - MT Store Stock Value: Blue (`#3B82F6`)
  - **Chart 2 (Right - 50% Width)**: Stock Quantity Line Chart. 4 garis menggunakan warna yang sama dengan Chart 1.
  - **Tabel Rincian (Middle - 100% Width)**: 
    - Background baris selang-seling (*Zebra Striping*): `#1E293B` dan `#0F172A`.
    - Kolom tanggal (`whs_as_of_date`, `db_snapshot_date`, `gt_store_as_of_date`, `mt_as_of_date`) diset warna teks sekunder `#94A3B8` untuk memberikan penekanan bahwa tanggal rekam data tersebut bersifat asinkron.
    - Kolom kuantitas stok diberikan visual bar kecil warna abu-abu gelap `#334155` untuk perbandingan instan volume antar SKU di baris yang sama.
  - **Tabel 3: Dynamic Top 5 Stock Changes per Channel (Bottom - 100% Width)**:
    - Background header tabel: `#1E293B` (Slate 800) untuk membedakan dengan tabel detail.
    - Kolom Delta Kenaikan (Positive) diformat otomatis oleh Looker Studio dengan warna hijau cerah (`#22C55E`) untuk angka persentase perubahan.
    - Kolom Delta Penurunan (Negative) diformat otomatis oleh Looker Studio dengan warna merah cerah (`#EF4444`) untuk angka persentase perubahan.
    - Sediakan visualisasi panah naik/turun (`▲` / `▼`) untuk kemudahan identifikasi arah tren.
    - Tambahkan label penjelas di atas tabel: `📊 Interactive SKU Stock Delta (Click Column Header to Sort Top 5 Increase/Decrease)` (Font size `14px`, bold, warna `#2DD4BF`).

---

## 🛠️ 5. Checklist Aplikasi Styling di Looker Studio

Saat mengedit report di Looker Studio:
1. Pilih **Theme and Layout** ➔ pilih Preset **Dark** atau custom warna `#0F172A`.
2. Pilih Font Family **Inter** atau **Roboto** untuk seluruh teks.
3. Klik pada masing-masing **Table** ➔ bagian **Style**:
   - Header Background: `#334155`
   - Header Text Color: `#F8FAFC`
   - Cell Background 1: `#1E293B`
   - Cell Background 2: `#0F172A`
   - Border Color: `#334155`
   - Table Grid Color: `#334155`
