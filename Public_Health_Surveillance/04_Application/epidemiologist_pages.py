import streamlit as st
import plotly.express as px

from database import fetch_data, execute_query


# ==========================================
# 1. DISEASE SURVEILLANCE
# ==========================================

def disease_surveillance():

    st.title("Disease Surveillance")

    countries = fetch_data("""
        SELECT country_id, country_name
        FROM countries
        ORDER BY country_name
    """)

    if countries.empty:
        st.info("No countries available.")
        return

    options = dict(zip(
        countries["COUNTRY_NAME"],
        countries["COUNTRY_ID"]
    ))

    country = st.selectbox(
        "Select Country",
        list(options),
        index=list(options).index("Rwanda")
        if "Rwanda" in options else 0
    )

    data = fetch_data("""
        SELECT disease_name, batch_id, case_type,
               SUM(cases) AS total_cases,
               SUM(deaths) AS total_deaths
        FROM vw_disease_surveillance
        WHERE country_id = :p_country
        GROUP BY disease_name, batch_id, case_type
        ORDER BY total_cases DESC NULLS LAST
    """, {"p_country": int(options[country])})

    st.dataframe(data, hide_index=True)

    if not data.empty:

        sources = sorted(data["BATCH_ID"].unique())

        source = st.selectbox(
            "Select Data Batch", sources
        )

        selected = data[
            data["BATCH_ID"] == source
        ].head(15)

        fig = px.bar(
            selected,
            x="TOTAL_CASES",
            y="DISEASE_NAME",
            color="CASE_TYPE",
            orientation="h",
            title="Reported Disease Counts"
        )

        fig.update_yaxes(autorange="reversed")
        st.plotly_chart(fig)

    st.caption(
        "Data batches are kept separate to avoid "
        "combining overlapping surveillance sources."
    )


# ==========================================
# 2. OUTBREAK ALERTS
# ==========================================

def outbreak_alerts():

    st.title("Outbreak Alerts")

    level = st.selectbox(
        "Alert Severity",
        ["CRITICAL", "HIGH", "MEDIUM", "LOW"]
    )

    alerts = fetch_data("""
        SELECT a.alert_id,
               c.country_name,
               d.disease_name,
               a.alert_date,
               a.alert_level,
               a.observed_cases,
               a.threshold_cases,
               a.description,
               a.status
        FROM outbreak_alerts a
        JOIN countries c
            ON a.country_id = c.country_id
        JOIN diseases d
            ON a.disease_id = d.disease_id
        WHERE a.alert_level = :p_level
        ORDER BY a.alert_date DESC
        FETCH FIRST 500 ROWS ONLY
    """, {"p_level": level})

    st.warning(
        "Historical alerts are analytical indicators, "
        "not confirmed current outbreaks."
    )

    st.dataframe(alerts, hide_index=True)


# ==========================================
# 3. DISEASE FORECASTING
# ==========================================

def disease_forecasting():

    st.title("Disease Forecasting")

    st.caption(
        "Compare Simple Moving Average and "
        "Weighted Moving Average forecasting models."
    )

    # Overall forecasting performance

    performance = fetch_data("""
        SELECT *
        FROM vw_best_forecast_model
        ORDER BY mae, rmse
    """)

    st.subheader("Forecasting Model Performance")

    if not performance.empty:

        best = performance.iloc[0]

        col1, col2, col3 = st.columns(3)

        col1.metric(
            "Best Model",
            "WMA" if best["MODEL_NAME"] ==
            "WEIGHTED_MOVING_AVERAGE_4" else "SMA"
        )

        col2.metric(
            "Best MAE",
            f"{best['MAE']:,.2f}"
        )

        col3.metric(
            "Best RMSE",
            f"{best['RMSE']:,.2f}"
        )

        st.dataframe(
            performance,
            hide_index=True
        )

        fig_accuracy = px.bar(
            performance,
            x="MODEL_NAME",
            y="MAE",
            color="MODEL_NAME",
            text_auto=".2f",
            title="Model Accuracy Comparison (MAE)"
        )

        fig_accuracy.update_layout(
            showlegend=False,
            xaxis_title="Forecasting Model",
            yaxis_title="Mean Absolute Error"
        )

        st.plotly_chart(fig_accuracy)

        st.success(
            f"Preferred model by historical MAE: "
            f"{best['MODEL_NAME']}"
        )

    st.divider()

    # Retrieve stored forecasts

    data = fetch_data("""
        SELECT country_name,
               disease_name,
               forecast_date,
               predicted_cases,
               model_name,
               forecast_status
        FROM vw_disease_forecasts
        ORDER BY forecast_date, model_name
    """)

    if data.empty:
        st.info("No forecasts available.")
        return

    st.subheader("Disease Forecast Analysis")

    countries = sorted(
        data["COUNTRY_NAME"].unique()
    )

    col1, col2, col3 = st.columns(3)

    with col1:

        country = st.selectbox(
            "Country",
            countries,
            index=countries.index("Rwanda")
            if "Rwanda" in countries else 0
        )

    selected = data[
        data["COUNTRY_NAME"] == country
    ]

    diseases = sorted(
        selected["DISEASE_NAME"].unique()
    )

    with col2:

        disease = st.selectbox(
            "Disease",
            diseases,
            index=diseases.index("MALARIA")
            if "MALARIA" in diseases else 0
        )

    selected = selected[
        selected["DISEASE_NAME"] == disease
    ]

    with col3:

        model = st.selectbox(
            "Forecasting Model",
            [
                "Both Models",
                "WEIGHTED_MOVING_AVERAGE_4",
                "MOVING_AVERAGE_4"
            ]
        )

    if model != "Both Models":

        selected = selected[
            selected["MODEL_NAME"] == model
        ]

    if selected.empty:
        st.info("No forecasts for this selection.")
        return

    # Forecast comparison chart

    fig = px.line(
        selected.sort_values("FORECAST_DATE"),
        x="FORECAST_DATE",
        y="PREDICTED_CASES",
        color="MODEL_NAME",
        markers=True,
        title=f"{country} - {disease} Forecast"
    )

    fig.update_layout(
        xaxis_title="Forecast Date",
        yaxis_title="Predicted Cases",
        legend_title="Forecasting Model"
    )

    st.plotly_chart(fig)

    st.dataframe(
        selected,
        hide_index=True
    )

    # Historical accuracy for selected disease

    st.subheader("Historical Model Accuracy")

    accuracy = fetch_data("""
        SELECT
            model_name,
            COUNT(*) AS evaluated_weeks,
            ROUND(
                AVG(absolute_error), 2
            ) AS mae,
            ROUND(
                SQRT(AVG(squared_error)), 2
            ) AS rmse,
            ROUND(
                AVG(percentage_error), 2
            ) AS mape
        FROM vw_forecast_model_comparison
        WHERE country_name = :p_country
          AND disease_name = :p_disease
        GROUP BY model_name
        ORDER BY mae, rmse
    """, {
        "p_country": country,
        "p_disease": disease
    })

    if not accuracy.empty:

        st.dataframe(
            accuracy,
            hide_index=True
        )

        best_local = accuracy.iloc[0]

        st.info(
            f"Best historical model for "
            f"{disease} in {country}, based on MAE: "
            f"{best_local['MODEL_NAME']}"
        )

        comparison = px.bar(
            accuracy,
            x="MODEL_NAME",
            y=["MAE", "RMSE"],
            barmode="group",
            title="Historical Forecast Error Comparison"
        )

        comparison.update_layout(
            xaxis_title="Forecasting Model",
            yaxis_title="Prediction Error"
        )

        st.plotly_chart(comparison)

    else:

        st.info(
            "Historical accuracy data is unavailable "
            "for this selection."
        )

    # Model explanation

    with st.expander("How the forecasting models work"):

        st.markdown("""
        **Simple Moving Average (SMA)**

        Calculates the average case count of the
        previous four consecutive weeks.

        **Weighted Moving Average (WMA)**

        Assigns greater importance to recent weeks:

        - Most recent week: 40%
        - Second week: 30%
        - Third week: 20%
        - Fourth week: 10%

        **Evaluation metrics**

        - MAE: Mean Absolute Error.
        - RMSE: Root Mean Squared Error.
        - MAPE: Mean Absolute Percentage Error.

        Lower error values generally indicate
        better historical forecasting performance.

        MAPE excludes observations with zero actual cases.
        """)

    st.warning(
        "Forecasts are experimental estimates based on "
        "historical observations. They are not confirmed "
        "future disease counts or current outbreak warnings."
    )


# ==========================================
# 4. WEEKLY REPORT VERIFICATION
# ==========================================

def weekly_reports(user):

    st.title("Weekly Report Verification")

    if user["role"] != "EPIDEMIOLOGIST":
        st.error("Unauthorized access.")
        return

    reports = fetch_data("""
        SELECT w.report_id,
               f.facility_name,
               d.disease_name,
               w.week_start,
               w.confirmed_cases,
               w.recovered_cases,
               w.deaths,
               w.status,
               w.late_submission
        FROM weekly_reports w
        JOIN health_facilities f
            ON w.facility_id = f.facility_id
        JOIN diseases d
            ON w.disease_id = d.disease_id
        ORDER BY w.week_start DESC
    """)

    if reports.empty:
        st.info("No weekly reports available.")
        return

    st.dataframe(reports, hide_index=True)

    pending = reports[
        reports["STATUS"] == "PENDING"
    ]

    if pending.empty:
        st.info("No pending reports.")
        return

    report_id = st.selectbox(
        "Select Pending Report",
        pending["REPORT_ID"].tolist()
    )

    decision = st.selectbox(
        "Decision",
        ["VERIFIED", "REJECTED"]
    )

    if st.button("Save Decision"):

        try:

            affected = execute_query("""
                UPDATE weekly_reports
                SET status = :p_status
                WHERE report_id = :p_report
                  AND status = 'PENDING'
            """, {
                "p_status": decision,
                "p_report": int(report_id)
            }, user_id=user["user_id"])

            if affected == 1:
                st.success(
                    "Report updated successfully."
                )
            else:
                st.warning(
                    "Report is no longer pending."
                )

        except Exception as e:

            st.error(str(e))