import plotly.express as px
import streamlit as st

import common
import db

common.setup("Alerts", "🚨")
user_id, role = common.require_login()
common.hero("🚨 Alerts", "Raised automatically by the database when a reading crosses a limit.")

ICONS = {"SPOILED": "☣️", "CLASS_UP": "📈", "HIGH_TEMP": "🌡️", "SENSOR_FAULT": "📡", "PREDICTED_SPOIL": "⏱️"}


def alert_card(a):
    color = common.STATUS_COLORS.get(a.severity, "#90a4ae")
    note = f"<div class='cw-sub'>📝 {common.esc(a.close_note)}</div>" if a.close_note else ""
    common.card(f"{ICONS.get(a.alert_type, '🔔')} {common.esc(a.alert_type)} · {common.esc(a.batch_code)}",
                f"{a.created_at:%d %b %H:%M} · 📍 {common.esc(a.site_code)}",
                f"<div style='margin:6px 0'>{common.badge(a.severity)}{common.badge(a.status)}</div>"
                f"<div>{common.esc(a.message)}</div>{note}", color)
    if a.status == "CLOSED":
        return
    if role == "BUTCHER" and a.status == "OPEN":
        if st.button("👍 Acknowledge", key=f"ack{a.alert_id}"):
            common.act("pkg_butcher.acknowledge_alert", [user_id, int(a.alert_id)])
    if role == "INSPECTOR":
        c1, c2 = st.columns([3, 1])
        note = c1.text_input("Closing note", key=f"note{a.alert_id}", label_visibility="collapsed",
                             placeholder="Closing note (a CRITICAL alert needs 10+ characters)")
        if c2.button("✔️ Close", key=f"close{a.alert_id}", width="stretch"):
            common.act("pkg_inspector.close_alert", [user_id, int(a.alert_id), note])


summary = db.query("SELECT * FROM v_q6_alert_summary")
k1, k2, k3 = st.columns(3)
common.kpi(k1, "alerts raised", int(summary.total_alerts.sum()) if not summary.empty else 0)
common.kpi(k2, "still open", int(summary.still_open.sum()) if not summary.empty else 0)
common.kpi(k3, "acknowledged", int(summary.acknowledged.sum()) if not summary.empty else 0)
st.write("")

left, right = st.columns([1.5, 1])
with left:
    show = st.segmented_control("Show", ["OPEN", "ACKNOWLEDGED", "CLOSED", "ALL"], default="OPEN")
    where = "" if show in (None, "ALL") else " WHERE status = :s"
    params = {} if not where else {"s": show}
    alerts = db.query("SELECT * FROM v_alert_list" + where + " ORDER BY alert_id DESC", params)
    if alerts.empty:
        st.success("Nothing here.")
    for a in alerts.itertuples():
        alert_card(a)
    common.caption_view("v_alert_list")
with right:
    st.markdown("**Alerts by type (Q6)**")
    if not summary.empty:
        fig = px.bar(summary, x="total_alerts", y="alert_type", color="severity", orientation="h",
                     color_discrete_map=common.STATUS_COLORS, text="total_alerts")
        fig.update_layout(height=300, margin=dict(l=10, r=10, t=10, b=10), plot_bgcolor="white",
                          yaxis_title="", xaxis_title="alerts")
        st.plotly_chart(fig, width="stretch")
    common.caption_view("v_q6_alert_summary")
    st.caption("Who can do what: butchers acknowledge, inspectors close. SOLD or DISPOSED batches close "
               "their alerts automatically (trigger trg_decision_status).")
