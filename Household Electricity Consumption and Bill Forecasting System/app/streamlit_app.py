"""Option A web interface - Household Electricity Consumption & Bill Forecasting System (INSY 8311).

Every action goes through the PL/SQL package layer (or its embedded equivalent) so role checks, business
rules and triggers apply exactly as they do from SQL Developer. Errors raised by the database are shown
verbatim (code + message) so the rules are visible to the user.
"""
import datetime as dt
import html
import inspect
import json
import re
import sys
from pathlib import Path

import altair as alt
import pandas as pd
import streamlit as st

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from ask_your_system import ALLOWED_VIEWS, SUGGESTIONS, chat_with_system, ollama_status  # noqa: E402
from db_adapter import (  # noqa: E402
    is_oracle_available,
    plsql_generate_monthly_bill,
    plsql_record_consumption_log,
    plsql_register_appliance,
    plsql_set_monthly_budget,
    plsql_set_user_status,
    plsql_update_tariff_rate,
    query_dataframe,
)

st.set_page_config(page_title="Energy Bill Forecasting", page_icon=":material/bolt:", layout="wide", initial_sidebar_state="expanded")

# Streamlit renamed use_container_width -> width="stretch"; support both.
_STRETCH = {"width": "stretch"} if "width" in inspect.signature(st.dataframe).parameters else {"use_container_width": True}
_BTN_STRETCH = {"width": "stretch"} if "width" in inspect.signature(st.button).parameters else {"use_container_width": True}

TEAL, AMBER, RED, NAVY, GREY = "#0A7EA4", "#F5A524", "#D1495B", "#0B1F33", "#8A97A3"  # TEAL = primary blue-cyan

st.markdown(
    """
<style>
:root { --ink:#0B1F33; --ink2:#14304D; --blue:#0A7EA4; --amber:#F5A524; --red:#D1495B; --line:#E1E7EE; --mute:#5B6B7B; }
html, body, [class*="css"] { font-family: "Inter","Segoe UI",system-ui,-apple-system,sans-serif; }
.block-container { padding-top: 3.2rem; max-width: 1320px; }
h1,h2,h3,h4,h5 { color: var(--ink); letter-spacing:-.2px; }
h5 { font-size:.98rem !important; font-weight:700 !important; margin-top:.4rem; }

/* sidebar */
section[data-testid="stSidebar"] { background: var(--ink); border-right:none; }
section[data-testid="stSidebar"] * { color:#C9D6E2; }
section[data-testid="stSidebar"] label p { font-size:.74rem; text-transform:uppercase; letter-spacing:.9px; color:#7F95AB; }
section[data-testid="stSidebar"] [data-testid="stSelectbox"] [data-testid="stWidgetLabel"] ~ div, section[data-testid="stSidebar"] [data-testid="stSelectbox"] [data-testid="stWidgetLabel"] ~ div * { color:#0B1F33 !important; -webkit-text-fill-color:#0B1F33 !important; font-weight:600; }
section[data-testid="stSidebar"] [data-testid="stSelectbox"] [data-testid="stWidgetLabel"] ~ div svg { fill:#42525F !important; }
[data-testid="stChatMessage"] [data-testid="stVegaLiteChart"] { border:none; padding:0; background:transparent; }
section[data-testid="stSidebar"] [data-testid="stExpander"] { border:1px solid #1F4366; border-radius:10px; background:#0F2740; }
section[data-testid="stSidebar"] hr { border-color:#1F4366; }
.brand { display:flex; align-items:center; gap:12px; margin:4px 0 18px 0; }
.brand .mark { width:40px; height:40px; border-radius:11px; background:var(--amber); display:flex; align-items:center; justify-content:center; }
.brand .mark svg { stroke:var(--ink); }
.brand .name { font-weight:800; font-size:1.02rem; color:#fff !important; line-height:1.1; }
.brand .tag { font-size:.7rem; color:#7F95AB !important; letter-spacing:.9px; text-transform:uppercase; }
.usercard { background:#0F2740; border:1px solid #1F4366; border-radius:12px; padding:12px 14px; margin-top:6px; }
.usercard .nm { color:#fff !important; font-weight:650; font-size:.95rem; }
.role-pill { display:inline-block; padding:2px 9px; border-radius:6px; font-size:.68rem; font-weight:800; letter-spacing:.6px; text-transform:uppercase; color:#fff !important; }
.role-CONSUMER { background:#0A7EA4; } .role-BILLING_OFFICER { background:#6C4FBF; } .role-ADMIN { background:#C2384B; }
.st-on { color:#4ADE80 !important; font-weight:700; font-size:.8rem; } .st-off { color:#FF8A9A !important; font-weight:700; font-size:.8rem; }

/* page header */
.pagehead { display:flex; justify-content:space-between; align-items:flex-end; gap:18px; padding:0 0 14px 0; margin-bottom:6px; border-bottom:1px solid var(--line); }
.pagehead h1 { margin:0; font-size:1.55rem; font-weight:800; }
.pagehead p { margin:.15rem 0 0 0; color:var(--mute); font-size:.92rem; }
.pills { display:flex; gap:8px; flex-wrap:wrap; justify-content:flex-end; }
.pill { display:inline-flex; align-items:center; gap:7px; padding:5px 12px; border-radius:8px; font-size:.76rem; font-weight:650;
        background:#fff; border:1px solid var(--line); color:var(--ink); }
.dot { width:8px; height:8px; border-radius:50%; display:inline-block; }
.dot.on { background:#16A34A; box-shadow:0 0 0 3px rgba(22,163,74,.18); } .dot.off { background:var(--amber); box-shadow:0 0 0 3px rgba(245,165,36,.2); }

/* cards */
.card { background:#fff; border:1px solid var(--line); border-radius:14px; padding:16px 18px; position:relative; overflow:hidden; }
.card::before { content:""; position:absolute; left:0; top:0; bottom:0; width:4px; background:var(--blue); }
.card.amber::before { background:var(--amber); } .card.red::before { background:var(--red); } .card.ink::before { background:var(--ink); }
.card .ico { position:absolute; right:14px; top:14px; width:34px; height:34px; border-radius:9px; background:#EEF4F8; display:flex; align-items:center; justify-content:center; }
.card .ico svg { stroke:var(--blue); }
.kpi-label { color:var(--mute); font-size:.72rem; text-transform:uppercase; letter-spacing:.9px; font-weight:700; }
.kpi-value { font-size:1.9rem; font-weight:800; color:var(--ink); line-height:1.15; margin-top:2px; }
.kpi-sub { color:var(--mute); font-size:.8rem; }
.sec { display:flex; align-items:center; gap:10px; margin:22px 0 4px 0; }
.sec .ico { width:30px; height:30px; border-radius:8px; background:var(--ink); display:flex; align-items:center; justify-content:center; }
.sec .ico svg { stroke:#fff; }
.sec h3 { margin:0; font-size:1.12rem; font-weight:750; }
.sec span.sub { color:var(--mute); font-size:.85rem; margin-left:4px; }
.finding { background:#fff; border:1px solid var(--line); border-radius:12px; padding:12px 16px; margin-bottom:10px; display:flex; gap:14px; }
.finding .n { min-width:28px; height:28px; border-radius:50%; background:var(--amber); color:var(--ink); font-weight:800; display:flex; align-items:center; justify-content:center; }
.finding b { color:var(--ink); }
.alert { border-radius:10px; padding:10px 14px; margin-bottom:8px; font-size:.9rem; border:1px solid; border-left-width:5px; }
.alert.warn { background:#FFF8EA; border-color:#F3D9A4; color:#6B4A07; }
.alert.crit { background:#FDF0F2; border-color:#F0BCC5; color:#7A1F2D; }
.alert.info { background:#EDF6FA; border-color:#BCDDEA; color:#0B4A63; }
.rule-err { background:#FDF0F2; border:1px solid #F0BCC5; border-left:5px solid var(--red); border-radius:10px; padding:10px 14px; color:#7A1F2D; }
.rule-err code { background:#fff; color:#7A1F2D; padding:1px 7px; border-radius:6px; font-weight:700; }

/* widgets as cards */
[data-testid="stVegaLiteChart"], [data-testid="stForm"] { background:#fff; border:1px solid var(--line); border-radius:14px; padding:12px 14px; }
[data-testid="stForm"] { padding:16px 18px; }
[data-testid="stDataFrame"] { border:1px solid var(--line); border-radius:12px; overflow:hidden; }
.stButton > button, [data-testid="stFormSubmitButton"] > button { border-radius:9px; font-weight:650; }
.stTabs [data-baseweb="tab-list"] { gap:2px; border-bottom:1px solid var(--line); }
.stTabs [data-baseweb="tab"] { padding:10px 18px; font-weight:650; color:var(--mute); }
.stTabs [aria-selected="true"] { color:var(--ink); }
.stTabs [data-baseweb="tab-highlight"] { background:var(--amber); height:3px; }
[data-testid="stChatMessage"] { background:#fff; border:1px solid var(--line); border-radius:14px; }
</style>
""",
    unsafe_allow_html=True,
)

ICONS = {
    "bolt": '<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>',
    "grid": '<rect x="3" y="3" width="7" height="9"/><rect x="14" y="3" width="7" height="5"/><rect x="14" y="12" width="7" height="9"/><rect x="3" y="16" width="7" height="5"/>',
    "home": '<path d="M3 9l9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><polyline points="9 22 9 12 15 12 15 22"/>',
    "doc": '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><line x1="8" y1="13" x2="16" y2="13"/><line x1="8" y1="17" x2="16" y2="17"/>',
    "shield": '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>',
    "chat": '<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>',
    "users": '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
    "activity": '<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>',
    "db": '<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M21 12c0 1.66-4 3-9 3s-9-1.34-9-3"/><path d="M3 5v14c0 1.66 4 3 9 3s9-1.34 9-3V5"/>',
    "alert": '<path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/>',
    "trend": '<polyline points="23 6 13.5 15.5 8.5 10.5 1 18"/><polyline points="17 6 23 6 23 12"/>',
    "clock": '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
    "list": '<line x1="8" y1="6" x2="21" y2="6"/><line x1="8" y1="12" x2="21" y2="12"/><line x1="8" y1="18" x2="21" y2="18"/><line x1="3" y1="6" x2="3.01" y2="6"/><line x1="3" y1="12" x2="3.01" y2="12"/><line x1="3" y1="18" x2="3.01" y2="18"/>',
}


def icon(name: str, size: int = 18) -> str:
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke-width="2" stroke-linecap="round" '
            f'stroke-linejoin="round">{ICONS[name]}</svg>')


def section(title: str, sub: str = "", ico: str = "grid") -> None:
    st.markdown(f'<div class="sec"><div class="ico">{icon(ico, 16)}</div><h3>{html.escape(title)}</h3>'
                f'<span class="sub">{html.escape(sub)}</span></div>', unsafe_allow_html=True)


# ----------------------------------------------------------------------------- helpers
def show_rule_error(exc: Exception) -> None:
    """Render a PL/SQL / rule error clearly: code badge + human message."""
    msg = str(exc).strip().splitlines()[0] if str(exc).strip() else "Unknown error"
    msg = re.sub(r"^ORA-\d+:\s*", "", msg)
    m = re.match(r"^(.*?)\s*\[(ORA-\d+)\]:\s*(.*)$", msg)
    if m:
        title, code, body = m.groups()
        st.markdown(f'<div class="rule-err"><b>{html.escape(title.title())}</b> <code>{code}</code><br>{html.escape(body)}</div>', unsafe_allow_html=True)
    else:
        st.markdown(f'<div class="rule-err">{html.escape(msg)}</div>', unsafe_allow_html=True)


def kpi(label: str, value: str, sub: str = "", ico: str = "grid", tone: str = "") -> str:
    return (f'<div class="card {tone}"><div class="ico">{icon(ico, 18)}</div><div class="kpi-label">{html.escape(label)}</div>'
            f'<div class="kpi-value">{html.escape(value)}</div><div class="kpi-sub">{html.escape(sub)}</div></div>')


def _lower(df: pd.DataFrame) -> pd.DataFrame:
    df.columns = [str(c).lower() for c in df.columns]  # Oracle returns upper-case names
    return df


@st.cache_data(ttl=20, show_spinner=False)
def q(sql: str) -> pd.DataFrame:
    return _lower(query_dataframe(sql))


def qn(sql: str) -> pd.DataFrame:
    """Uncached read (after writes)."""
    return _lower(query_dataframe(sql))


def altair_base(chart: alt.Chart) -> alt.Chart:
    return chart.configure_view(strokeWidth=0).configure_axis(labelColor="#42525F", titleColor="#42525F", gridColor="#E8EDF1").configure_legend(orient="bottom")


def render_chart(df: pd.DataFrame, spec: dict) -> None:
    """Draw the chart suggested by the assistant."""
    if df is None or df.empty or not spec or spec["x"] not in df.columns or spec["y"] not in df.columns:
        return
    d = df.copy()
    if spec["kind"] == "line":
        ch = alt.Chart(d).mark_line(point=True, color=TEAL).encode(x=alt.X(f"{spec['x']}:N", sort=None, title=None), y=alt.Y(f"{spec['y']}:Q", title=None),
                                                                    tooltip=list(d.columns)[:6])
    else:
        ch = alt.Chart(d).mark_bar(cornerRadiusTopLeft=4, cornerRadiusTopRight=4, color=TEAL).encode(
            x=alt.X(f"{spec['x']}:N", sort=None, title=None, axis=alt.Axis(labelAngle=-30 if len(d) > 8 else 0)),
            y=alt.Y(f"{spec['y']}:Q", title=None), tooltip=list(d.columns)[:6])
    st.caption(spec.get("title", ""))
    st.altair_chart(altair_base(ch.properties(height=240)), **_STRETCH)


# ----------------------------------------------------------------------------- session / identity
oracle_on = is_oracle_available()
llm = ollama_status()

users_df = q(
    "SELECT username, full_name, role_name, account_status FROM USERS "
    "WHERE username IN ('citizen_10001','citizen_10108','reg_officer1','daddy_admin','suspended_user','inactive_officer') ORDER BY role_name, username"
)
with st.sidebar:
    st.markdown(f'<div class="brand"><div class="mark">{icon("bolt", 22)}</div><div><div class="name">VoltWise</div>'
                f'<div class="tag">Energy &amp; billing intelligence</div></div></div>', unsafe_allow_html=True)
    labels = {r.username: f"{r.full_name}" for r in users_df.itertuples()}
    active_username = st.selectbox("Signed in as", list(labels), format_func=lambda u: labels[u])
    row = users_df[users_df["username"] == active_username].iloc[0]
    active_role, active_status = row["role_name"], row["account_status"]
    st.markdown(f'<div class="usercard"><div class="nm">{html.escape(labels[active_username])}</div>'
                f'<span class="role-pill role-{active_role}">{active_role.replace("_", " ")}</span> &nbsp; '
                f'<span class="{"st-on" if active_status == "ACTIVE" else "st-off"}">{active_status}</span></div>', unsafe_allow_html=True)
    st.caption("Demo sign-in. Every action is checked by the database, not by this page.")
    if active_status != "ACTIVE":
        st.warning("This account is not active. The database will refuse every action it attempts (ORA-20001).")
    st.divider()
    with st.expander("Business rules enforced in PL/SQL"):
        st.markdown(
            "1. **ORA-20001** inactive / suspended accounts are blocked\n"
            "2. **ORA-20002** role-restricted actions (tariffs, accounts)\n"
            "3. **ORA-20003** sensor bounds (negative / extreme kWh)\n"
            "4. **ORA-20004** no duplicate meter-hour readings\n"
            "5. **80 % budget alert** + 100 % exceeded (trigger)\n"
            "6. **Tiered tariff** billing (0-15 / 15-50 / >50 kWh)\n"
            "7. **Audit history** of tariffs, accounts and readings (triggers)\n"
            "8. **ORA-20008** paid bills are immutable (trigger)"
        )
    with st.expander("Assistant data access"):
        st.caption("The AI assistant can read **only** these views and can never write:")
        st.code("\n".join(ALLOWED_VIEWS), language="text")

# ----------------------------------------------------------------------------- page header
db_pill = f'<span class="pill"><span class="dot {"on" if oracle_on else "off"}"></span>{"Oracle database" if oracle_on else "Embedded database"}</span>'
ai_pill = f'<span class="pill"><span class="dot {"on" if llm["online"] else "off"}"></span>AI: {html.escape(str(llm["model"])) if llm["online"] else "built-in engine"}</span>'
st.markdown(
    f'<div class="pagehead"><div><h1>Electricity Consumption &amp; Bill Forecasting</h1>'
    f'<p>Usage analytics, tiered billing and month-end forecasts from 15,000 real smart-meter readings.</p></div>'
    f'<div class="pills">{db_pill}{ai_pill}</div></div>',
    unsafe_allow_html=True,
)

tab_over, tab_home, tab_bill, tab_admin, tab_chat = st.tabs([
    ":material/dashboard: Insights", ":material/home: My Household", ":material/receipt_long: Billing & Data Quality",
    ":material/admin_panel_settings: Accounts & Audit", ":material/forum: Assistant"])

# ============================================================================ INSIGHTS
with tab_over:
    ov = q("SELECT * FROM VW_QA_SYSTEM_OVERVIEW").iloc[0]
    ov.index = [c.lower() for c in ov.index]
    spikes = q("SELECT COUNT(*) AS n, ROUND(100.0 * SUM(CASE WHEN has_ev = 1 THEN 1 ELSE 0 END) / COUNT(*), 1) AS ev_pct FROM VW_Q5_DAILY_SPIKE_OVER_40PCT").iloc[0]
    spikes.index = [c.lower() for c in spikes.index]
    c1, c2, c3, c4 = st.columns(4)
    c1.markdown(kpi("Households", f"{int(ov['total_households']):,}", f"{int(ov['total_meters']):,} smart meters", "home"), unsafe_allow_html=True)
    c2.markdown(kpi("Clean readings", f"{int(ov['clean_consumption_logs']):,}", f"{float(ov['total_kwh_recorded']):,.0f} kWh recorded", "activity", "ink"), unsafe_allow_html=True)
    c3.markdown(kpi("Rejected raw rows", f"{int(ov['total_rejected_staging_rows']):,}", "kept with reasons", "db", "amber"), unsafe_allow_html=True)
    c4.markdown(kpi("Spike days >40%", f"{int(spikes['n']):,}", f"{float(spikes['ev_pct']):.0f}% involve EV owners", "alert", "red"), unsafe_allow_html=True)
    st.write("")

    summary_path = ROOT / "reports" / "analytics_summary.json"
    if summary_path.exists():
        summary = json.loads(summary_path.read_text(encoding="utf-8"))
        section("Key findings", "three facts backed by the data", "trend")
        for i, (title, body) in enumerate(summary["findings"], start=1):
            st.markdown(f'<div class="finding"><div class="n">{i}</div><div><b>{html.escape(title)}</b><br>{html.escape(body)}</div></div>', unsafe_allow_html=True)

    left, right = st.columns(2)
    with left:
        st.markdown("##### Q1 · When is demand highest?")
        h = q("SELECT reading_hour, ROUND(SUM(total_kwh) / SUM(reading_count), 4) AS avg_kwh FROM VW_Q1_HOURLY_BEHAVIOR_PEAKS GROUP BY reading_hour ORDER BY reading_hour")
        h["peak"] = h["avg_kwh"] == h["avg_kwh"].max()
        ch = alt.Chart(h).mark_bar(cornerRadiusTopLeft=3, cornerRadiusTopRight=3).encode(
            x=alt.X("reading_hour:O", title="Hour of day"), y=alt.Y("avg_kwh:Q", title="Average kWh per reading"),
            color=alt.condition("datum.peak", alt.value(AMBER), alt.value(TEAL)), tooltip=["reading_hour", "avg_kwh"])
        st.altair_chart(altair_base(ch.properties(height=260)), **_STRETCH)
        bg = q("SELECT behavior_category, ROUND(SUM(total_kwh) / SUM(reading_count), 4) AS avg_kwh FROM VW_Q1_HOURLY_BEHAVIOR_PEAKS GROUP BY behavior_category ORDER BY avg_kwh DESC")
        st.altair_chart(altair_base(alt.Chart(bg).mark_bar(color=TEAL, cornerRadiusEnd=4).encode(
            y=alt.Y("behavior_category:N", sort="-x", title=None), x=alt.X("avg_kwh:Q", title="Average kWh per reading"), tooltip=["behavior_category", "avg_kwh"]).properties(height=150)), **_STRETCH)
    with right:
        st.markdown("##### Q2 · What drives a household's usage?")
        dr = q("SELECT CASE WHEN has_ev = 1 THEN 'EV' ELSE 'No EV' END AS ev, bill_tier_bracket AS tier, SUM(household_months) AS n, "
               "ROUND(SUM(avg_monthly_kwh * household_months) / SUM(household_months), 3) AS avg_monthly_kwh, "
               "ROUND(SUM(avg_monthly_bill_rwf * household_months) / SUM(household_months), 0) AS avg_bill FROM VW_Q2_HOUSEHOLD_APPLIANCE_IMPACT "
               "GROUP BY CASE WHEN has_ev = 1 THEN 'EV' ELSE 'No EV' END, bill_tier_bracket")
        st.altair_chart(altair_base(alt.Chart(dr).mark_bar(cornerRadiusEnd=4).encode(
            x=alt.X("tier:N", title=None), y=alt.Y("n:Q", title="Household-months"), color=alt.Color("ev:N", scale=alt.Scale(range=[TEAL, AMBER]), title=None),
            xOffset="ev:N", tooltip=["ev", "tier", "n", "avg_monthly_kwh", "avg_bill"]).properties(height=260)), **_STRETCH)
        st.caption("Households are grouped by monthly bill bracket; EV owners (amber) vs. others (teal).")

    left, right = st.columns(2)
    with left:
        st.markdown("##### Q3 · Seasons and months")
        mt = q("SELECT reading_year, reading_month, month_name, season, total_kwh FROM VW_Q3_MONTHLY_SEASONAL_TREND ORDER BY reading_year, reading_month")
        mt["period"] = mt["reading_year"].astype(int).astype(str) + "-" + mt["reading_month"].astype(int).astype(str).str.zfill(2)
        scale = alt.Scale(domain=["Winter", "Spring", "Summer", "Autumn"], range=["#4E79A7", "#59A14F", AMBER, "#B07AA1"])
        st.altair_chart(altair_base(alt.Chart(mt).mark_bar(cornerRadiusTopLeft=3, cornerRadiusTopRight=3).encode(
            x=alt.X("period:N", sort=None, title=None, axis=alt.Axis(labelAngle=-60)), y=alt.Y("total_kwh:Q", title="Total kWh"),
            color=alt.Color("season:N", scale=scale, title=None), tooltip=["month_name", "reading_year", "season", "total_kwh"]).properties(height=280)), **_STRETCH)
    with right:
        st.markdown("##### Q4 · Month-end forecast: two methods")
        fc = q("SELECT billing_year, billing_month, ROUND(SUM(projected_eom_kwh_ma), 1) AS moving_average, ROUND(SUM(projected_eom_kwh_linear), 1) AS linear_regression "
               "FROM VW_Q4_EOM_FORECAST_COMPARISON GROUP BY billing_year, billing_month ORDER BY billing_year, billing_month")
        fc["period"] = fc["billing_year"].astype(int).astype(str) + "-" + fc["billing_month"].astype(int).astype(str).str.zfill(2)
        long = fc.melt(id_vars=["period"], value_vars=["moving_average", "linear_regression"], var_name="method", value_name="kwh")
        st.altair_chart(altair_base(alt.Chart(long).mark_line(point=True).encode(
            x=alt.X("period:N", sort=None, title=None, axis=alt.Axis(labelAngle=-60)), y=alt.Y("kwh:Q", title="Projected month-end kWh (all households)"),
            color=alt.Color("method:N", scale=alt.Scale(range=[TEAL, AMBER]), title=None), tooltip=["period", "method", "kwh"]).properties(height=280)), **_STRETCH)
        st.caption("Validation on a month with full data: Moving Average 1,579.03 kWh (0.46 % error) vs Linear Regression 1,583.24 kWh (0.73 % error) against an actual 1,571.75 kWh (2025-01, day-15 cut-off).")

    st.markdown("##### Q5 · Days when usage jumped more than 40 % above the household's moving average")
    sp = q("SELECT external_customer_id AS customer, spike_date, daily_kwh, historical_moving_avg_kwh AS usual_kwh, pct_above_moving_avg AS pct_above, dominant_behavior, has_ev "
           "FROM VW_Q5_DAILY_SPIKE_OVER_40PCT ORDER BY pct_above_moving_avg DESC FETCH FIRST 25 ROWS ONLY")
    st.dataframe(sp, hide_index=True, column_config={"pct_above": st.column_config.ProgressColumn("% above usual", format="%.0f%%", min_value=0, max_value=520),
                                                     "has_ev": st.column_config.CheckboxColumn("EV")}, **_STRETCH)
    pdf = ROOT / "reports" / "29637_MUHIRE_Daddy_Final_Report.pdf"
    if pdf.exists():
        st.download_button("Download the final report (PDF)", pdf.read_bytes(), file_name=pdf.name, mime="application/pdf", icon=":material/download:")

# ============================================================================ MY HOUSEHOLD
with tab_home:
    def _home() -> None:
        if active_role == "CONSUMER":
            own = q(f"SELECT h.household_id, h.external_customer_id, h.customer_type, sm.meter_id, sm.tariff_scheme FROM HOUSEHOLDS h JOIN SMART_METERS sm ON sm.household_id = h.household_id "
                    f"JOIN USERS u ON u.user_id = h.owner_user_id WHERE u.username = '{active_username}'")
            hh_df = own
        else:
            hh_df = q("SELECT h.household_id, h.external_customer_id, h.customer_type, sm.meter_id, sm.tariff_scheme FROM HOUSEHOLDS h JOIN SMART_METERS sm ON sm.household_id = h.household_id "
                      "ORDER BY h.external_customer_id FETCH FIRST 60 ROWS ONLY")
        if hh_df.empty:
            st.info("This user does not own a household.")
            return
        if len(hh_df) > 1:
            pick = st.selectbox("Household", hh_df["household_id"].tolist(),
                                format_func=lambda i: f"Customer {int(hh_df[hh_df.household_id == i].external_customer_id.iloc[0])} · {hh_df[hh_df.household_id == i].customer_type.iloc[0].replace('_', ' ')}")
        else:
            pick = hh_df["household_id"].iloc[0]
        hrow = hh_df[hh_df["household_id"] == pick].iloc[0]
        sel_hh, sel_meter = int(hrow["household_id"]), int(hrow["meter_id"])
        st.markdown(f"**Customer {int(hrow['external_customer_id'])}** · {hrow['customer_type'].replace('_', ' ')} · tariff *{hrow['tariff_scheme'].replace('_', ' ')}* · meter #{sel_meter}")

        # --- budget & alerts overview
        bud = qn(f"SELECT billing_year, billing_month, budget_kwh_limit, alert_threshold_pct, cumulative_kwh FROM HOUSEHOLD_BUDGETS WHERE household_id = {sel_hh} "
                 "ORDER BY billing_year DESC, billing_month DESC FETCH FIRST 3 ROWS ONLY")
        alerts = qn(f"SELECT alert_type, billing_year, billing_month, actual_pct, alert_message, created_at FROM BUDGET_ALERTS WHERE household_id = {sel_hh} ORDER BY alert_id DESC FETCH FIRST 6 ROWS ONLY")
        top_l, top_r = st.columns([1.1, 1])
        with top_l:
            st.markdown("##### Budget usage")
            if bud.empty:
                st.info("No budget yet. Set one below and the database will start watching it.")
            for r in bud.itertuples():
                pct = float(r.cumulative_kwh) / float(r.budget_kwh_limit) * 100
                st.progress(min(pct / 100, 1.0), text=f"{int(r.billing_year)}-{int(r.billing_month):02d}: {float(r.cumulative_kwh):.2f} of {float(r.budget_kwh_limit):.2f} kWh ({pct:.0f}%)")
        with top_r:
            st.markdown("##### Alerts raised by triggers & the forecast")
            if alerts.empty:
                st.markdown('<div class="alert info">No alerts. You are within budget.</div>', unsafe_allow_html=True)
            for r in alerts.itertuples():
                cls = "crit" if r.alert_type in ("BUDGET_EXCEEDED_100", "FORECAST_OVERRUN") else "warn"
                st.markdown(f'<div class="alert {cls}"><b>{r.alert_type.replace("_", " ").title()}</b> · {int(r.billing_year)}-{int(r.billing_month):02d}<br>{html.escape(str(r.alert_message))}</div>', unsafe_allow_html=True)

        st.divider()
        a, b = st.columns(2)
        with a:
            st.markdown("##### 1 · Monthly budget")
            with st.form("budget_form"):
                f1, f2 = st.columns(2)
                b_year = f1.number_input("Year", value=2026, min_value=2025, max_value=2027, step=1)
                b_month = f2.number_input("Month", value=11, min_value=1, max_value=12, step=1)
                b_kwh = f1.number_input("kWh limit", value=20.0, min_value=0.0, step=1.0, help="0 or negative is rejected by the database (ORA-20005).")
                b_rwf = f2.number_input("RWF limit", value=5000.0, min_value=0.0, step=100.0)
                b_pct = st.slider("Alert threshold (%)", 10, 100, 80)
                if st.form_submit_button("Save budget", type="primary", **_BTN_STRETCH):
                    try:
                        plsql_set_monthly_budget(active_username, sel_hh, int(b_year), int(b_month), float(b_kwh), float(b_rwf), float(b_pct))
                        st.success("Budget saved. The 80 % / 100 % alerts are now armed.")
                        st.rerun()
                    except Exception as exc:  # noqa: BLE001
                        show_rule_error(exc)
            st.markdown("##### 2 · Register an appliance")
            with st.form("appliance_form"):
                app_name = st.text_input("Appliance name", value="Inverter air conditioner")
                f1, f2 = st.columns(2)
                app_cat = f1.selectbox("Category", ["HVAC", "Lighting", "Kitchen", "Laundry", "Entertainment", "EV_Charger", "Other"])
                app_kw = f2.number_input("Rated kW", value=1.8, min_value=0.0, max_value=80.0, step=0.1, help="Rules: 0 < kW ≤ 50")
                if st.form_submit_button("Register appliance", **_BTN_STRETCH):
                    try:
                        app_id = plsql_register_appliance(active_username, sel_hh, app_name, app_cat, float(app_kw))
                        st.success(f"Appliance registered (#{app_id}).")
                    except Exception as exc:  # noqa: BLE001
                        show_rule_error(exc)
        with b:
            st.markdown("##### 3 · Submit a smart-meter reading")
            with st.form("meter_log_form"):
                f1, f2 = st.columns(2)
                log_date = f1.date_input("Date", value=dt.date(2026, 11, 20))
                log_hour = f2.number_input("Hour (0-23)", value=19, min_value=0, max_value=23, step=1)
                log_kwh = st.number_input("kWh consumed", value=3.5, step=0.5, help="Try -2 (ORA-20003), 99 (ORA-20003) or the same hour twice (ORA-20004).")
                log_beh = st.selectbox("Behavior", ["Low_Usage", "Moderate_Usage", "High_Usage", "Peak_Intensive_Usage"], index=1)
                if st.form_submit_button("Submit reading", type="primary", **_BTN_STRETCH):
                    ts = dt.datetime(log_date.year, log_date.month, log_date.day, int(log_hour))
                    try:
                        log_id = plsql_record_consumption_log(active_username, sel_meter, ts, float(log_kwh), 23.5, 62.0, log_beh)
                        st.success(f"Reading #{log_id} accepted. Budget totals and alerts were updated by the trigger.")
                        st.rerun()
                    except Exception as exc:  # noqa: BLE001
                        show_rule_error(exc)
            st.markdown("##### 4 · Bill & month-end forecast")
            with st.form("bill_gen_form"):
                f1, f2 = st.columns(2)
                f_yr = f1.number_input("Billing year", value=2026, min_value=2025, max_value=2027, step=1)
                f_mo = f2.number_input("Billing month", value=11, min_value=1, max_value=12, step=1)
                if st.form_submit_button("Compute tiered bill & forecast", **_BTN_STRETCH):
                    try:
                        bid, pkwh, pbill = plsql_generate_monthly_bill(active_username, sel_hh, int(f_yr), int(f_mo))
                        st.success(f"Bill #{bid}: projected month-end **{pkwh:,.2f} kWh** ≈ **{pbill:,.0f} RWF**.")
                        st.rerun()
                    except Exception as exc:  # noqa: BLE001
                        show_rule_error(exc)

        bills = qn(f"SELECT billing_year, billing_month, tier1_charge_rwf, tier2_charge_rwf, tier3_charge_rwf, total_kwh, total_bill_rwf, projected_eom_kwh, projected_eom_bill_rwf, bill_status "
                   f"FROM MONTHLY_BILLS WHERE household_id = {sel_hh} ORDER BY billing_year DESC, billing_month DESC")
        st.markdown("##### Bills")
        if bills.empty:
            st.caption("No bills yet - compute one above.")
        else:
            bills["period"] = bills["billing_year"].astype(int).astype(str) + "-" + bills["billing_month"].astype(int).astype(str).str.zfill(2)
            long = bills.melt(id_vars=["period"], value_vars=["tier1_charge_rwf", "tier2_charge_rwf", "tier3_charge_rwf"], var_name="tier", value_name="rwf")
            long["tier"] = long["tier"].map({"tier1_charge_rwf": "Tier 1", "tier2_charge_rwf": "Tier 2", "tier3_charge_rwf": "Tier 3"})
            c1, c2 = st.columns([1, 1.4])
            c1.altair_chart(altair_base(alt.Chart(long).mark_bar().encode(x=alt.X("period:N", title=None), y=alt.Y("rwf:Q", title="RWF"),
                            color=alt.Color("tier:N", scale=alt.Scale(range=[TEAL, AMBER, RED]), title=None), tooltip=["period", "tier", "rwf"]).properties(height=220)), **_STRETCH)
            c2.dataframe(bills.drop(columns=["billing_year", "billing_month"]).round(2), hide_index=True, **_STRETCH)

    _home()

# ============================================================================ BILLING & DATA QUALITY
with tab_bill:
    section("Tariff schedule", "progressive tiers in RWF per kWh", "doc")
    col_a, col_b = st.columns([1, 1.4])
    with col_a:
        st.caption("Billing officers and admins only - others will see ORA-20002.")
        with st.form("tariff_form"):
            t_scheme = st.selectbox("Tariff scheme", ["Flat", "Time_of_Use", "Peak_Valley", "Dynamic_Pricing"])
            t_tier = st.selectbox("Tier", [1, 2, 3])
            t_rate = st.number_input("New rate (RWF/kWh)", value=215.0, min_value=0.0, step=1.0)
            if st.form_submit_button("Update tariff", type="primary", **_BTN_STRETCH):
                try:
                    plsql_update_tariff_rate(active_username, t_scheme, int(t_tier), float(t_rate))
                    st.success("Tariff updated. Every future bill uses it, and the change was written to the audit history by a trigger.")
                    st.rerun()
                except Exception as exc:  # noqa: BLE001
                    show_rule_error(exc)
    with col_b:
        tt = qn("SELECT tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf FROM TARIFF_TIERS ORDER BY tariff_scheme, tier_number")
        st.dataframe(tt, hide_index=True, **_STRETCH)

    section("Data quality", "what was loaded and what was rejected", "db")
    etl = q("SELECT batch_name, source_file, status, total_staged_rows, valid_inserted_rows, standardized_rows, rejected_rows, missing_value_rejects, format_error_rejects, duplicate_rejects, outlier_rejects, unit_mismatch_rejects FROM ETL_BATCH_SUMMARY ORDER BY batch_id")
    st.dataframe(etl, hide_index=True, **_STRETCH)
    rej = q("SELECT rejection_code, rejection_reason, raw_customer_id, raw_timestamp, raw_consumption_kwh FROM ETL_REJECTION_LOG ORDER BY rejection_id")
    if not rej.empty:
        cnt = rej.groupby("rejection_code").size().reset_index(name="rows")
        c1, c2 = st.columns([1, 1.6])
        c1.altair_chart(altair_base(alt.Chart(cnt).mark_bar(color=RED, cornerRadiusEnd=4).encode(y=alt.Y("rejection_code:N", sort="-x", title=None), x=alt.X("rows:Q", title="Rejected rows"),
                        tooltip=["rejection_code", "rows"]).properties(height=200)), **_STRETCH)
        c2.dataframe(rej, hide_index=True, **_STRETCH)
        st.caption("Rejected rows are never discarded: each is stored with its raw values and the exact reason.")

# ============================================================================ ACCOUNTS & AUDIT
with tab_admin:
    section("Account governance", "admin only", "users")
    c1, c2 = st.columns([1, 1.5])
    with c1:
        with st.form("admin_user_form"):
            target_u = st.selectbox("Target user", users_df["username"].tolist(), index=list(users_df["username"]).index("suspended_user"))
            new_stat = st.selectbox("Account status", ["ACTIVE", "INACTIVE", "SUSPENDED"])
            new_role = st.selectbox("Role", ["CONSUMER", "BILLING_OFFICER", "ADMIN"])
            if st.form_submit_button("Apply change", type="primary", **_BTN_STRETCH):
                try:
                    plsql_set_user_status(active_username, target_u, new_stat, new_role)
                    st.success(f"{target_u} is now {new_role} / {new_stat}. The trigger recorded who changed it and when.")
                    st.rerun()
                except Exception as exc:  # noqa: BLE001
                    show_rule_error(exc)
    with c2:
        st.dataframe(qn("SELECT username, full_name, role_name, account_status FROM USERS WHERE username IN "
                        "('citizen_10001','citizen_10108','reg_officer1','daddy_admin','suspended_user','inactive_officer') ORDER BY role_name, username"), hide_index=True, **_STRETCH)
    section("Audit history", "tariffs, accounts and meter readings", "clock")
    st.dataframe(qn("SELECT audit_id, changed_at, table_name, record_pk, action_type, column_name, old_value, new_value, changed_by_username, change_reason "
                    "FROM AUDIT_HISTORY ORDER BY audit_id DESC FETCH FIRST 100 ROWS ONLY"), hide_index=True, **_STRETCH)

# ============================================================================ ASSISTANT
with tab_chat:
    head_l, head_r = st.columns([3, 1])
    with head_l:
        section("Ask your data", "answers computed from approved views", "chat")
        if llm["online"]:
            st.caption(f"Answers are computed from approved views; **{llm['model']}** (local Ollama) helps with wording and with questions the built-in engine does not recognise. "
                       "Any number it writes is verified against the data first.")
        else:
            st.caption("Ollama is not running, so the built-in engine answers. Every answer is still computed live from the approved views. "
                       "Start Ollama (`ollama serve`) to add natural-language phrasing.")
    with head_r:
        if st.button("Clear chat", icon=":material/delete:", **_BTN_STRETCH):
            st.session_state.update(chat_messages=[], chat_ctx=None, chat_evidence={})
            st.rerun()

    for k, v in (("chat_messages", []), ("chat_ctx", None), ("chat_evidence", {}), ("chat_pending", None)):
        st.session_state.setdefault(k, v)

    def _evidence(i: int) -> None:
        ev = st.session_state.chat_evidence.get(i)
        if not ev:
            return
        if ev.get("chart") is not None and ev.get("rows") is not None:
            render_chart(ev["rows"], ev["chart"])
        if ev.get("sql"):
            with st.expander("How this answer was produced"):
                st.caption(f"Route: **{ev.get('source')}**" + (" · AI-assisted wording" if ev.get("llm") else " · no AI wording needed"))
                st.code(ev["sql"], language="sql")
                if ev.get("rows") is not None and not ev["rows"].empty:
                    st.dataframe(ev["rows"], hide_index=True, **_STRETCH)

    if not st.session_state.chat_messages:
        with st.chat_message("assistant", avatar=":material/bolt:"):
            st.markdown("Hi! I'm your **Energy Assistant**. Ask about peak hours, EV impact, seasons, month-end forecasts, spikes, tariffs or data quality - or pick a question below.")

    for i, m in enumerate(st.session_state.chat_messages):
        with st.chat_message(m["role"], avatar=":material/bolt:" if m["role"] == "assistant" else ":material/person:"):
            st.markdown(m["content"])
            if m["role"] == "assistant":
                _evidence(i)

    last_follow = []
    if st.session_state.chat_messages and st.session_state.chat_messages[-1]["role"] == "assistant":
        last_follow = st.session_state.chat_evidence.get(len(st.session_state.chat_messages) - 1, {}).get("followups", [])
    options = last_follow if last_follow else SUGGESTIONS
    st.caption("Suggested questions" if not last_follow else "You could also ask")
    picked = st.pills("suggestions", options, selection_mode="single", label_visibility="collapsed", key=f"pills_{len(st.session_state.chat_messages)}")
    typed = st.chat_input("Ask about consumption, bills, forecasts, spikes, tariffs...")
    user_input = typed or picked
    if user_input:
        st.session_state.chat_messages.append({"role": "user", "content": user_input})
        with st.chat_message("user"):
            st.markdown(user_input)
        with st.chat_message("assistant", avatar=":material/bolt:"):
            with st.spinner("Reading the approved views..."):
                try:
                    res = chat_with_system(st.session_state.chat_messages, st.session_state.chat_ctx)
                    st.session_state.chat_ctx = res["context"]
                    answer = res["answer"]
                except Exception as exc:  # noqa: BLE001
                    res = {"sql": "", "rows": None, "chart": None, "followups": SUGGESTIONS[:3], "source": "error", "llm": False}
                    answer = f"Sorry, something went wrong while answering ({type(exc).__name__}). Please try again."
            st.session_state.chat_messages.append({"role": "assistant", "content": answer})
            st.session_state.chat_evidence[len(st.session_state.chat_messages) - 1] = {k: res.get(k) for k in ("sql", "rows", "chart", "followups", "source", "llm")}
        st.rerun()
