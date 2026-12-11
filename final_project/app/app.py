import streamlit as st

import common
import db

common.setup("Log in")

PAGES = [
    ("pages/1_Dashboard.py", "Dashboard", "📊", "Batches by class, alerts and what to sell first"),
    ("pages/2_Batches.py", "Batches", "🥩", "Register, monitor, sell, approve, quarantine, dispose"),
    ("pages/3_Readings.py", "Readings", "🔧", "Submit e-nose readings and manage devices"),
    ("pages/4_Alerts.py", "Alerts", "🚨", "Open alerts: acknowledge or close them"),
    ("pages/5_Insights.py", "Insights", "📈", "The answers, the findings and the prediction"),
    ("pages/6_Ask_ColdWatch.py", "Ask ColdWatch", "💬", "Chat with the read-only assistant"),
    ("pages/7_Admin.py", "Admin", "🛠️", "Users, data load, model training, history"),
]

common.hero("🥩 ColdWatch",
            "Beef freshness monitoring: an electronic nose, an Oracle PL/SQL database and clear rules.")

if "user_id" in st.session_state:
    user_id, role = common.require_login()
    st.subheader(f"Welcome, {st.session_state.username}")
    columns = st.columns(3)
    for i, (path, label, icon, text) in enumerate(PAGES):
        with columns[i % 3].container(border=True):
            st.page_link(path, label=label, icon=icon)
            st.caption(text)
    st.stop()

left, middle, right = st.columns([1, 1.3, 1])
with middle:
    with st.container(border=True):
        st.markdown("#### 🔑 Log in")
        with st.form("login"):
            username = st.text_input("Username", placeholder="your username")
            password = st.text_input("Password", type="password")
            submitted = st.form_submit_button("Log in", type="primary", width="stretch")

    if submitted:
        ok, user_id, role = db.login(username, password)
        if ok:
            st.session_state.user_id = user_id
            st.session_state.role = role
            st.session_state.username = username.strip().lower()
            st.rerun()
        else:
            st.error(user_id, icon="⛔")

    st.caption("Every button calls a PL/SQL procedure. Errors come from PL/SQL word for word.")
