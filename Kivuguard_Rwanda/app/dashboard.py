import streamlit as st
import pandas as pd
import plotly.express as px


def query(sql, params=None):

    connection = st.session_state.connection

    with connection.cursor() as cursor:
        cursor.execute(sql, params or {})
        columns = [c[0].lower() for c in cursor.description]
        return pd.DataFrame(cursor.fetchall(), columns=columns)


def show_table(df):
    st.dataframe(df, use_container_width=True, hide_index=True)


def overview():

    st.title("🌊 Lake Kivu Intelligence Dashboard")
    st.caption("Environmental monitoring and fisheries management")

    datasets = query("""
        SELECT * FROM KIVUGUARD.VW_DATASET_SUMMARY
    """)

    weather = query("""
        SELECT * FROM KIVUGUARD.VW_DISTRICT_WEATHER
    """)

    predictions = query("""
        SELECT COUNT(*) AS total
        FROM KIVUGUARD.VW_WEATHER_PREDICTIONS
    """)

    best = query("""
        SELECT * FROM KIVUGUARD.VW_BEST_PREDICTION_MODEL
    """)

    c1, c2, c3, c4 = st.columns(4)

    c1.metric(
        "Public Data Records",
        f"{int(datasets.total_records.sum()):,}"
    )

    c2.metric("Districts Monitored", len(weather))

    c3.metric(
        "Historical Predictions",
        f"{int(predictions.total.iloc[0]):,}"
    )

    c4.metric(
        "Best Model",
        best.model_name.iloc[0] if not best.empty else "N/A"
    )

    st.divider()

    left, right = st.columns(2)

    with left:

        fig = px.bar(
            weather,
            x="district_name",
            y="max_gust",
            color="district_name",
            title="Historical Maximum Wind Gusts",
            labels={"max_gust": "Wind gusts (km/h)"}
        )

        st.plotly_chart(fig, use_container_width=True)

    with right:

        fig = px.bar(
            datasets,
            x="dataset_name",
            y="total_records",
            color="dataset_name",
            title="Public Dataset Distribution",
            log_y=True
        )

        st.plotly_chart(fig, use_container_width=True)

    st.subheader("Current Weather")

    show_table(query("""
        SELECT district_name,
               observation_time,
               temperature_2m,
               wind_speed_10m,
               wind_gusts_10m,
               data_status
        FROM KIVUGUARD.VW_CURRENT_WEATHER
    """))

    st.info(
        "Academic prototype. Weather information and "
        "demonstration thresholds are not official safety advice."
    )


def weather_monitoring():

    st.title("🌦️ Weather Monitoring")

    live, historical, alerts = st.tabs([
        "Current Weather",
        "Historical Analysis",
        "Demonstration Alerts"
    ])

    with live:

        df = query("""
            SELECT * FROM KIVUGUARD.VW_CURRENT_WEATHER
        """)

        show_table(df)

        if not df.empty:

            fig = px.bar(
                df,
                x="district_name",
                y=["wind_speed_10m", "wind_gusts_10m"],
                barmode="group",
                title="Latest Wind Measurements"
            )

            st.plotly_chart(fig, use_container_width=True)

        st.caption(
            "Open-Meteo model data. Check observation time "
            "and data status before interpreting results."
        )

    with historical:

        df = query("""
            SELECT * FROM KIVUGUARD.VW_MONTHLY_WEATHER
        """)

        district = st.selectbox(
            "Select District",
            sorted(df.district_name.unique())
        )

        selected = df[df.district_name == district].copy()

        selected["date"] = pd.to_datetime({
            "year": selected.year_no.astype(int),
            "month": selected.month_no.astype(int),
            "day": 1
        })

        selected = selected.sort_values("date")

        for column, title in [
            ("avg_temperature", "Monthly Average Temperature"),
            ("avg_wind", "Monthly Average Wind Speed"),
            ("total_rain", "Monthly Total Rainfall"),
            ("max_gust", "Monthly Maximum Wind Gusts")
        ]:

            fig = px.line(
                selected,
                x="date",
                y=column,
                title=title
            )

            st.plotly_chart(fig, use_container_width=True)

        st.caption(
            "Rubavu and Rutsiro share a historical ERA5 grid point."
        )

    with alerts:

        st.warning("Demonstration thresholds only.")

        df = query("""
            SELECT * FROM KIVUGUARD.VW_ACTIVE_SAFETY_ALERTS
        """)

        if df.empty:
            st.info(
                "No active demonstration alerts. "
                "This does not establish safe conditions."
            )
        else:
            show_table(df)


def methane_analysis():

    st.title("🧪 Methane Concentration Analysis")

    df = query("""
        SELECT * FROM KIVUGUARD.VW_METHANE_PROFILE
        ORDER BY depth_m
    """)

    c1, c2, c3 = st.columns(3)

    c1.metric("Historical Measurements", len(df))

    c2.metric(
        "Maximum Sample Depth",
        f"{df.depth_m.max()} m"
    )

    c3.metric(
        "Maximum CH4 Concentration",
        f"{df.ch4_mmol_l.max():.4f} mmol/L"
    )

    fig = px.line(
        df,
        x="ch4_mmol_l",
        y="depth_m",
        title="Methane Concentration by Depth",
        labels={
            "ch4_mmol_l": "Methane (mmol/L)",
            "depth_m": "Depth (m)"
        }
    )

    fig.update_yaxes(autorange="reversed")

    st.plotly_chart(fig, use_container_width=True)

    st.subheader("Depth Summary")

    show_table(query("""
        SELECT * FROM KIVUGUARD.VW_METHANE_DEPTH_SUMMARY
        ORDER BY depth_band_start
    """))

    st.warning(
        "These are historical measurements, not real-time "
        "methane readings or current risk assessments."
    )


def fish_production():

    st.title("🐟 Fish Production Statistics")

    df = query("""
        SELECT * FROM KIVUGUARD.VW_FISH_PRODUCTION
    """)

    scope = st.selectbox(
        "Geographic Scope",
        sorted(df.geographic_scope.unique())
    )

    selected = df[df.geographic_scope == scope]

    period = st.selectbox(
        "Period Type",
        sorted(selected.period_type.unique())
    )

    selected = selected[
        selected.period_type == period
    ].sort_values("period_label")

    fig = px.bar(
        selected,
        x="period_label",
        y="production_tonnes",
        title="Historical Fish Production",
        labels={"production_tonnes": "Production (tonnes)"}
    )

    st.plotly_chart(fig, use_container_width=True)

    show_table(selected)

    st.subheader("Historical Sardine Collection")

    sardines = query("""
        SELECT * FROM KIVUGUARD.VW_SARDINE_COLLECTION
        ORDER BY period_label
    """)

    fig = px.bar(
        sardines,
        x="period_label",
        y="tonnes_per_month",
        title="Monthly Sardine Collection"
    )

    st.plotly_chart(fig, use_container_width=True)


def enforcement_statistics():

    st.title("🛡️ Historical Enforcement Statistics")

    df = query("""
        SELECT * FROM KIVUGUARD.VW_ENFORCEMENT_STATISTICS
    """)

    metric = st.selectbox(
        "Select Enforcement Metric",
        sorted(df.metric_name.unique())
    )

    selected = df[df.metric_name == metric]

    fig = px.bar(
        selected,
        x="period_label",
        y="metric_value",
        color="geographic_scope",
        title=metric
    )

    st.plotly_chart(fig, use_container_width=True)

    show_table(selected)

    st.caption(
        "Enforcement counts do not necessarily measure "
        "the prevalence of illegal fishing."
    )


def predictive_analytics():

    st.title("📈 Predictive Analytics")

    performance = query("""
        SELECT * FROM KIVUGUARD.VW_MODEL_PERFORMANCE
    """)

    best = query("""
        SELECT * FROM KIVUGUARD.VW_BEST_PREDICTION_MODEL
    """)

    if not best.empty:

        row = best.iloc[0]

        c1, c2, c3, c4 = st.columns(4)

        c1.metric("Best Model", row.model_name)
        c2.metric("MAE", f"{row.mae:.4f}")
        c3.metric("RMSE", f"{row.rmse:.4f}")
        c4.metric("R²", f"{row.r_squared:.4f}")

    show_table(performance)

    fig = px.bar(
        performance,
        x="model_name",
        y=["mae", "rmse"],
        barmode="group",
        title="Prediction Model Comparison"
    )

    st.plotly_chart(fig, use_container_width=True)

    districts = query("""
        SELECT DISTINCT district_name
        FROM KIVUGUARD.VW_WEATHER_PREDICTIONS
        ORDER BY district_name
    """)

    district = st.selectbox(
        "Prediction District",
        districts.district_name.tolist()
    )

    df = query("""
        SELECT prediction_time,
               model_name,
               predicted_value,
               actual_value
        FROM KIVUGUARD.VW_WEATHER_PREDICTIONS
        WHERE district_name = :district
          AND prediction_time >= DATE '2025-01-01'
          AND prediction_time < DATE '2025-01-08'
        ORDER BY prediction_time
    """, {"district": district})

    if not df.empty:

        chart = df.pivot_table(
            index="prediction_time",
            columns="model_name",
            values="predicted_value"
        )

        chart["Actual"] = df.groupby(
            "prediction_time"
        ).actual_value.first()

        st.subheader("Actual vs Predicted Wind Gusts")

        st.line_chart(chart)

    st.warning(
        "Historical 2025 model evaluation. "
        "Not a forecast of today's conditions."
    )