# MT Stock Up-to-Date Pipeline — Technical Plan & Architecture Specification

**Brand Scope:** SKINTIFIC, TIMEPHORIA, FACERINNA  
**Target Domain:** Modern Trade (MT) Stock Pipeline  
**Selected Strategy:** **Solution 1 — National Chain-Level Roll-Forward Engine ($\text{HQ Baseline} + \text{Cumulative SI} - \text{Cumulative SO}$)**  
**Status:** Staging V2 Successfully Built & Empirically Verified (**1.416.103 Pcs per 12 Agustus 2026**)  

---

## 1. Hasil Verifikasi Empiris Staging V2 vs Production

Hasil pengujian langsung pada dataset BigQuery dan Looker Studio per 12 Agustus 2026:

| Indicator Metrics | Production View (`v_summary_dashboard_master`) | Staging V2 View (`v_summary_dashboard_master_v2`) | Selisih & Justifikasi Bisnis |
|---|---|---|---|
| 📦 **MT Store Stock (Pcs)** | **`1.437.179` Pcs** | **`1.416.103` Pcs** | 🟢 **-21.076 Pcs (-1,4%)** — Net Sell-Out harian selama 1,5 bulan terakhir (Juli–Agustus 2026) menyerap ~21k unit melebihi penerimaan Sell-In. |
| 📅 **Tanggal Kesegaran Data** | 08 Juli / 30 Juni 2026 | **12 Agustus 2026 (Hari Ini)** | 🟢 **100% Up to Date (Agustus 2026)** |
| 🛡️ **Stock Age Status** | 🔴 `STALE` (Ketinggalan > 30-40 Hari) | 🟢 `FRESH` (Posisi Hari Ini) | 🟢 KPI Stok MT bernilai **FRESH** |
| 🛒 **National Store Coverage** | ~100% Chain Baseline | **100% National Chain Coverage** | Menjangkau seluruh toko Watsons, Guardian, Sociolla se-Indonesia. |

---

## 2. Spesifikasi Formula Solution 1 (National Chain-Level Roll-Forward)

$$\text{National MT Offline Stock}(T) = \max\left(0, \text{HQ Baseline}(T_0) + \sum_{t=T_0+1}^{T} \text{National SI}_t - \sum_{t=T_0+1}^{T} \text{National SO}_t\right)$$

* **Pencegahan Bug Cartesian Product**: Pre-aggregating `si_pre_agg` dan `so_pre_agg` per `(account, brand, sku_code)` sebelum di-join dengan baseline HQ (`hq_mart_agg`).
* **Keunggulan Solusi 1**:
  1. **100% National Store Coverage**: Menjangkau seluruh jaringan toko Watsons, Guardian, Sociolla, Dan+Dan se-Indonesia.
  2. **Data Freshness Agustus 2026**: Mengeskalasi posisi stok ke tanggal transaksi terbaru (11–12 Agustus 2026).
  3. **Zero Negative Stock**: Penjagaan stok minus dengan `GREATEST(0, calculated_qty)`.
  4. **Metrik Suplemen Repsly**: Menampilkan `repsly_audited_store_qty` secara berdampingan untuk perbandingan audit fisik toko ter-audit.

---

## 3. Strategi Dual-Environment (Production Active vs Staging V2)

```
[ Looker Studio Production (Active) ] ──> reads ──> v_summary_dashboard_master (Original Feed: 1.437.179 Pcs)
                                                      v_fact_stock_mt_latest (Original Feed)

[ Looker Studio Staging / Testing ] ───> reads ──> v_summary_dashboard_master_v2 (Solution 1: 1.416.103 Pcs)
                                                      v_fact_stock_mt_latest_v2 (Solution 1)
                                                      v_fact_stock_mt_reconciled (Engine)
```

---

## 4. Inventaris Berkas SQL V2

### A. Production Environment (Live Active)
* `BU1_Stock_Dashboard_Summary_Master_View.sql`: Production Master View.
* `BU1_Stock_Dashboard_MT_Latest_View.sql`: Production MT Latest View.
* `backup_BU1_Stock_Dashboard_Summary_Master_View_20260812.sql`: Backup Replica.
* `backup_BU1_Stock_Dashboard_MT_Latest_View_20260812.sql`: Backup Replica.

### B. Staging Environment V2 (Solution 1 Engine per 12 Agustus 2026)
* `BU1_Stock_Dashboard_Summary_Master_V2_View.sql`: View `reporting.v_summary_dashboard_master_v2`.
* `BU1_Stock_Dashboard_MT_Latest_V2_View.sql`: View `reporting.v_fact_stock_mt_latest_v2`.
* `BU1_Stock_Dashboard_MT_Reconciled_View.sql`: View Engine `reporting.v_fact_stock_mt_reconciled`.
