import plotly.graph_objects as go
import streamlit as st

import common
import db

common.setup("Readings", "🔧")
user_id, role = common.require_login()
common.hero("🔧 Readings and devices", "Send a reading from an e-nose and see the batch's freshness change.")

SENSORS = ["MQ2", "MQ3", "MQ4", "MQ5", "MQ135", "MQ136", "MQ137", "MQ138"]
DEFAULTS = [580, 300, 20, 1400, 20, 200, 600, 40]
FLAG_COLORS = {"OK": "#2e7d32", "SPIKE": "#c62828", "SENSOR_ZERO": "#ef6c00"}


def trend(batch_code):
    rows = db.query("SELECT minute_no, tvc_est, mq135, quality_flag, class_name, temperature_c, humidity_pct "
                    "FROM v_recent_readings WHERE batch_code = :b ORDER BY minute_no", {"b": batch_code})
    classes = db.query("SELECT class_name, tvc_min, tvc_max FROM v_class_list ORDER BY class_id")
    fig = go.Figure()
    common.class_bands(fig, classes)
    fig.add_trace(go.Scatter(x=rows.minute_no, y=rows.tvc_est, mode="lines+markers", name="estimated TVC",
                             marker=dict(size=10, color=[FLAG_COLORS.get(f, "#607d8b") for f in rows.quality_flag])))
    fig.update_layout(height=300, margin=dict(l=10, r=80, t=10, b=10), yaxis_range=[2, 8], plot_bgcolor="white",
                      xaxis_title="minute", yaxis_title="TVC", showlegend=False)
    st.plotly_chart(fig, width="stretch")
    st.caption("Dot colour = quality flag: green OK, red SPIKE (not classified, rule R6), orange SENSOR_ZERO.")
    common.caption_view("v_recent_readings + v_class_list")
    for r in rows.sort_values("minute_no", ascending=False).head(6).itertuples():
        color = common.CLASS_COLORS.get(r.class_name, "#90a4ae")
        tvc = "-" if r.tvc_est != r.tvc_est else f"{r.tvc_est:.2f}"
        st.markdown(f"<div class='cw-card' style='--c:{color};padding:8px 12px'><b>minute {r.minute_no}</b> "
                    f"&nbsp;TVC <b>{tvc}</b> {common.badge(r.class_name or 'NO CLASS', color)}"
                    f"{common.badge(r.quality_flag, FLAG_COLORS.get(r.quality_flag))}"
                    f"<span class='cw-sub'> 🌡️ {r.temperature_c} C · 💧 {r.humidity_pct}% · MQ135 {r.mq135}</span></div>",
                    unsafe_allow_html=True)


def reading_form(session):
    next_min = db.value("SELECT pkg_lookup.next_minute(:b) FROM dual", {"b": session.batch_code})
    with st.form("reading"):
        st.markdown("**🌡️ Climate**")
        c1, c2, c3 = st.columns(3)
        minute = c1.number_input("Minute", value=int(next_min or 1), step=1)
        temp = c2.number_input("Temperature (C)", value=22.0)
        hum = c3.number_input("Humidity (%)", value=75.0)
        st.markdown("**👃 Gas sensors (raw values 0-4095)**")
        cols = st.columns(4)
        values = [cols[i % 4].number_input(s, value=float(d), key=s) for i, (s, d) in enumerate(zip(SENSORS, DEFAULTS))]
        st.caption("Try humidity 140 to see rule R4 refuse it.")
        if st.form_submit_button("📤 Submit reading", type="primary"):
            common.act("pkg_technician.submit_reading",
                       [user_id, int(session.session_id), minute, temp, hum] + values)


def device_cards():
    devices = db.query("SELECT * FROM v_device_list ORDER BY serial_no")
    columns = st.columns(3)
    for i, d in enumerate(devices.itertuples()):
        with columns[i % 3]:
            watching = f"watching {common.esc(d.monitoring_batch)}" if d.monitoring_batch else "free"
            calibrated = d.last_calibrated_at.strftime("%d %b %Y") if d.last_calibrated_at is not None else "never"
            common.card(f"📡 {common.esc(d.serial_no)}", f"📍 {common.esc(d.site_code)} · {watching}",
                        f"<div style='margin-top:6px'>{common.badge(d.status)}</div>"
                        f"<div class='cw-sub'>calibrated {calibrated}</div>",
                        common.STATUS_COLORS.get(d.status, "#90a4ae"))
            if role == "TECHNICIAN":
                c1, c2 = st.columns(2)
                if c1.button("Calibrate", key=f"cal{d.device_id}", width="stretch"):
                    common.act("pkg_technician.calibrate_device", [user_id, int(d.device_id)])
                new = "FAULTY" if d.status == "ACTIVE" else "ACTIVE"
                if c2.button(f"Set {new}", key=f"st{d.device_id}", width="stretch"):
                    common.act("pkg_technician.set_device_status", [user_id, int(d.device_id), new])
    common.caption_view("v_device_list")
    if role == "TECHNICIAN":
        with st.form("device"):
            st.markdown("**➕ Register a new device**")
            c1, c2 = st.columns(2)
            serial = c1.text_input("Serial number", placeholder="ENOSE-07")
            site = c2.text_input("Site code", placeholder="KIM-01")
            if st.form_submit_button("Register device"):
                common.act("pkg_technician.register_device", [user_id, serial, site, None])


readings_tab, devices_tab = st.tabs(["📥 Readings", "📡 Devices"])
with readings_tab:
    sessions = db.query("SELECT session_id, batch_code, serial_no, reading_count, last_minute "
                        "FROM v_open_sessions ORDER BY batch_code")
    if sessions.empty:
        st.info("No batch is being monitored right now.")
    else:
        labels = {f"{s.batch_code} on {s.serial_no} ({s.reading_count} readings)": s for s in sessions.itertuples()}
        session = labels[st.selectbox("Monitoring session", list(labels))]
        left, right = st.columns([1, 1.2])
        with left:
            if role == "TECHNICIAN":
                reading_form(session)
            else:
                st.info("Only technicians submit readings. Here you can follow the batch.")
        with right:
            st.markdown(f"**{session.batch_code}: estimated TVC by minute**")
            trend(session.batch_code)
with devices_tab:
    device_cards()
