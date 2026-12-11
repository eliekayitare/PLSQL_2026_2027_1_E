import streamlit as st
from datetime import date, timedelta, datetime

from database import fetch_data, call_procedure


def submit_weekly_report(user):

    st.title("Submit Weekly Report")

    if user["role"] != "DATA_CLERK":
        st.error("Unauthorized access.")
        return

    facility = fetch_data("""
        SELECT facility_id, facility_name, status
        FROM health_facilities
        WHERE facility_id = :p_facility
    """, {"p_facility": int(user["facility_id"])})

    if facility.empty or facility.iloc[0]["STATUS"] != "ACTIVE":
        st.error("Your facility is not active.")
        return

    st.info(
        "Health Facility: " +
        facility.iloc[0]["FACILITY_NAME"]
    )

    diseases = fetch_data("""
        SELECT disease_id, disease_name
        FROM diseases
        ORDER BY disease_name
    """)

    options = dict(zip(
        diseases["DISEASE_NAME"],
        diseases["DISEASE_ID"]
    ))

    with st.form("weekly_report_form"):

        disease = st.selectbox(
            "Disease", list(options)
        )

        week_start = st.date_input(
            "Reporting Week",
            value=date.today() - timedelta(
                days=date.today().weekday()
            ),
            max_value=date.today()
        )

        col1, col2 = st.columns(2)

        suspected = col1.number_input(
            "Suspected Cases", min_value=0, step=1
        )

        confirmed = col2.number_input(
            "Confirmed Cases", min_value=0, step=1
        )

        recovered = col1.number_input(
            "Recovered Cases", min_value=0, step=1
        )

        deaths = col2.number_input(
            "Deaths", min_value=0, step=1
        )

        submitted = st.form_submit_button(
            "Submit Report"
        )

        if submitted:

            if recovered + deaths > confirmed:
                st.error(
                    "Recoveries and deaths cannot "
                    "exceed confirmed cases."
                )
                return

            try:
                call_procedure(
                    "pkg_reporting.submit_weekly_report",
                    [
                        int(user["facility_id"]),
                        int(options[disease]),
                        int(user["user_id"]),
                        datetime.combine(week_start, datetime.min.time()),
                        int(suspected),
                        int(confirmed),
                        int(deaths),
                        int(recovered)
                    ],
                    user_id=user["user_id"]
                )

                st.success(
                    "Weekly report submitted successfully."
                )

            except Exception as e:
                st.error(str(e))


def show_my_reports(user):

    st.title("My Weekly Reports")

    if user["role"] != "DATA_CLERK":
        st.error("Unauthorized access.")
        return

    reports = fetch_data("""
        SELECT
            w.report_id,
            d.disease_name,
            w.week_start,
            w.suspected_cases,
            w.confirmed_cases,
            w.recovered_cases,
            w.deaths,
            w.status,
            w.late_submission
        FROM weekly_reports w
        JOIN diseases d
            ON w.disease_id = d.disease_id
        WHERE w.submitted_by = :p_user_id
          AND w.facility_id = :p_facility
        ORDER BY w.week_start DESC
    """, {
        "p_user_id": int(user["user_id"]),
        "p_facility": int(user["facility_id"])
    })

    if reports.empty:
        st.info("No weekly reports submitted yet.")
        return

    col1, col2, col3 = st.columns(3)

    col1.metric("Total Reports", len(reports))

    col2.metric(
        "Pending",
        int((reports["STATUS"] == "PENDING").sum())
    )

    col3.metric(
        "Verified",
        int((reports["STATUS"] == "VERIFIED").sum())
    )

    st.dataframe(reports, hide_index=True)

    st.download_button(
        "Download Reports",
        reports.to_csv(index=False),
        "my_weekly_reports.csv",
        "text/csv"
    )