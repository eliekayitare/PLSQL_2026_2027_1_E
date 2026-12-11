import streamlit as st

import common
import db

common.setup("Admin", "🛠️")
user_id, role = common.require_login()
common.hero("🛠️ Admin", "People, data and history. Only the ADMIN role may change things here.")

ROLES = ["ADMIN", "TECHNICIAN", "BUTCHER", "INSPECTOR"]
is_admin = role == "ADMIN"


def users_tab():
    users = db.query("SELECT * FROM v_user_list ORDER BY user_id")
    columns = st.columns(3)
    for i, u in enumerate(users.itertuples()):
        with columns[i % 3]:
            login = u.last_login_at.strftime("%d %b %H:%M") if u.last_login_at is not None and u.last_login_at == u.last_login_at else "never"
            common.card(f"{common.ROLE_ICONS.get(u.role_code, '👤')} {common.esc(u.username)}",
                        f"{common.esc(u.full_name)} · site {common.esc(u.site_code)}",
                        f"<div style='margin-top:6px'>{common.badge(u.role_code, '#00796b')}{common.badge(u.status)}</div>"
                        f"<div class='cw-sub'>last login {login}</div>",
                        common.STATUS_COLORS.get(u.status, "#90a4ae"))
            if is_admin:
                c1, c2 = st.columns(2)
                new = "INACTIVE" if u.status == "ACTIVE" else "ACTIVE"
                if c1.button(f"Set {new}", key=f"s{u.user_id}", width="stretch"):
                    common.act("pkg_admin.set_user_status", [user_id, int(u.user_id), new])
                with c2.popover("Change role", width="stretch"):
                    new_role = st.selectbox("New role", ROLES, key=f"r{u.user_id}")
                    if st.button("Save role", key=f"rb{u.user_id}"):
                        common.act("pkg_admin.change_role", [user_id, int(u.user_id), new_role])
    common.caption_view("v_user_list")
    if is_admin:
        with st.form("new_user"):
            st.markdown("**➕ Create a user**")
            c1, c2 = st.columns(2)
            username = c1.text_input("Username")
            full_name = c2.text_input("Full name")
            email = c1.text_input("Email")
            password = c2.text_input("Password", type="password")
            new_role = c1.selectbox("Role", ROLES)
            site = c2.text_input("Site code (butchers only, e.g. KIM-01)")
            if st.form_submit_button("Create user", type="primary"):
                common.act("pkg_admin.create_user",
                           [user_id, username, full_name, email, password, new_role, site or None])


def data_tab():
    if is_admin:
        c1, c2, c3 = st.columns(3)
        with c1.container(border=True):
            st.markdown("**📥 Load the real CSV**")
            st.caption("beef_quality_4_classes.csv: cursor + BULK COLLECT + FORALL; bad rows kept with a reason.")
            if st.button("Run the load", type="primary", width="stretch"):
                with st.spinner("Loading 20,815 rows..."):
                    common.act("pkg_load.run_load", [user_id, "N"])
        with c2.container(border=True):
            st.markdown("**🧪 Load the TEST file**")
            st.caption("bad_rows.csv: one bad row per check. Writes no readings, only the report and rejects.")
            if st.button("Run the test load", width="stretch"):
                common.act("pkg_load.run_load", [user_id, "Y"])
        with c3.container(border=True):
            st.markdown("**🔮 Train the prediction**")
            st.caption("Time trend vs sensor regression on the same test minutes; the lower MAE becomes active.")
            if st.button("Train and compare", width="stretch"):
                common.act("pkg_predict.train_and_evaluate", [user_id])
    st.markdown("**Load runs**")
    for r in db.query("SELECT * FROM v_load_runs ORDER BY load_run_id DESC").itertuples():
        color = "#2e7d32" if r.status == "DONE" else "#c62828"
        common.card(f"Run {r.load_run_id} · {common.esc(r.file_name)}", f"{r.started_at:%d %b %Y %H:%M}",
                    f"<div style='margin-top:6px'>{common.badge(r.status, color)}</div>"
                    f"<div>read <b>{r.rows_read:,}</b> · loaded <b>{r.rows_loaded:,}</b> · rejected "
                    f"<b>{r.rows_rejected:,}</b> · SENSOR_ZERO {r.rows_zero_flag:,} · SPIKE {r.rows_spike_flag:,}</div>"
                    f"<div class='cw-sub'>{common.esc(r.message)}</div>", color)
    common.caption_view("v_load_runs")


def history_tab():
    rows = db.query("SELECT * FROM v_audit_recent ORDER BY audit_id DESC FETCH FIRST 40 ROWS ONLY")
    for a in rows.itertuples():
        change = ""
        if a.old_value or a.new_value:
            change = f" · {common.esc(a.old_value)} → <b>{common.esc(a.new_value)}</b>"
        st.markdown(f"<div class='cw-card' style='padding:8px 12px'>"
                    f"<span class='cw-sub'>{a.changed_at:%d %b %H:%M:%S}</span> &nbsp;"
                    f"<b>{common.esc(a.changed_by)}</b> {common.badge(a.action, '#00796b')}"
                    f"{common.esc(a.table_name)} #{common.esc(a.record_id)}{change}"
                    f"<div class='cw-sub'>{common.esc(a.note) if a.note else ''}</div></div>",
                    unsafe_allow_html=True)
    common.caption_view("v_audit_recent (filled by the 5 audit triggers and pkg_security.write_audit)")


if not is_admin:
    st.info("You can look, but only the ADMIN role may change users, run the load or train the model.")
users, data, hist = st.tabs(["👥 Users", "📥 Data and model", "📜 History"])
with users:
    users_tab()
with data:
    data_tab()
with hist:
    history_tab()
