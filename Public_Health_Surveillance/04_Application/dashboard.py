import streamlit as st
import plotly.express as px

from database import fetch_data


def show_overview():

    st.title("Public Health Intelligence")
    st.caption("Disease Surveillance & Outbreak Tracking System")

    stats = fetch_data("""
        SELECT
            (SELECT COUNT(*) FROM countries) AS countries,
            (SELECT COUNT(*) FROM diseases) AS diseases,
            (SELECT COUNT(*) FROM health_facilities) AS facilities,
            (SELECT COUNT(*) FROM surveillance_records) AS records,
            (SELECT COUNT(*) FROM outbreak_alerts) AS alerts,
            (SELECT COUNT(*) FROM disease_forecasts) AS forecasts
        FROM dual
    """).iloc[0]

    col1, col2, col3 = st.columns(3)

    col1.metric("Countries / Territories",
                f"{stats['COUNTRIES']:,}")

    col2.metric("Diseases",
                f"{stats['DISEASES']:,}")

    col3.metric("Health Facilities",
                f"{stats['FACILITIES']:,}")

    col4, col5, col6 = st.columns(3)

    col4.metric("Surveillance Records",
                f"{stats['RECORDS']:,}")

    col5.metric("Recorded Alerts",
                f"{stats['ALERTS']:,}")

    col6.metric("Disease Forecasts",
                f"{stats['FORECASTS']:,}")

    st.divider()

    left, right = st.columns(2)

    with left:

        alerts = fetch_data("""
            SELECT alert_level, COUNT(*) AS total
            FROM outbreak_alerts
            GROUP BY alert_level
        """)

        fig = px.pie(
            alerts,
            names="ALERT_LEVEL",
            values="TOTAL",
            title="Recorded Alerts by Severity",
            hole=0.45,
            color="ALERT_LEVEL",
            color_discrete_map={
                "CRITICAL": "#dc2626",
                "HIGH": "#f97316",
                "MEDIUM": "#eab308",
                "LOW": "#16a34a"
            }
        )

        st.plotly_chart(fig)

    with right:

        facilities = fetch_data("""
            SELECT c.country_name,
                   COUNT(*) AS total
            FROM health_facilities f
            JOIN countries c
                ON f.country_id = c.country_id
            GROUP BY c.country_name
            ORDER BY total DESC
            FETCH FIRST 10 ROWS ONLY
        """)

        fig = px.bar(
            facilities,
            x="TOTAL",
            y="COUNTRY_NAME",
            orientation="h",
            title="Top 10 Countries by Registered Facilities",
            color_discrete_sequence=["#168b91"]
        )

        fig.update_yaxes(autorange="reversed")

        st.plotly_chart(fig)

    st.info(
        "Historical alerts are analytical indicators, "
        "not confirmed current outbreaks. "
        "Forecasts are experimental estimates."
    )