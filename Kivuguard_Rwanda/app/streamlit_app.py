from dashboard import (
    overview,
    weather_monitoring,
    methane_analysis,
    fish_production,
    enforcement_statistics,
    predictive_analytics
)

import streamlit as st
from authentication import login, logout

from operations import (
    fishing_operations,
    enforcement_operations,
    emergency_management
)
from chatbot import render_chatbot

st.set_page_config(
    page_title="KivuGuard Rwanda",
    page_icon="🌊",
    layout="wide"
)

if "authenticated" not in st.session_state:
    st.session_state.authenticated = False


def login_page():

    left, center, right = st.columns([1, 2, 1])

    with center:

        st.title("🌊 KivuGuard Rwanda")

        st.subheader(
            "Lake Kivu Intelligence System"
        )

        st.caption(
            "Environmental monitoring and fisheries management"
        )

        with st.form("login_form"):

            username = st.text_input("Username")

            password = st.text_input(
                "Password",
                type="password"
            )

            submitted = st.form_submit_button(
                "Sign In",
                width="stretch"
            )

        if submitted:

            if not username or not password:
                st.warning("Enter your username and password.")

            elif login(username, password):
                st.rerun()

            else:
                st.error("Login failed. Check your credentials.")


def dashboard():

    connection = st.session_state.connection

    try:
        with connection.cursor() as cursor:
            cursor.callproc(
                "KIVUGUARD.PKG_SECURITY.REQUIRE_LOGIN"
            )
    except Exception:
        st.error("Session unavailable. Please sign in again.")
        if st.button("Return to Login"):
            logout()
        return

    role = st.session_state.role

    pages = {
        "🏠 Overview": overview,
        "🌦️ Weather Monitoring": weather_monitoring,
        "🧪 Methane Analysis": methane_analysis,
        "🐟 Fish Production": fish_production,
        "🛡️ Enforcement Statistics": enforcement_statistics,
        "📈 Predictive Analytics": predictive_analytics
    }

    if role in ["FISHERMAN", "OFFICER"]:

        pages["🎣 Fishing Operations"] = fishing_operations

        pages["🚨 Emergency Management"] = emergency_management

    if role in ["FISHERMAN", "OFFICER", "ADMIN"]:

        pages["⚖️ Enforcement Operations"] = enforcement_operations

    with st.sidebar:

        st.title("🌊 KivuGuard")
        st.caption("RWANDA INTELLIGENCE SYSTEM")

        st.write("Welcome,", st.session_state.username)

        st.info(role)

        st.divider()

        page = st.radio(
            "Navigation",
            list(pages.keys())
        )

        st.divider()

        if st.button("Logout", use_container_width=True):
            logout()

    pages[page]()

    render_chatbot()

if st.session_state.authenticated:
    dashboard()
else:
    login_page()