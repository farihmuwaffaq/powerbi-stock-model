"""Streamlit dashboard for the stock-health model (local demo, synthetic data).

Run: streamlit run demo/dashboard_app.py
"""
from __future__ import annotations

import duckdb
import pandas as pd
import plotly.express as px
import streamlit as st
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "data" / "stock_health_master.parquet"

st.set_page_config(page_title="FM/ Stock Health", layout="wide")
st.markdown("""
<style>
:root { --canvas:#f2f4f3; --paper:#fbfcfb; --ink:#101714; --soft:#46514c; --muted:#6e7974;
        --signal:#0d6b48; --wash:#dcece5; --line:rgba(16,23,20,.09); }
.stApp { background: var(--canvas); color: var(--ink); }
h1, h2, h3 { font-family: 'Geist', 'Segoe UI', sans-serif; letter-spacing: -0.02em; }
div[data-testid="stMetric"] { background: var(--paper); border: 1px solid var(--line); border-radius: 14px; padding: 14px 18px; }
div[data-testid="stMetricLabel"] { color: var(--muted); font-family: 'Geist Mono', monospace; font-size: 12px; }
section[data-testid="stSidebar"] { background: var(--paper); border-right: 1px solid var(--line); }
.fm-kicker { font-family: 'Geist Mono', monospace; font-size: 12px; color: var(--signal); letter-spacing: .12em; text-transform: uppercase; }
.fm-sub { color: var(--soft); margin-top: -8px; }
</style>
""", unsafe_allow_html=True)

con = duckdb.connect()
df = con.execute(f"SELECT * FROM '{MASTER}'").df()

st.markdown('<div class="fm-kicker">FM / 04 / INVENTORY HEALTH</div>', unsafe_allow_html=True)
st.title("Stock Health & WOI")
st.markdown('<div class="fm-sub">Weeks-of-Inventory, alert bands, and channel stock coverage. Synthetic demo data.</div>', unsafe_allow_html=True)

c1, c2, c3, c4 = st.columns(4)
c1.metric("SKUs tracked", len(df))
c2.metric("OOS Risk (WHS)", int((df["whs_alert_status"] == "OOS Risk").sum()))
c3.metric("Critical (WHS)", int((df["whs_alert_status"] == "Critical").sum()))
c4.metric("Avg WHS WOI", f"{df['whs_woi'].mean():.1f} wks")

col1, col2 = st.columns([1.2, 1])
with col1:
    st.subheader("WOI distribution by brand")
    fig = px.box(df, x="brand", y="whs_woi", color="brand", points="all",
                 color_discrete_sequence=["#0d6b48", "#285573", "#8d601c"],
                 labels={"whs_woi": "Weeks of Inventory", "brand": ""})
    fig.add_hline(y=4, line_dash="dot", line_color="#8d601c", annotation_text="OOS Risk < 4")
    fig.add_hline(y=12, line_dash="dot", line_color="#46514c", annotation_text="Watch Out <= 12")
    fig.update_layout(showlegend=False, plot_bgcolor="#fbfcfb", paper_bgcolor="#fbfcfb",
                      font=dict(color="#101714"), margin=dict(t=20, b=20))
    fig.update_yaxes(gridcolor="rgba(16,23,20,.08)")
    st.plotly_chart(fig, use_container_width=True)
with col2:
    st.subheader("Alert status mix (WHS)")
    mix = df["whs_alert_status"].value_counts().reset_index()
    pie = px.pie(mix, names="whs_alert_status", values="count", hole=0.55,
                 color="whs_alert_status",
                 color_discrete_map={"OOS Risk": "#8d601c", "Healthy": "#0d6b48", "Watch Out": "#285573", "Critical": "#46514c"})
    pie.update_layout(plot_bgcolor="#fbfcfb", paper_bgcolor="#fbfcfb", font=dict(color="#101714"), height=300, margin=dict(t=10, b=10))
    st.plotly_chart(pie, use_container_width=True)

st.subheader("SKU detail")
show = df[["sku_code", "brand", "segment", "whs_stock_qty", "whs_weekly_velocity", "whs_woi", "whs_risk_flag", "whs_alert_status",
           "db_stock_qty", "db_woi", "db_alert_status", "mt_store_stock_qty", "mt_woi", "mt_alert_status"]].copy()
st.dataframe(show.sort_values("whs_woi").style.format({"whs_woi": "{:.1f}", "db_woi": "{:.1f}", "mt_woi": "{:.1f}"}),
             use_container_width=True, hide_index=True)
