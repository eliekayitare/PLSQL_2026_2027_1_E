import streamlit as st

import common
import db

common.setup("Batches", "🥩")
user_id, role = common.require_login()
common.hero("🥩 Batches", "One batch at a time: its freshness, its history and what you may do with it.")


def batch_card(b):
    color = common.CLASS_COLORS.get(b.class_name, "#90a4ae")
    body = (common.batch_top(b, color)
            + f"<div class='cw-sub'>⏱️ {common.minutes_text(b.minutes_to_spoil)} &nbsp;·&nbsp; "
            f"📡 device {common.esc(b.device_serial)} &nbsp;·&nbsp; ⚖️ {common.esc(b.weight_kg)} kg</div>")
    common.card(f"{common.esc(b.batch_code)} · {common.esc(b.cut_type)}",
                f"📍 {common.esc(b.site_name)} ({common.esc(b.site_code)})", body, color)


def butcher_actions(b):
    sell, monitor, new = st.tabs(["💰 Sell", "📡 Monitoring", "➕ New batch"])
    with sell:
        kg = st.number_input("Weight sold (kg)", value=1.0, step=0.5, key="kg")
        st.caption("Spoiled beef cannot be sold (R7). Acceptable beef needs an inspector's approval first (R8).")
        if st.button(f"Sell {b.batch_code}", type="primary"):
            common.act("pkg_butcher.record_sale", [user_id, int(b.batch_id), kg])
    with monitor:
        devices = db.query("SELECT device_id, serial_no, site_code, status, monitoring_batch "
                           "FROM v_device_list ORDER BY serial_no")
        labels = {f"{d.serial_no} · {d.site_code} · {d.status}"
                  + (f" · watching {d.monitoring_batch}" if d.monitoring_batch else ""): int(d.device_id)
                  for d in devices.itertuples()}
        device = st.selectbox("E-nose device", list(labels))
        c1, c2 = st.columns(2)
        if c1.button("▶️ Start monitoring", width="stretch"):
            common.act("pkg_butcher.start_monitoring", [user_id, int(b.batch_id), labels[device]])
        if c2.button("⏹️ Stop monitoring", width="stretch"):
            common.act("pkg_butcher.end_monitoring", [user_id, int(b.batch_id)])
    with new:
        with st.form("register"):
            c1, c2 = st.columns(2)
            code = c1.text_input("Batch code", placeholder="B-0006")
            cut = c2.text_input("Cut type", placeholder="Sirloin")
            weight = c1.number_input("Weight (kg)", value=5.0, step=0.5)
            supplier = c2.text_input("Supplier (optional)")
            if st.form_submit_button("Register batch", type="primary"):
                common.act("pkg_butcher.register_batch", [user_id, code, cut, weight, supplier or None])


def inspector_actions(b):
    approve, hold, dispose = st.tabs(["✅ Approve sale", "⛔ Quarantine / release", "🗑️ Dispose"])
    with approve:
        note = st.text_input("Note (optional)", key="approve_note")
        st.caption("An approval lets an ACCEPTABLE batch be sold for a limited time (R8).")
        if st.button(f"Approve sale of {b.batch_code}", type="primary"):
            common.act("pkg_inspector.approve_sale", [user_id, int(b.batch_id), note or None])
    with hold:
        reason = st.text_input("Reason", key="hold_reason")
        c1, c2 = st.columns(2)
        if c1.button("⛔ Quarantine", width="stretch"):
            common.act("pkg_inspector.quarantine_batch", [user_id, int(b.batch_id), reason])
        if c2.button("↩️ Release", width="stretch"):
            common.act("pkg_inspector.release_batch", [user_id, int(b.batch_id), reason])
    with dispose:
        reason = st.text_input("Reason (rule R10: at least 10 characters)", key="dispose_reason")
        if st.button(f"Dispose of {b.batch_code}", type="primary"):
            common.act("pkg_inspector.dispose_batch", [user_id, int(b.batch_id), reason])


def history(code):
    st.markdown("**Decisions on this batch**")
    rows = db.query("SELECT decision_type, decided_by, decided_at, reason, weight_kg, valid_until "
                    "FROM v_decision_list WHERE batch_code = :c ORDER BY decision_id DESC", {"c": code})
    if rows.empty:
        st.caption("No decision yet.")
    for d in rows.itertuples():
        extra = f" · {d.weight_kg} kg" if d.weight_kg == d.weight_kg and d.weight_kg else ""
        until = f" · valid until {d.valid_until:%H:%M}" if d.valid_until is not None and d.valid_until == d.valid_until else ""
        st.markdown(f"<div class='cw-card' style='padding:8px 12px'>{common.badge(d.decision_type, '#00796b')}"
                    f"<b>{common.esc(d.decided_by)}</b> <span class='cw-sub'>{d.decided_at:%d %b %H:%M}{extra}{until}"
                    f"</span><div class='cw-sub'>{common.esc(d.reason)}</div></div>", unsafe_allow_html=True)
    common.caption_view("v_decision_list")


batches = db.query("SELECT * FROM v_batch_status WHERE is_reference = 'N' ORDER BY batch_code")
labels = {f"{b.batch_code} · {b.class_name or 'no class'} · {b.status}": i for i, b in enumerate(batches.itertuples())}
picked = st.selectbox("Batch", list(labels))
b = list(batches.itertuples())[labels[picked]]

left, right = st.columns([1.3, 1])
with left:
    batch_card(b)
    if role == "BUTCHER":
        butcher_actions(b)
    elif role == "INSPECTOR":
        inspector_actions(b)
    else:
        st.info("Butchers and inspectors act on batches. You can follow them here.")
with right:
    history(b.batch_code)

with st.expander("All batches"):
    st.dataframe(batches[["batch_code", "site_code", "cut_type", "weight_kg", "status", "class_name",
                          "last_tvc_est", "minutes_to_spoil", "device_serial"]], hide_index=True, width="stretch")
    common.caption_view("v_batch_status")
