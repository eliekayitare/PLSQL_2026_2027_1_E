
import streamlit as st

from admin_pages import (
    health_facilities,
    user_management,
    audit_logs
)

from clerk_pages import (
    submit_weekly_report,
    show_my_reports
)

from epidemiologist_pages import (
    disease_surveillance,
    outbreak_alerts,
    disease_forecasting,
    weekly_reports
)

from auth import authenticate
from database import fetch_data
from styles import apply_styles
from dashboard import show_overview
from ai_page import show_ai_assistant


st.set_page_config(
    page_title="PHDS Intelligence System",
    page_icon="🏥",
    layout="wide",
    initial_sidebar_state="expanded"
)

apply_styles()


if "user" not in st.session_state:
    st.session_state.user = None


def login_page():

    left, center, right = st.columns([1, 1.5, 1])

    with center:

        st.title("🏥 PHDS")

        st.subheader(
            "Public Health Disease Surveillance"
        )

        st.caption(
            "Sign in to access the surveillance system."
        )

        with st.form("login_form"):

            username = st.text_input("Username")

            password = st.text_input(
                "Password",
                type="password"
            )

            submitted = st.form_submit_button(
                "Sign In",
                use_container_width=True
            )

            if submitted:

                user = authenticate(username, password)

                if user:

                    st.session_state.user = user
                    st.rerun()

                else:

                    st.error(
                        "Invalid credentials or inactive account."
                    )


if st.session_state.user is None:

    login_page()

else:

    user = st.session_state.user

    account = fetch_data("""
        SELECT u.status, r.role_name, u.facility_id
        FROM app_users u
        JOIN user_roles r
            ON u.role_id = r.role_id
        WHERE u.user_id = :p_user_id
    """, {
        "p_user_id": int(user["user_id"])
    })

    if account.empty or account.iloc[0]["STATUS"] != "ACTIVE":

        st.session_state.user = None
        st.rerun()

    user["role"] = account.iloc[0]["ROLE_NAME"]

    user["facility_id"] = account.iloc[0]["FACILITY_ID"]

    role = user["role"]

    menus = {

        "ADMIN": [
            "Overview",
            "Health Facilities",
            "User Management",
            "Audit Logs",
            "AI Assistant"
        ],

        "DATA_CLERK": [
            "Overview",
            "Submit Weekly Report",
            "My Reports"
        ],

        "EPIDEMIOLOGIST": [
            "Overview",
            "Disease Surveillance",
            "Outbreak Alerts",
            "Disease Forecasting",
            "Weekly Reports",
            "AI Assistant"
        ]
    }

    if role not in menus:

        st.error("Unauthorized role.")
        st.stop()

    with st.sidebar:

        st.title("🏥 PHDS")

        st.caption("Public Health Intelligence")

        st.divider()

        st.write(user["full_name"])

        st.write(role.replace("_", " "))

        st.divider()

        page = st.radio(
            "Navigation",
            menus[role]
        )

        st.divider()

        if st.button(
            "Logout",
            use_container_width=True
        ):

            st.session_state.user = None
            st.rerun()

    if page == "Overview":

        show_overview()

    elif page == "AI Assistant":

        show_ai_assistant(user)

    elif role == "ADMIN":

        if page == "Health Facilities":

            health_facilities(user)

        elif page == "User Management":

            user_management(user)

        elif page == "Audit Logs":

            audit_logs(user)

    elif role == "DATA_CLERK":

        if page == "Submit Weekly Report":

            submit_weekly_report(user)

        elif page == "My Reports":

            show_my_reports(user)

    elif role == "EPIDEMIOLOGIST":

        if page == "Disease Surveillance":

            disease_surveillance()

        elif page == "Outbreak Alerts":

            outbreak_alerts()

        elif page == "Disease Forecasting":

            disease_forecasting()

        elif page == "Weekly Reports":

            weekly_reports(user)
