import plotly.express as px
import plotly.graph_objects as go
import streamlit as st

import common
import db

common.setup("Dashboard", "📊")
user_id, role = common.require_login()
common.hero("📊 Dashboard", "What is happening now: every batch, its freshness and what to act on first.")

batches = db.query(
    "SELECT batch_code, site_code, site_name, cut_type, weight_kg, status, class_name, "
    "last_tvc_est, minutes_to_spoil, device_serial "
    "FROM v_batch_status WHERE is_reference = 'N' ORDER BY batch_code")
risk = db.query("SELECT * FROM v_q5_batches_at_risk")
alerts = db.query("SELECT alert_id, batch_code, alert_type, severity, status, message, created_at "
                  "FROM v_alert_list WHERE status = 'OPEN' ORDER BY created_at DESC")
classes = db.query("SELECT class_name, tvc_min, tvc_max FROM v_class_list ORDER BY class_id")
spoiled_from = float(classes.loc[classes.class_name == "SPOILED", "tvc_min"].iloc[0])

k1, k2, k3, k4 = st.columns(4)
common.kpi(k1, "batches", len(batches))
common.kpi(k2, "being monitored now", int((batches["status"] == "MONITORING").sum()))
common.kpi(k3, "batches at risk (view v_q5)", len(risk))
common.kpi(k4, "open alerts", len(alerts))
st.write("")

st.subheader("Batches")
columns = st.columns(3)
for i, b in enumerate(batches.itertuples()):
    color = common.CLASS_COLORS.get(b.class_name, "#90a4ae")
    tvc = common.tvc_text(b.last_tvc_est)
    filled = 0 if tvc == "-" else min(100, int(b.last_tvc_est / spoiled_from * 100))
    body = (common.batch_top(b, color)
            + f"<div class='cw-bar' style='--c:{color}'><span style='width:{filled}%'></span></div>"
            f"<div class='cw-sub' style='margin-top:6px'>⏱️ {common.minutes_text(b.minutes_to_spoil)}"
            f" &nbsp;·&nbsp; 📡 {common.esc(b.device_serial)}</div>")
    with columns[i % 3]:
        common.card(f"{common.esc(b.batch_code)} · {common.esc(b.cut_type)} ({common.esc(b.weight_kg)} kg)",
                    f"📍 {common.esc(b.site_name)}", body, color)
common.caption_view("v_batch_status")
st.caption(f"The bar fills up as the TVC approaches {spoiled_from:g}, where beef becomes SPOILED (view v_class_list).")

left, right = st.columns([1.6, 1])
with left:
    st.subheader("TVC of each batch, reading by reading")
    readings = db.query("SELECT batch_code, minute_no, tvc_est FROM v_recent_readings "
                        "WHERE tvc_est IS NOT NULL ORDER BY batch_code, minute_no")
    fig = go.Figure()
    common.class_bands(fig, classes)
    for code, part in readings.groupby("batch_code"):
        fig.add_trace(go.Scatter(x=part.minute_no, y=part.tvc_est, mode="lines+markers", name=code))
    fig.update_layout(height=360, margin=dict(l=10, r=80, t=10, b=10), xaxis_title="minute of monitoring",
                      yaxis_title="estimated TVC (log CFU/g)", yaxis_range=[2, 8], plot_bgcolor="white")
    st.plotly_chart(fig, width="stretch")
    common.caption_view("v_recent_readings + v_class_list")
with right:
    st.subheader("Batches by class")
    by_class = batches.dropna(subset=["class_name"]).groupby("class_name").size().reset_index(name="batches")
    pie = px.pie(by_class, names="class_name", values="batches", hole=0.55, color="class_name",
                 color_discrete_map=common.CLASS_COLORS)
    pie.update_layout(height=360, margin=dict(l=10, r=10, t=10, b=10), legend_orientation="h")
    st.plotly_chart(pie, width="stretch")
    common.caption_view("v_batch_status")

left, right = st.columns(2)
with left:
    st.subheader("⏱️ Sell or act first")
    for r in risk.itertuples():
        color = common.CLASS_COLORS.get(r.class_name, "#90a4ae")
        st.markdown(f"<div class='cw-card' style='--c:{color};padding:10px 14px'>"
                    f"<b>{common.esc(r.batch_code)}</b> {common.badge(r.class_name, color)} "
                    f"{common.badge(r.status)}<span style='float:right'><b>"
                    f"{common.minutes_text(r.minutes_to_spoil)}</b></span></div>", unsafe_allow_html=True)
    common.caption_view("v_q5_batches_at_risk")
with right:
    st.subheader("🚨 Open alerts")
    if alerts.empty:
        st.success("No open alerts.")
    for a in alerts.head(6).itertuples():
        st.markdown(f"<div class='cw-card' style='--c:{common.STATUS_COLORS.get(a.severity, '#90a4ae')};"
                    f"padding:10px 14px'>{common.badge(a.severity)}<b>{common.esc(a.alert_type)}</b>"
                    f" · {common.esc(a.batch_code)}<div class='cw-sub'>{common.esc(a.message)}</div></div>",
                    unsafe_allow_html=True)
    st.page_link("pages/4_Alerts.py", label="Open the Alerts page", icon="🚨")
    common.caption_view("v_alert_list")
