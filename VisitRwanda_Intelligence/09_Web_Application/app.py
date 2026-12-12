
"""
VisitRwanda Intelligence
Tourism Analytics and Seasonal Demand Prediction System

Simple Streamlit website - Option A.
"""

import importlib.util
from pathlib import Path

import oracledb
import pandas as pd
import streamlit as st


# --------------------------------------------------
# 1. PAGE CONFIGURATION
# --------------------------------------------------

st.set_page_config(
    page_title="VisitRwanda Intelligence",
    page_icon="🇷🇼",
    layout="wide"
)


# --------------------------------------------------
# 2. PROJECT PATHS AND DATABASE SETTINGS
# --------------------------------------------------

PROJECT_FOLDER = Path(__file__).resolve().parent.parent
AI_FOLDER = PROJECT_FOLDER / "08_Ask_Your_System"

DB_DSN = "localhost:1521/XEPDB1"

AI_USERNAME = "VR_AI"
MANAGEMENT_USERNAME = "VR_INTELLIGENCE"


# --------------------------------------------------
# 3. LOAD AI INTEGRATION
# --------------------------------------------------

def load_ai_module():

    file_path = AI_FOLDER / "15_ai_question_integration.py"

    spec = importlib.util.spec_from_file_location(
        "ai_question_integration",
        file_path
    )

    if spec is None or spec.loader is None:
        raise ImportError("Could not load the AI integration module.")

    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)

    return module


try:
    ai_module = load_ai_module()
    ai_module_error = None

except Exception as error:
    ai_module = None
    ai_module_error = str(error)


# --------------------------------------------------
# 4. READ-ONLY ORACLE CONNECTION FOR DASHBOARD AND AI
# --------------------------------------------------

def get_visitor_data(password):

    connection = oracledb.connect(
        user=AI_USERNAME,
        password=password,
        dsn=DB_DSN
    )

    try:

        cursor = connection.cursor()

        cursor.execute("""
            SELECT
                VISIT_YEAR,
                TOTAL_VISITORS
            FROM VR_INTELLIGENCE.AI_VISITOR_STATISTICS_V
            ORDER BY VISIT_YEAR
        """)

        rows = cursor.fetchall()

        columns = [
            description[0]
            for description in cursor.description
        ]

        return pd.DataFrame(rows, columns=columns)

    finally:
        connection.close()


# --------------------------------------------------
# 5. MANAGEMENT CONNECTION AND APPLICATION LOGIN
# --------------------------------------------------

def login_to_application(
    database_password,
    application_username,
    application_password
):

    connection = oracledb.connect(
        user=MANAGEMENT_USERNAME,
        password=database_password,
        dsn=DB_DSN
    )

    try:

        cursor = connection.cursor()

        cursor.callproc(
            "APP_AUTH_PKG.PR_LOGIN",
            [
                application_username,
                application_password
            ]
        )

        # Confirm that the PL/SQL package established a session.
        user_id = cursor.callfunc(
            "APP_AUTH_PKG.FN_CURRENT_USER_ID",
            oracledb.NUMBER
        )

        role_id = cursor.callfunc(
            "APP_AUTH_PKG.FN_CURRENT_ROLE_ID",
            oracledb.NUMBER
        )

        return connection, user_id, role_id

    except Exception:
        connection.close()
        raise


def logout_from_application(connection):

    if connection is not None:

        try:

            cursor = connection.cursor()

            cursor.callproc("APP_AUTH_PKG.PR_LOGOUT")

        finally:
            connection.close()


# --------------------------------------------------
# 6. READ PL/SQL DBMS_OUTPUT
# --------------------------------------------------

def read_dbms_output(cursor):

    lines = []

    line_variable = cursor.var(
        oracledb.STRING,
        size=32767
    )

    status_variable = cursor.var(
        oracledb.NUMBER
    )

    while True:

        cursor.callproc(
            "DBMS_OUTPUT.GET_LINE",
            [
                line_variable,
                status_variable
            ]
        )

        if status_variable.getvalue() != 0:
            break

        line = line_variable.getvalue()

        if line is not None:
            lines.append(line)

    return "\n".join(lines)


# --------------------------------------------------
# 7. GENERATE DEMAND WARNING USING PL/SQL
# --------------------------------------------------

def generate_demand_warning(connection):

    cursor = connection.cursor()

    try:

        # Enable output before calling the procedure.
        cursor.execute("""
            BEGIN
                DBMS_OUTPUT.ENABLE(NULL);
            END;
        """)

        # Existing PL/SQL procedure.
        # It checks REVIEW_PREDICTIONS permission internally.
        cursor.callproc(
            "PR_GENERATE_DEMAND_WARNING"
        )

        report = read_dbms_output(cursor)

        return report

    except Exception:

        connection.rollback()
        raise

    finally:
        cursor.close()


# --------------------------------------------------
# 8. SIDEBAR NAVIGATION
# --------------------------------------------------

st.sidebar.title("🇷🇼 VisitRwanda")
st.sidebar.caption("Tourism Intelligence System")

page = st.sidebar.radio(
    "Navigation",
    [
        "Dashboard",
        "Ask Your System",
        "Data Management"
    ]
)

st.sidebar.divider()

if "vr_ai_password" in st.session_state:
    st.sidebar.success("AI / Dashboard connected")
else:
    st.sidebar.warning("AI / Dashboard not connected")

if "management_connection" in st.session_state:
    st.sidebar.success("Application user authenticated")
else:
    st.sidebar.info("Application user not logged in")


# --------------------------------------------------
# 9. DASHBOARD
# --------------------------------------------------

if page == "Dashboard":

    st.title("VisitRwanda Intelligence")

    st.subheader(
        "Tourism Analytics and Seasonal Demand Prediction"
    )

    st.write(
        "Explore Rwanda's tourism statistics, "
        "visitor trends and demand information."
    )

    st.divider()

    st.subheader("Oracle Database Connection")

    if "vr_ai_password" not in st.session_state:

        with st.form("database_login"):

            password = st.text_input(
                "VR_AI Oracle Password",
                type="password"
            )

            submitted = st.form_submit_button(
                "Connect to Database"
            )

            if submitted:

                if not password:

                    st.warning(
                        "Please enter your database password."
                    )

                else:

                    try:

                        data = get_visitor_data(password)

                        st.session_state["vr_ai_password"] = password
                        st.session_state["visitor_data"] = data

                        st.rerun()

                    except Exception as error:

                        st.error(
                            "Database connection failed. "
                            "Check that Oracle is running "
                            "and the password is correct."
                        )

                        st.caption(str(error))

    else:

        st.success(
            "Connected to Oracle using the read-only VR_AI account."
        )

        if st.button("Disconnect from Oracle"):

            del st.session_state["vr_ai_password"]
            del st.session_state["visitor_data"]

            st.rerun()

        data = st.session_state["visitor_data"]

        if not data.empty:

            latest_year = int(data.iloc[-1]["VISIT_YEAR"])

            latest_visitors = int(
                data.iloc[-1]["TOTAL_VISITORS"]
            )

            highest_index = data["TOTAL_VISITORS"].idxmax()

            highest_year = int(
                data.loc[highest_index, "VISIT_YEAR"]
            )

            highest_visitors = int(
                data.loc[highest_index, "TOTAL_VISITORS"]
            )

            col1, col2, col3 = st.columns(3)

            col1.metric(
                "Latest Visitor Count",
                f"{latest_visitors:,}",
                f"Year {latest_year}"
            )

            col2.metric(
                "Highest Visitor Count",
                f"{highest_visitors:,}",
                f"Year {highest_year}"
            )

            col3.metric(
                "Years of Data",
                len(data)
            )

            st.divider()

            st.subheader("Annual Visitor Trends")

            chart_data = data.set_index("VISIT_YEAR")

            st.line_chart(
                chart_data["TOTAL_VISITORS"]
            )

            st.subheader("Visitor Statistics")

            st.dataframe(
                data.sort_values(
                    "VISIT_YEAR",
                    ascending=False
                ),
                use_container_width=True,
                hide_index=True
            )

        else:

            st.info("No visitor statistics were found.")


# --------------------------------------------------
# 10. ASK YOUR SYSTEM
# --------------------------------------------------

elif page == "Ask Your System":

    st.title("Ask Your System")

    st.write(
        "Ask questions about Rwanda's tourism data "
        "using the local AI assistant."
    )

    st.caption(
        "Powered by Qwen 2.5:3b and approved Oracle views."
    )

    st.divider()

    if "vr_ai_password" not in st.session_state:

        st.warning(
            "Please connect to Oracle from the Dashboard first."
        )

    elif ai_module is None:

        st.error("The AI integration could not be loaded.")

        st.code(ai_module_error)

    else:

        st.success("AI and Oracle connection are ready.")

        st.write("Example questions:")

        st.markdown(
            """
            - When did Rwanda receive its largest number of tourists?
            - How many tourists visited Rwanda in 2024?
            - Show the annual visitor trend.
            - Which province has the most establishments?
            - Show national park visits.
            - Show tourism investment statistics.
            """
        )

        question = st.text_input(
            "Enter your tourism question",
            placeholder="When did Rwanda receive its largest number of tourists?"
        )

        if st.button("Ask Question", type="primary"):

            if not question.strip():

                st.warning("Please enter a question.")

            else:

                try:

                    with st.spinner(
                        "AI is analyzing your question and retrieving Oracle data..."
                    ):

                        response = ai_module.process_ai_question(
                            question,
                            st.session_state["vr_ai_password"]
                        )

                    st.divider()

                    if response["success"]:

                        st.success("Your question was answered.")

                        st.subheader("AI Explanation")

                        st.write(response["explanation"])

                        result = response["result"]

                        st.subheader("Oracle Database Results")

                        if result["rows"]:

                            results_df = pd.DataFrame(
                                result["rows"],
                                columns=result["columns"]
                            )

                            st.dataframe(
                                results_df,
                                use_container_width=True,
                                hide_index=True
                            )

                        else:

                            st.info("No matching records were found.")

                        if result["truncated"]:

                            st.info(
                                "Only the first 100 records are displayed."
                            )

                        st.caption(
                            "Source: Approved VisitRwanda Intelligence Oracle views."
                        )

                    else:

                        st.warning("The system could not answer this question.")

                        st.write(response["explanation"])

                        if response["result"]:
                            st.error(str(response["result"]))

                except Exception as error:

                    st.error(
                        "An error occurred while processing your question."
                    )

                    st.exception(error)


# --------------------------------------------------
# 11. DATA MANAGEMENT
# --------------------------------------------------

elif page == "Data Management":

    st.title("Data Management")

    st.write(
        "Access existing PL/SQL operations using your "
        "authenticated application account."
    )

    st.caption(
        "Oracle enforces application roles and permissions."
    )

    st.divider()

    # ----------------------------------------------
    # APPLICATION LOGIN
    # ----------------------------------------------

    if "management_connection" not in st.session_state:

        st.subheader("Application Login")

        st.info(
            "Enter your VR_INTELLIGENCE database password "
            "and your application account credentials."
        )

        with st.form("application_login_form"):

            database_password = st.text_input(
                "VR_INTELLIGENCE Database Password",
                type="password"
            )

            application_username = st.text_input(
                "Application Username"
            )

            application_password = st.text_input(
                "Application Password",
                type="password"
            )

            login_submitted = st.form_submit_button(
                "Login",
                type="primary"
            )

            if login_submitted:

                if (
                    not database_password
                    or not application_username.strip()
                    or not application_password
                ):

                    st.warning(
                        "Please complete all three fields."
                    )

                else:

                    try:

                        connection, user_id, role_id = (
                            login_to_application(
                                database_password,
                                application_username,
                                application_password
                            )
                        )

                        st.session_state[
                            "management_connection"
                        ] = connection

                        st.session_state[
                            "application_user_id"
                        ] = user_id

                        st.session_state[
                            "application_role_id"
                        ] = role_id

                        st.success(
                            "Application login successful."
                        )

                        st.rerun()

                    except Exception as error:

                        st.error(
                            "Application login failed."
                        )

                        st.error(str(error))

    # ----------------------------------------------
    # AUTHENTICATED APPLICATION SESSION
    # ----------------------------------------------

    else:

        connection = st.session_state[
            "management_connection"
        ]

        st.success("Application user authenticated.")

        col1, col2 = st.columns(2)

        col1.metric(
            "Application User ID",
            st.session_state["application_user_id"]
        )

        col2.metric(
            "Application Role ID",
            st.session_state["application_role_id"]
        )

        if st.button("Logout", type="secondary"):

            try:

                logout_from_application(connection)

            except Exception as error:

                st.warning(
                    f"Logout returned an Oracle message: {error}"
                )

            finally:

                for key in [
                    "management_connection",
                    "application_user_id",
                    "application_role_id"
                ]:

                    if key in st.session_state:
                        del st.session_state[key]

            st.rerun()

        st.divider()

        st.subheader("Prediction Management")

        st.write(
            "Generate the visitor demand prediction report "
            "using the existing Oracle PL/SQL procedure."
        )

        st.caption(
            "Required application permission: REVIEW_PREDICTIONS"
        )

        if st.button(
            "Generate Demand Warning",
            type="primary"
        ):

            try:

                with st.spinner(
                    "Oracle is validating the prediction data "
                    "and generating the demand report..."
                ):

                    report = generate_demand_warning(
                        connection
                    )

                st.success(
                    "Demand prediction procedure completed."
                )

                st.subheader("PL/SQL Demand Warning Report")

                if report.strip():

                    st.code(
                        report,
                        language="text"
                    )

                else:

                    st.info(
                        "The procedure completed but returned no DBMS_OUTPUT."
                    )

            except Exception as error:

                st.error(
                    "The PL/SQL operation was rejected or failed."
                )

                st.error(str(error))

                st.caption(
                    "Check your application login, account status "
                    "and REVIEW_PREDICTIONS permission."
                )

        st.divider()

        st.caption(
            "All authorization checks are performed by Oracle PL/SQL. "
            "The website does not replace database business rules."
        )
