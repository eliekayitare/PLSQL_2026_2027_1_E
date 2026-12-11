import streamlit as st
import pandas as pd
import plotly.express as px
from database import get_total, get_data
from ai_assistant import ask_ai
from database import generate_historical_alerts
from auth import authenticate, create_user

st.set_page_config(
    page_title="Global Tourism Analysis System",
    page_icon="🌍",
    layout="wide"
)

st.title("🌍 Global Tourism Analysis System")

password = st.secrets["oracle"]["password"]

if "user" not in st.session_state:
    st.session_state.user = None

if st.session_state.user is None:
    st.header("GTAS Login")
    with st.form("login_form", clear_on_submit=True):
        username = st.text_input("Username")
        user_password = st.text_input("Password", type="password")
        login = st.form_submit_button("Login")
    if login:
        try:
            user = authenticate(username, user_password, password)
            if user:
                st.session_state.user = user
                st.rerun()
            else:
                st.error("Invalid username or password.")
        except Exception:
            st.error("Unable to log in.")
    st.stop()

user = st.session_state.user
role = user["role"]
st.sidebar.title("GTAS Navigation")
st.sidebar.write(user["full_name"])
st.sidebar.caption(role.replace("_", " "))
if st.sidebar.button("Logout"):
    st.session_state.user = None
    st.rerun()

permissions = {
    "ADMINISTRATOR": ["Dashboard", "Country Analysis", "Tourism Analytics", "Predictions", "AI Assistant", "Reports and Alerts", "User Management"],
    "TOURISM_OFFICER": ["Dashboard", "Country Analysis", "Reports and Alerts", "AI Assistant"],
    "TOURISM_ANALYST": ["Dashboard", "Country Analysis", "Tourism Analytics", "Predictions", "AI Assistant"]
}
allowed_pages = permissions.get(role, [])
if not allowed_pages:
    st.error("Unauthorized role.")
    st.stop()
page = st.sidebar.radio("Select Page", allowed_pages)

if page == "Dashboard":
    st.header("Tourism Dashboard")

    try:
        observations = get_total(
            "SELECT COUNT(*) FROM tourism_observations",
            password
        )

        countries = get_total(
            "SELECT COUNT(*) FROM countries",
            password
        )

        indicators = get_total(
            "SELECT COUNT(*) FROM tourism_indicators",
            password
        )

        regions = get_total(
            "SELECT COUNT(*) FROM regions",
            password
        )

        col1, col2, col3, col4 = st.columns(4)

        col1.metric("Total Observations", f"{observations:,}")
        col2.metric("Total Countries", countries)
        col3.metric("Tourism Indicators", indicators)
        col4.metric("Total Regions", regions)

        st.success("Connected to Oracle Database")
        st.divider()
        st.subheader("International Tourist Arrivals")

        columns, rows = get_data(
            "SELECT country_name FROM countries ORDER BY country_name",
            password
        )

        country_list = [row[0] for row in rows]

        selected_country = st.selectbox(
            "Select Country",
            country_list,
            index=country_list.index("Rwanda")
            if "Rwanda" in country_list else 0
        )

        query = """
            SELECT o.report_year, o.observation_value
            FROM tourism_observations o
            JOIN countries c
                ON o.country_id = c.country_id
            JOIN tourism_indicators i
                ON o.indicator_id = i.indicator_id
            WHERE c.country_name = :country
            AND i.indicator_code = 'ST.INT.ARVL'
            ORDER BY o.report_year
        """

        columns, rows = get_data(
            query,
            password,
            {"country": selected_country}
        )

        df = pd.DataFrame(rows, columns=columns)

        if not df.empty:
            fig = px.line(
                df,
                x="REPORT_YEAR",
                y="OBSERVATION_VALUE",
                markers=True,
                title=f"Tourist Arrivals in {selected_country}",
                labels={
                    "REPORT_YEAR": "Year",
                    "OBSERVATION_VALUE": "Tourist Arrivals"
                }
            )

            st.plotly_chart(fig, use_container_width=True)

        else:
            st.warning("No tourism data available for this country.")

    except Exception as e:
        st.error(f"Database error: {e}")

elif page == "Country Analysis":
    st.header("Country Analysis")

    try:
        columns, rows = get_data(
            "SELECT country_name FROM countries ORDER BY country_name",
            password
        )

        country = st.selectbox(
            "Select Country",
            [row[0] for row in rows]
        )

        columns, rows = get_data(
            "SELECT indicator_name FROM tourism_indicators ORDER BY indicator_name",
            password
        )

        indicator = st.selectbox(
            "Select Tourism Indicator",
            [row[0] for row in rows]
        )

        query = """
            SELECT o.report_year, o.observation_value
            FROM tourism_observations o
            JOIN countries c
                ON o.country_id = c.country_id
            JOIN tourism_indicators i
                ON o.indicator_id = i.indicator_id
            WHERE c.country_name = :country
            AND i.indicator_name = :indicator
            ORDER BY o.report_year
        """

        columns, rows = get_data(
            query,
            password,
            {"country": country, "indicator": indicator}
        )

        df = pd.DataFrame(rows, columns=columns)

        if not df.empty:
            fig = px.line(
                df,
                x="REPORT_YEAR",
                y="OBSERVATION_VALUE",
                markers=True,
                title=f"{indicator} - {country}"
            )

            st.plotly_chart(fig)
            st.dataframe(df)

        else:
            st.warning("No data available.")

    except Exception as e:
        st.error(str(e))
elif page == "Tourism Analytics":
    st.header("Tourism Analytics")

    try:
        selected_year = st.number_input(
            "Select Reporting Year",
            min_value=1995,
            max_value=2026,
            value=2019,
            step=1
        )

        selected_indicator = st.selectbox(
            "Select Tourism Indicator",
            [
                "International Tourist Arrivals",
                "International Tourism Revenue"
            ]
        )

        if selected_indicator == "International Tourist Arrivals":
            indicator_code = "ST.INT.ARVL"
        else:
            indicator_code = "ST.INT.RCPT.CD"

        query = """
            SELECT c.country_name, o.observation_value
            FROM tourism_observations o
            JOIN countries c
                ON o.country_id = c.country_id
            JOIN tourism_indicators i
                ON o.indicator_id = i.indicator_id
            WHERE o.report_year = :year
            AND i.indicator_code = :indicator
            AND o.observation_value IS NOT NULL
            ORDER BY o.observation_value DESC
            FETCH FIRST 10 ROWS ONLY
        """

        columns, rows = get_data(
            query,
            password,
            {
                "year": selected_year,
                "indicator": indicator_code
            }
        )

        df = pd.DataFrame(rows, columns=columns)

        if not df.empty:
            fig = px.bar(
                df,
                x="COUNTRY_NAME",
                y="OBSERVATION_VALUE",
                color="COUNTRY_NAME",
                title=f"Top 10 Countries - {selected_year}",
                labels={
                    "COUNTRY_NAME": "Country",
                    "OBSERVATION_VALUE": selected_indicator
                }
            )

            st.plotly_chart(fig)
            st.dataframe(df, hide_index=True)

        else:
            st.warning("No data available for this year.")

    except Exception as e:
        st.error(str(e))
elif page == "Predictions":
    st.header("Tourism Predictions")

    try:
        columns, rows = get_data(
            """SELECT country_code, country_name
               FROM countries ORDER BY country_name""",
            password
        )

        countries = {row[1]: row[0] for row in rows}

        country = st.selectbox(
            "Select Country", list(countries.keys())
        )

        indicators = {
            "Tourist Arrivals": "ST.INT.ARVL",
            "Tourism Revenue": "ST.INT.RCPT.CD"
        }

        indicator = st.selectbox(
            "Select Indicator", list(indicators.keys())
        )

        year = st.number_input(
            "Prediction Year",
            min_value=2000,
            max_value=2050,
            value=2026
        )

        method = st.selectbox(
            "Prediction Method",
            ["MOVING_AVERAGE", "LINEAR_REGRESSION"]
        )

        if st.button("Generate Prediction"):
            query = """
                SELECT fn_predict_tourism(
                    :country_code,
                    :indicator_code,
                    :prediction_year,
                    :method
                ) AS predicted_value
                FROM dual
            """

            columns, rows = get_data(
                query,
                password,
                {
                    "country_code": countries[country],
                    "indicator_code": indicators[indicator],
                    "prediction_year": year,
                    "method": method
                }
            )

            result = rows[0][0]

            if result is not None:
                st.success("Prediction generated successfully")

                st.metric(
                    f"Predicted {indicator} - {year}",
                    f"{result:,.2f}"
                )
            else:
                st.warning("Insufficient historical data.")

    except Exception as e:
        st.error(str(e))        
elif page == "AI Assistant":
    st.header("🤖 GTAS AI Assistant")

    st.write("Ask questions about international tourism.")

    question = st.text_area(
        "Enter your question",
        placeholder="Ask about tourism?"
    )

    if st.button("Ask AI"):
        if question.strip():
            try:
                with st.spinner("AI is thinking..."):
                    answer = ask_ai(question, password)

                st.subheader("AI Response")
                st.write(answer)

            except Exception as e:
                st.error(str(e))
        else:
            st.warning("Please enter a question.")



elif page == "Reports and Alerts":
    st.header("Reports and Alerts")

    if st.button("Generate Historical Alerts"):
        try:
            with st.spinner("Analyzing tourism records..."):
                generate_historical_alerts(password)

            st.success("Historical alerts analysis completed!")

        except Exception as e:
            st.error(str(e))


    st.subheader("Tourism Alerts")
    

    alert_query = """
        SELECT a.alert_id,
               c.country_name,
               i.indicator_name,
               a.report_year,
               a.alert_type,
               a.alert_message,
               a.growth_rate,
               a.severity,
               a.status,
               a.created_at
        FROM tourism_alerts a
        JOIN countries c
            ON a.country_id = c.country_id
        JOIN tourism_indicators i
            ON a.indicator_id = i.indicator_id
        ORDER BY a.created_at DESC
    """

    columns, rows = get_data(alert_query, password)

    alerts = pd.DataFrame(rows, columns=columns)

    st.metric("Total Alerts", len(alerts))

    if alerts.empty:
        st.info("No tourism alerts have been generated yet.")
    else:
        st.dataframe(alerts, use_container_width=True)

    st.divider()

    st.subheader("Generate Country Report")

    columns, rows = get_data(
        "SELECT country_name FROM countries ORDER BY country_name",
        password
    )

    country = st.selectbox(
        "Select Country",
        [row[0] for row in rows]
    )

    columns, rows = get_data(
        """
        SELECT DISTINCT report_year
        FROM tourism_observations
        ORDER BY report_year DESC
        """,
        password
    )

    year = st.selectbox(
        "Select Year",
        [row[0] for row in rows]
    )

    report_query = """
        SELECT c.country_name,
               i.indicator_name,
               o.report_year,
               o.observation_value
        FROM tourism_observations o
        JOIN countries c
            ON o.country_id = c.country_id
        JOIN tourism_indicators i
            ON o.indicator_id = i.indicator_id
        WHERE c.country_name = :country
        AND o.report_year = :year
        ORDER BY i.indicator_name
    """

    columns, rows = get_data(
        report_query,
        password,
        {"country": country, "year": year}
    )

    report = pd.DataFrame(rows, columns=columns)

    if report.empty:
        st.warning("No tourism data available for this selection.")
    else:
        st.success(f"Tourism Report: {country} - {year}")

        st.dataframe(report, use_container_width=True)

        st.download_button(
            label="Download Report (CSV)",
            data=report.to_csv(index=False),
            file_name=f"{country}_{year}_report.csv",
            mime="text/csv"
        )

elif page == "User Management":
    if role != "ADMINISTRATOR":
        st.error("Access denied.")
        st.stop()
    st.header("User Management")
    query = """
        SELECT u.user_id, u.full_name, u.username, u.email,
               r.role_name, u.status
        FROM users u JOIN roles r ON u.role_id = r.role_id
        ORDER BY u.user_id
    """
    columns, rows = get_data(query, password)
    st.dataframe(pd.DataFrame(rows, columns=columns), use_container_width=True)
    st.subheader("Create New User")
    with st.form("create_user_form", clear_on_submit=True):
        name = st.text_input("Full Name")
        username = st.text_input("Username")
        email = st.text_input("Email")
        new_password = st.text_input("Password", type="password")
        roles = {"Administrator": 1, "Tourism Officer": 2, "Tourism Analyst": 3}
        selected_role = st.selectbox("Select Role", list(roles))
        submitted = st.form_submit_button("Create User")
    if submitted:
        if not all([name.strip(), username.strip(), email.strip(), new_password]):
            st.warning("Complete all fields.")
        else:
            try:
                create_user(name.strip(), username.strip(), email.strip(),
                            new_password, roles[selected_role], password)
                st.success("User created successfully. Refresh the page to see the new user.")
            except Exception:
                st.error("Could not create user. Check details and password requirements.")

