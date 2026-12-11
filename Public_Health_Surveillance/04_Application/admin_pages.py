import streamlit as st

from database import (
    fetch_data,
    execute_query,
    call_procedure
)


def health_facilities(user):

    st.title("Health Facility Management")

    if user["role"] != "ADMIN":
        st.error("Unauthorized access.")
        return

    search = st.text_input("Search Facility Name")

    facilities = fetch_data("""
        SELECT f.facility_id,
               f.facility_name,
               c.country_name,
               f.ownership,
               f.status
        FROM health_facilities f
        JOIN countries c
            ON f.country_id = c.country_id
        WHERE UPPER(f.facility_name)
              LIKE UPPER(:p_search)
        ORDER BY f.facility_name
        FETCH FIRST 500 ROWS ONLY
    """, {"p_search": "%" + search + "%"})

    st.dataframe(facilities, hide_index=True)

    if facilities.empty:
        return

    st.subheader("Update Facility Status")

    facility_id = st.selectbox(
        "Facility ID",
        facilities["FACILITY_ID"].tolist()
    )

    status = st.selectbox(
        "New Status", ["ACTIVE", "INACTIVE"]
    )

    if st.button("Update Facility"):

        try:
            call_procedure(
                "pkg_administration.update_facility_status",
                [int(facility_id), status],
                user_id=user["user_id"]
            )

            st.success("Facility status updated.")

        except Exception as e:
            st.error(str(e))


def user_management(user):

    st.title("User Management")

    if user["role"] != "ADMIN":
        st.error("Unauthorized access.")
        return

    users = fetch_data("""
        SELECT u.user_id,
               u.full_name,
               u.username,
               r.role_name,
               u.facility_id,
               u.status
        FROM app_users u
        JOIN user_roles r
            ON u.role_id = r.role_id
        ORDER BY u.user_id
    """)

    st.dataframe(users, hide_index=True)

    st.subheader("Manage Account Status")

    other_users = users[
        users["USER_ID"] != int(user["user_id"])
    ]

    if other_users.empty:
        return

    options = dict(zip(
        other_users["USERNAME"],
        other_users["USER_ID"]
    ))

    username = st.selectbox(
        "Select User", list(options)
    )

    status = st.selectbox(
        "Account Status",
        ["ACTIVE", "INACTIVE", "LOCKED"]
    )

    if st.button("Update Account"):

        try:
            execute_query("""
                UPDATE app_users
                SET status = :p_status
                WHERE user_id = :p_user_id
                  AND user_id <> :p_admin
            """, {
                "p_status": status,
                "p_user_id": int(options[username]),
                "p_admin": int(user["user_id"])
            }, user_id=user["user_id"])

            st.success("Account status updated.")

        except Exception as e:
            st.error(str(e))


def audit_logs(user):

    st.title("System Audit Logs")

    if user["role"] != "ADMIN":
        st.error("Unauthorized access.")
        return

    logs = fetch_data("""
        SELECT a.audit_id,
               u.username,
               a.database_user,
               a.table_name,
               a.action_type,
               a.record_id,
               DBMS_LOB.SUBSTR(
                   a.old_value, 1000, 1
               ) AS old_value,
               DBMS_LOB.SUBSTR(
                   a.new_value, 1000, 1
               ) AS new_value,
               a.action_date
        FROM audit_logs a
        LEFT JOIN app_users u
            ON a.user_id = u.user_id
        ORDER BY a.action_date DESC
        FETCH FIRST 500 ROWS ONLY
    """)

    if logs.empty:
        st.info("No audit records available yet.")
    else:
        st.dataframe(logs, hide_index=True)