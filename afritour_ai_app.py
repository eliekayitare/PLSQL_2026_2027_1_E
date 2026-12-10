
import os
import warnings

import oracledb
import pandas as pd
import plotly.express as px
import requests
import streamlit as st

warnings.filterwarnings("ignore", category=UserWarning)

# =============================================================================
# 1. PAGE CONFIGURATION
# =============================================================================

st.set_page_config(
    page_title="AfriTour Pulse System",
    page_icon="🌍",
    layout="wide",
    initial_sidebar_state="expanded",
)

st.title("🌍 AfriTour Pulse")
st.caption(
    "Integrated Oracle PL/SQL | Tourism Analytics | AI Tourism Advisor"
)

# =============================================================================
# 2. DATABASE CONNECTION
# =============================================================================


@st.cache_resource
def get_db_connection():

    # First, check the Windows environment variable.
    password = os.getenv("ORACLE_PASSWORD")

    # If unavailable, try Streamlit secrets.
    if not password:
        try:
            password = st.secrets["oracle"]["password"]
        except Exception:
            password = None

    if not password:
        raise RuntimeError(
            "Oracle password not configured. "
            "Set ORACLE_PASSWORD or create .streamlit/secrets.toml."
        )

    return oracledb.connect(
        user=os.getenv("ORACLE_USER", "lecturer"),
        password=password,
        dsn=os.getenv("ORACLE_DSN", "localhost:1521/xepdb1")
    )


try:
    conn = get_db_connection()
    conn.ping()
except Exception as exc:
    st.error(f"Oracle connection failed: {exc}")
    st.stop()


# =============================================================================
# 3. DATABASE HELPERS
# =============================================================================

def read_sql(query, params=None):
    """Read Oracle data into a Pandas DataFrame."""

    return pd.read_sql(query, conn, params=params or {})


def run_package_proc(proc_name, params):
    """
    Execute an AFRITOUR_CORE_PKG procedure.

    Procedure arguments are passed as bind values through callproc.
    """

    cur = conn.cursor()

    try:
        cur.callproc("DBMS_OUTPUT.ENABLE", [1000000])

        cur.callproc(
            f"AFRITOUR_CORE_PKG.{proc_name}",
            params,
        )

        lines = []
        line_var = cur.var(str)
        status_var = cur.var(int)

        while True:
            cur.callproc(
                "DBMS_OUTPUT.GET_LINE",
                [line_var, status_var],
            )

            if status_var.getvalue() != 0:
                break

            lines.append(line_var.getvalue() or "")

        conn.commit()

        return (
            True,
            "\n".join(lines)
            if lines
            else "Procedure executed successfully.",
        )

    except oracledb.DatabaseError as exc:
        conn.rollback()

        error_obj = exc.args[0]

        return False, error_obj.message.strip()

    except Exception as exc:
        conn.rollback()
        return False, str(exc)

    finally:
        cur.close()


def show_operation_result():
    """Display the most recent Oracle operation result."""

    if "plsql_result" not in st.session_state:
        return

    success, message = st.session_state["plsql_result"]

    st.divider()
    st.subheader("🖥️ Live Oracle PL/SQL Response")

    if success:
        st.success("Procedure executed successfully.")
        st.code(message, language="text")
    else:
        st.error("Oracle operation failed.")
        st.code(message, language="text")


def execute_and_display(proc_name, params):
    """Execute a procedure and save its result."""

    st.session_state["plsql_result"] = run_package_proc(
        proc_name,
        params,
    )


# =============================================================================
# 4. REFERENCE DATA
# =============================================================================

@st.cache_data(ttl=300)
def get_users():
    return read_sql("""
        SELECT
            u.user_id,
            u.username,
            r.role_name,
            u.is_active
        FROM users u
        JOIN roles r
            ON u.role_id = r.role_id
        ORDER BY u.user_id
    """)


@st.cache_data(ttl=300)
def get_countries():
    return read_sql("""
        SELECT country_id, country_name
        FROM countries
        ORDER BY country_name
    """)


@st.cache_data(ttl=300)
def get_categories():
    return read_sql("""
        SELECT category_id, category_name, asset_group
        FROM heritage_categories
        ORDER BY category_id
    """)


@st.cache_data(ttl=300)
def get_country_alerts():
    return read_sql("""
        SELECT
            a.alert_id,
            a.country_id,
            c.country_name
        FROM country_alerts a
        JOIN countries c
            ON c.country_id = a.country_id
        ORDER BY c.country_name, a.alert_id
    """)


# =============================================================================
# 5. AI TOURISM ASSISTANT
# =============================================================================

def ask_afritour_ai(user_question):
    """
    Generate an answer using only the confirmed Oracle AI views.

    No unsupported view names are queried.
    """

    try:
        df_countries = read_sql("""
            SELECT
                country_name,
                region_name,
                dominant_asset_type,
                avg_annual_arrivals,
                avg_annual_receipts_usd,
                unesco_sites
            FROM vw_ai_country_summary
            WHERE avg_annual_arrivals IS NOT NULL
            ORDER BY avg_annual_arrivals DESC
            FETCH FIRST 20 ROWS ONLY
        """)

        df_bottom = read_sql("""
            SELECT
                country_name,
                region_name,
                dominant_asset_type,
                avg_annual_arrivals
            FROM vw_ai_country_summary
            WHERE avg_annual_arrivals IS NOT NULL
            ORDER BY avg_annual_arrivals ASC
            FETCH FIRST 10 ROWS ONLY
        """)

        df_plans = read_sql("""
            SELECT *
            FROM vw_ai_promotion_plans
            FETCH FIRST 20 ROWS ONLY
        """)

        df_forecasts = read_sql("""
            SELECT *
            FROM vw_ai_forecasts
            FETCH FIRST 20 ROWS ONLY
        """)

        context = f"""
TOP TOURISM COUNTRIES:
{df_countries.to_csv(index=False)}

LEAST VISITED COUNTRIES:
{df_bottom.to_csv(index=False)}

PROMOTION STRATEGIES:
{df_plans.to_csv(index=False)}

TOURISM FORECASTS:
{df_forecasts.to_csv(index=False)}
"""

        prompt = f"""
You are the AfriTour Pulse AI Tourism Advisor.

You answer questions about African tourism using ONLY the
Oracle database information supplied below.

RULES:

1. Only answer questions related to African tourism,
   destinations, arrivals, tourism revenue, attractions,
   tourism strategies, and forecasts.

2. For unrelated questions, respond exactly:
"I cannot respond to this question. I am only authorized
to answer questions based on the African tourism data."

3. Never invent countries, figures, statistics, or forecasts.

4. If the database does not contain enough information,
   clearly explain that the available data is insufficient.

5. Use exact figures from the supplied database context.

6. Do not claim that a country has a particular value
   unless that value appears in the database context.

ORACLE DATABASE CONTEXT:

{context}

USER QUESTION:
{user_question}

ANSWER:
"""

        response = requests.post(
            "http://localhost:11434/api/generate",
            json={
                "model": "llama3.2",
                "prompt": prompt,
                "stream": False,
                "options": {
                    "temperature": 0.1,
                    "num_ctx": 4096,
                    "num_predict": 300,
                },
            },
            timeout=180,
        )

        response.raise_for_status()

        return response.json().get(
            "response",
            "No response was returned by the AI model.",
        )

    except requests.RequestException as exc:
        return (
            "Ollama connection failed. Make sure Ollama is running "
            "and the llama3.2 model is available.\n\n"
            f"Details: {exc}"
        )

    except Exception as exc:
        return f"AI/database error: {exc}"


def render_ai_assistant(role_label):
    st.divider()

    st.subheader(f"🤖 AfriTour AI — {role_label} Access")

    st.caption(
        "AI responses are grounded in the Oracle tourism views."
    )

    message_key = f"messages_{role_label}"

    if message_key not in st.session_state:
        st.session_state[message_key] = [
            {
                "role": "assistant",
                "content": (
                    "Welcome to AfriTour AI. Ask about African "
                    "tourism arrivals, revenue, destinations, "
                    "promotion strategies or forecasts."
                ),
            }
        ]

    col_chat, col_clear = st.columns([5, 1])

    with col_clear:
        if st.button(
            "🗑️ Clear",
            key=f"clear_{role_label}",
            use_container_width=True,
        ):
            st.session_state[message_key] = []
            st.rerun()

    for message in st.session_state[message_key]:
        with st.chat_message(message["role"]):
            st.markdown(message["content"])

    question = st.chat_input(
        "Ask about African tourism...",
        key=f"chat_{role_label}",
    )

    if question and question.strip():

        st.session_state[message_key].append(
            {"role": "user", "content": question}
        )

        with st.chat_message("user"):
            st.markdown(question)

        with st.chat_message("assistant"):
            with st.spinner("Consulting Oracle tourism data..."):
                answer = ask_afritour_ai(question)

            st.markdown(answer)

        st.session_state[message_key].append(
            {"role": "assistant", "content": answer}
        )


# =============================================================================
# 6. LOGIN AND ROLE MANAGEMENT
# =============================================================================

def login_user(user_id, df_users):
    """Validate the selected user against the Oracle USERS table."""

    matched = df_users[df_users["USER_ID"] == user_id]

    if matched.empty:
        st.error("User ID does not exist.")
        return

    user = matched.iloc[0]

    if str(user["IS_ACTIVE"]).strip().upper() != "Y":
        st.error("This user account is inactive.")
        return

    st.session_state["logged_in_user_id"] = int(user_id)
    st.session_state.pop("plsql_result", None)
    st.rerun()


def render_login(df_users):
    st.subheader("🔐 AfriTour User Login")

    st.info(
        "Demonstration login: select a registered Oracle User ID. "
        "This ID-based gate is for project demonstration, not "
        "production authentication."
    )

    with st.form("login_form"):

        available_users = df_users[
            df_users["IS_ACTIVE"].astype(str).str.upper() == "Y"
        ]

        if available_users.empty:
            st.warning("No active users are available.")
            return

        user_options = {
            (
                f"{row.USERNAME} | {row.ROLE_NAME} "
                f"| User ID: {int(row.USER_ID)}"
            ): int(row.USER_ID)
            for _, row in available_users.iterrows()
        }

        selected_user = st.selectbox(
            "Select registered user",
            list(user_options.keys()),
        )

        submitted = st.form_submit_button(
            "Enter AfriTour Portal ➜",
            use_container_width=True,
        )

        if submitted:
            login_user(
                user_options[selected_user],
                df_users,
            )

    with st.expander("Registered Oracle Users"):
        st.dataframe(
            df_users,
            use_container_width=True,
            hide_index=True,
        )


# =============================================================================
# 7. ANALYST WORKSPACE
# =============================================================================

def render_analyst_portal(caller_id):

    st.header("📊 Analyst Workspace")
    st.caption(
        "Tourism insights, reports and promotion strategy analysis."
    )

    col1, col2 = st.columns(2)

    with col1:
        st.markdown("#### Least-Visited Countries")

        top_n = st.number_input(
            "Number of countries",
            min_value=3,
            max_value=25,
            value=10,
            key="analyst_top_n",
        )

        if st.button(
            "▶ View Least-Visited Countries",
            use_container_width=True,
        ):
            execute_and_display(
                "VIEW_LEAST_VISITED_COUNTRIES",
                [caller_id, int(top_n)],
            )

    with col2:
        st.markdown("#### Promotion Strategies")

        focus = st.selectbox(
            "Strategy focus",
            [
                "ALL",
                "Cultural Heritage",
                "Eco-Wildlife",
            ],
            key="analyst_focus",
        )

        if st.button(
            "▶ View Promotion Strategies",
            use_container_width=True,
        ):
            execute_and_display(
                "VIEW_PROMOTION_STRATEGIES",
                [caller_id, focus],
            )


# =============================================================================
# 8. OFFICER WORKSPACE
# =============================================================================

def render_officer_portal(caller_id):

    st.header("📝 Officer Workspace")

    st.caption(
        "Submit attractions, promotion policies and threshold "
        "change requests for Admin review."
    )

    df_countries = get_countries()
    df_categories = get_categories()
    df_alerts = get_country_alerts()

    if df_countries.empty or df_categories.empty:
        st.error("Country or heritage category reference data is missing.")
        return

    country_map = {
        row.COUNTRY_NAME: int(row.COUNTRY_ID)
        for _, row in df_countries.iterrows()
    }

    category_map = {
        f"{row.CATEGORY_NAME} ({row.ASSET_GROUP})": int(row.CATEGORY_ID)
        for _, row in df_categories.iterrows()
    }

    tab1, tab2, tab3, tab4 = st.tabs(
        [
            "🏞️ Submit Attraction",
            "📋 Submit Promotion Policy",
            "⚙️ Request Threshold Change",
            "🧹 Data Quality",
        ]
    )

    # -------------------------------------------------------------------------
    # ATTRACTION SUBMISSION
    # -------------------------------------------------------------------------

    with tab1:

        st.subheader("Submit Cultural or Natural Attraction")

        with st.form("attraction_submission_form"):

            selected_country = st.selectbox(
                "Country",
                list(country_map.keys()),
            )

            selected_category = st.selectbox(
                "Heritage Category",
                list(category_map.keys()),
            )

            attraction_name = st.text_input(
                "Attraction Name",
                placeholder="e.g. Nyungwe National Park",
            )

            is_unesco = st.selectbox(
                "UNESCO Heritage Site?",
                ["N", "Y"],
            )

            rating = st.slider(
                "Visitor Rating",
                min_value=1.0,
                max_value=5.0,
                value=4.5,
                step=0.1,
            )

            visitors = st.number_input(
                "Annual Site Visitors",
                min_value=0,
                max_value=100000000,
                value=10000,
                step=1000,
            )

            submitted = st.form_submit_button(
                "📤 Submit Attraction for Approval",
                use_container_width=True,
            )

            if submitted:

                if not attraction_name.strip():
                    st.error("Attraction name is required.")

                else:
                    execute_and_display(
                        "SUBMIT_ATTRACTION",
                        [
                            caller_id,
                            country_map[selected_country],
                            category_map[selected_category],
                            attraction_name.strip(),
                            is_unesco,
                            float(rating),
                            int(visitors),
                        ],
                    )

    # -------------------------------------------------------------------------
    # PROMOTION POLICY SUBMISSION
    # -------------------------------------------------------------------------

    with tab2:

        st.subheader("Submit Promotion Policy")

        with st.form("policy_submission_form"):

            selected_country = st.selectbox(
                "Target Country",
                list(country_map.keys()),
                key="policy_country",
            )

            country_id = country_map[selected_country]

            country_alerts = df_alerts[
                df_alerts["COUNTRY_ID"] == country_id
            ]
            alert_options = {
            f"Alert ID {int(row.ALERT_ID)}": int(row.ALERT_ID)
            for _, row in country_alerts.iterrows()
            }
            if alert_options:
                selected_alert = st.selectbox(
                "Select Country Alert",
                list(alert_options.keys()),
                )
            else:
                st.warning("No alert is registered for this country.")
            selected_alert = None

            focus_area = st.selectbox(
            "Policy Focus Area",
            [
                "Cultural Heritage",
                "Eco-Wildlife",
                "Infrastructure & Visa",
            ],
        )
            action_plan = st.text_area(
            "Recommended Action Plan",
            height=130,
        )
            submitted = st.form_submit_button(
            "📤 Submit Policy for Admin Approval",
            use_container_width=True,
            disabled=not alert_options,
             )

             
            if submitted:

                if not action_plan.strip():
                    st.error("The action plan cannot be empty.")

                else:
                    selected_alert = st.selectbox(
                        "Select Alert",
                        list(alert_options.keys()),
                        key="policy_alert_selection",
                    )

                    execute_and_display(
                        "SUBMIT_PROMOTION_POLICY",
                        [
                            caller_id,
                            country_id,
                            alert_options[selected_alert],
                            focus_area,
                            action_plan.strip(),
                        ],
                    )

    # -------------------------------------------------------------------------
    # THRESHOLD CHANGE REQUEST
    # -------------------------------------------------------------------------

    with tab3:

        st.subheader("Request Alert Threshold Changes")

        st.info(
            "Threshold changes are sent to Admin for approval. "
            "They do not update the active thresholds immediately."
        )

        with st.form("threshold_request_form"):

            arrivals = st.number_input(
                "Proposed Minimum Annual Arrivals",
                min_value=10000,
                max_value=5000000,
                value=250000,
                step=10000,
            )

            growth = st.number_input(
                "Proposed Minimum Growth Percentage",
                min_value=0.0,
                max_value=50.0,
                value=3.5,
                step=0.5,
            )

            submitted = st.form_submit_button(
                "📤 Submit Threshold Change Request",
                use_container_width=True,
            )

            if submitted:
                execute_and_display(
                    "SUBMIT_THRESHOLD_CHANGE",
                    [
                        caller_id,
                        int(arrivals),
                        float(growth),
                    ],
                )

    # -------------------------------------------------------------------------
    # DATA QUALITY
    # -------------------------------------------------------------------------

    with tab4:

        st.subheader("Rejected Records Report")

        sample_n = st.number_input(
            "Number of rejected records",
            min_value=1,
            max_value=50,
            value=5,
        )

        if st.button(
            "🔍 View Rejected Records",
            use_container_width=True,
        ):
            execute_and_display(
                "VIEW_REJECTED_RECORDS_REPORT",
                [caller_id, int(sample_n)],
            )


# =============================================================================
# 9. ADMIN REVIEW HELPERS
# =============================================================================

def render_review_queue(
    title,
    df,
    id_column,
    procedure_name,
    id_parameter_label,
    admin_id,
    key_prefix,
):

    st.markdown(f"#### {title}")

    if df.empty:
        st.success("No pending submissions.")
        return

    st.dataframe(
        df,
        use_container_width=True,
        hide_index=True,
    )

    submission_ids = df[id_column].astype(int).tolist()

    selected_id = st.selectbox(
        id_parameter_label,
        submission_ids,
        key=f"{key_prefix}_id",
    )

    decision = st.selectbox(
        "Admin Decision",
        ["APPROVED", "REJECTED"],
        key=f"{key_prefix}_decision",
    )

    comment = st.text_area(
        "Admin Review Comment",
        key=f"{key_prefix}_comment",
        placeholder="Enter verification or rejection comments...",
    )

    if st.button(
        f"Submit {title} Decision",
        key=f"{key_prefix}_submit",
        use_container_width=True,
    ):

        execute_and_display(
            procedure_name,
            [
                admin_id,
                int(selected_id),
                decision,
                comment.strip() or None,
            ],
        )

        st.rerun()


# =============================================================================
# 10. ADMIN WORKSPACE
# =============================================================================

def render_admin_portal(admin_id):

    st.header("🛡️ Admin Workspace")

    st.caption(
        "Review Officer submissions, govern users and monitor system activity."
    )

    tab1, tab2, tab3, tab4, tab5 = st.tabs(
        [
            "🏞️ Attraction Approvals",
            "📋 Policy Approvals",
            "⚙️ Threshold Approvals",
            "👥 User Governance",
            "📜 Audit Trail",
        ]
    )

    # -------------------------------------------------------------------------
    # ATTRACTION APPROVALS
    # -------------------------------------------------------------------------

    with tab1:

        df = read_sql("""
            SELECT
                submission_id,
                country_id,
                category_id,
                attraction_name,
                is_unesco,
                visitor_rating,
                annual_site_visitors,
                submitted_by,
                submitted_at,
                review_status
            FROM attraction_submissions
            WHERE UPPER(review_status) = 'PENDING'
            ORDER BY submitted_at
        """)

        render_review_queue(
            title="Pending Attraction Submissions",
            df=df,
            id_column="SUBMISSION_ID",
            procedure_name="APPROVE_ATTRACTION_SUBMISSION",
            id_parameter_label="Select Attraction Submission ID",
            admin_id=admin_id,
            key_prefix="attraction_review",
        )

    # -------------------------------------------------------------------------
    # POLICY APPROVALS
    # -------------------------------------------------------------------------

    with tab2:

        df = read_sql("""
            SELECT
                submission_id,
                country_id,
                alert_id,
                focus_area,
                recommended_action,
                submitted_by,
                submitted_at,
                review_status
            FROM policy_submissions
            WHERE UPPER(review_status) = 'PENDING'
            ORDER BY submitted_at
        """)

        render_review_queue(
            title="Pending Promotion Policy Submissions",
            df=df,
            id_column="SUBMISSION_ID",
            procedure_name="APPROVE_POLICY_SUBMISSION",
            id_parameter_label="Select Policy Submission ID",
            admin_id=admin_id,
            key_prefix="policy_review",
        )

    # -------------------------------------------------------------------------
    # THRESHOLD APPROVALS
    # -------------------------------------------------------------------------

    with tab3:

        df = read_sql("""
            SELECT
                request_id,
                proposed_arrivals,
                proposed_growth,
                submitted_by,
                submitted_at,
                review_status
            FROM threshold_change_requests
            WHERE UPPER(review_status) = 'PENDING'
            ORDER BY submitted_at
        """)

        render_review_queue(
            title="Pending Threshold Change Requests",
            df=df,
            id_column="REQUEST_ID",
            procedure_name="APPROVE_THRESHOLD_CHANGE",
            id_parameter_label="Select Threshold Request ID",
            admin_id=admin_id,
            key_prefix="threshold_review",
        )

    # -------------------------------------------------------------------------
    # USER GOVERNANCE
    # -------------------------------------------------------------------------

    with tab4:

        st.subheader("User Account Management")

        df_users = get_users()

        st.dataframe(
            df_users,
            use_container_width=True,
            hide_index=True,
        )

        if not df_users.empty:

            user_options = {
                (
                    f"{row.USERNAME} | {row.ROLE_NAME} "
                    f"| ID {int(row.USER_ID)}"
                ): int(row.USER_ID)
                for _, row in df_users.iterrows()
            }

            selected_user = st.selectbox(
                "Select User",
                list(user_options.keys()),
            )

            target_user = user_options[selected_user]

            new_status = st.radio(
                "New Account Status",
                ["Y", "N"],
                horizontal=True,
            )

            if st.button(
                "🔒 Update User Status",
                use_container_width=True,
            ):

                if target_user == admin_id and new_status == "N":
                    st.warning(
                        "You are selecting your own account. "
                        "Confirm that you intend to deactivate it."
                    )

                execute_and_display(
                    "TOGGLE_USER_STATUS",
                    [
                        admin_id,
                        target_user,
                        new_status,
                    ],
                )

                st.cache_data.clear()
                st.rerun()

    # -------------------------------------------------------------------------
    # AUDIT TRAIL
    # -------------------------------------------------------------------------

    with tab5:

        limit = st.number_input(
            "Number of recent audit records",
            min_value=5,
            max_value=100,
            value=15,
        )

        if st.button(
            "📜 View Audit Log",
            use_container_width=True,
        ):
            execute_and_display(
                "VIEW_AUDIT_LOG",
                [
                    admin_id,
                    int(limit),
                ],
            )


# =============================================================================
# 11. INTERACTIVE ANALYTICS DASHBOARD
# =============================================================================

def render_analytics():

    st.header("📊 Interactive Tourism Analytics")

    df_countries = read_sql("""
        SELECT *
        FROM vw_ai_country_summary
        WHERE avg_annual_arrivals IS NOT NULL
    """)

    df_plans = read_sql("""
        SELECT *
        FROM vw_ai_promotion_plans
    """)

    df_forecasts = read_sql("""
        SELECT *
        FROM vw_ai_forecasts
    """)

    df_accuracy = read_sql("""
        WITH ranked_stats AS (
            SELECT
                country_id,
                record_year,
                tourist_arrivals,
                ROW_NUMBER() OVER (
                    PARTITION BY country_id
                    ORDER BY record_year DESC
                ) AS rn
            FROM tourism_stats
            WHERE tourist_arrivals IS NOT NULL
        ),
        holdout_data AS (
            SELECT
                country_id,
                MAX(CASE WHEN rn = 1
                    THEN tourist_arrivals END) AS actual_arrivals,

                MAX(CASE WHEN rn = 1
                    THEN record_year END) AS test_year,

                AVG(CASE WHEN rn BETWEEN 2 AND 4
                    THEN tourist_arrivals END) AS moving_avg_prediction,

                REGR_SLOPE(
                    CASE WHEN rn > 1 THEN tourist_arrivals END,
                    CASE WHEN rn > 1 THEN record_year END
                ) AS regression_slope,

                REGR_INTERCEPT(
                    CASE WHEN rn > 1 THEN tourist_arrivals END,
                    CASE WHEN rn > 1 THEN record_year END
                ) AS regression_intercept

            FROM ranked_stats
            GROUP BY country_id
            HAVING COUNT(*) >= 5
        ),
        predictions AS (
            SELECT
                actual_arrivals,

                GREATEST(
                    NVL(moving_avg_prediction, 0), 0
                ) AS moving_avg_prediction,

                GREATEST(
                    NVL(
                        regression_slope * test_year
                        + regression_intercept, 0
                    ), 0
                ) AS regression_prediction

            FROM holdout_data
        ),
        errors AS (
            SELECT
                '3-Year Moving Average' AS model,
                actual_arrivals,
                ABS(actual_arrivals - moving_avg_prediction)
                    AS abs_error,
                POWER(
                    actual_arrivals - moving_avg_prediction, 2
                ) AS squared_error
            FROM predictions

            UNION ALL

            SELECT
                'Oracle Linear Regression',
                actual_arrivals,
                ABS(actual_arrivals - regression_prediction),
                POWER(
                    actual_arrivals - regression_prediction, 2
                )
            FROM predictions
        )
        SELECT
            model,
            COUNT(*) AS countries_tested,
            ROUND(AVG(abs_error), 2) AS mae,
            ROUND(SQRT(AVG(squared_error)), 2) AS rmse,
            ROUND(
                AVG(
                    CASE
                        WHEN actual_arrivals > 0
                        THEN abs_error / actual_arrivals * 100
                    END
                ), 2
            ) AS mape_pct
        FROM errors
        GROUP BY model
        ORDER BY mae
    """)


    df_infrastructure = read_sql("""
        SELECT
            c.country_name,
            r.region_name,
            i.air_connectivity_index,
            i.visa_openness_score,
            AVG(ts.tourist_arrivals) AS avg_arrivals
        FROM infrastructure_metrics i
        JOIN countries c
            ON i.country_id = c.country_id
        JOIN regions r
            ON c.region_id = r.region_id
        JOIN tourism_stats ts
            ON c.country_id = ts.country_id
        GROUP BY
            c.country_name,
            r.region_name,
            i.air_connectivity_index,
            i.visa_openness_score
    """)

    if df_countries.empty:
        st.warning("No country tourism data is available.")
        return

    regions = ["All Regions"] + sorted(
        df_countries["REGION_NAME"].dropna().unique().tolist()
    )

    selected_region = st.selectbox(
        "Filter by African Region",
        regions,
    )

    if selected_region == "All Regions":

        df_filtered = df_countries
        df_infra_filtered = df_infrastructure

    else:

        df_filtered = df_countries[
            df_countries["REGION_NAME"] == selected_region
        ]

        df_infra_filtered = df_infrastructure[
            df_infrastructure["REGION_NAME"] == selected_region
        ]

    # -------------------------------------------------------------------------
    # KPI CARDS
    # -------------------------------------------------------------------------

    k1, k2, k3, k4 = st.columns(4)

    k1.metric(
        "Countries Analyzed",
        len(df_filtered),
    )

    avg_arrivals = df_filtered[
        "AVG_ANNUAL_ARRIVALS"
    ].mean()

    k2.metric(
        "Average Annual Arrivals",
        f"{avg_arrivals:,.0f}" if pd.notna(avg_arrivals) else "N/A",
    )

    avg_receipts = df_filtered[
        "AVG_ANNUAL_RECEIPTS_USD"
    ].mean()

    k3.metric(
        "Average Tourism Receipts",
        (
            f"${avg_receipts:,.0f}"
            if pd.notna(avg_receipts)
            else "N/A"
        ),
    )

    k4.metric(
        "Promotion Plans",
        len(df_plans),
    )

    st.divider()

    # -------------------------------------------------------------------------
    # CHART 1 AND CHART 2
    # -------------------------------------------------------------------------

    col1, col2 = st.columns(2)

    with col1:

        bottom10 = (
            df_filtered
            .nsmallest(10, "AVG_ANNUAL_ARRIVALS")
            .sort_values("AVG_ANNUAL_ARRIVALS")
        )

        fig1 = px.bar(
            bottom10,
            x="AVG_ANNUAL_ARRIVALS",
            y="COUNTRY_NAME",
            color="DOMINANT_ASSET_TYPE",
            orientation="h",
            title="Under-Visited African Countries",
            labels={
                "AVG_ANNUAL_ARRIVALS": "Average Annual Arrivals",
                "COUNTRY_NAME": "",
                "DOMINANT_ASSET_TYPE": "Dominant Asset",
            },
        )

        st.plotly_chart(
            fig1,
            use_container_width=True,
        )

    with col2:

        top10_revenue = (
            df_filtered
            .dropna(subset=["AVG_ANNUAL_RECEIPTS_USD"])
            .nlargest(10, "AVG_ANNUAL_RECEIPTS_USD")
            .sort_values("AVG_ANNUAL_RECEIPTS_USD")
        )

        fig2 = px.bar(
            top10_revenue,
            x="AVG_ANNUAL_RECEIPTS_USD",
            y="COUNTRY_NAME",
            color="REGION_NAME",
            orientation="h",
            title="Top Tourism Revenue Earners",
            labels={
                "AVG_ANNUAL_RECEIPTS_USD": "Tourism Receipts (USD)",
                "COUNTRY_NAME": "",
                "REGION_NAME": "Region",
            },
        )

        st.plotly_chart(
            fig2,
            use_container_width=True,
        )

    # -------------------------------------------------------------------------
    # CHART 3 AND CHART 4
    # -------------------------------------------------------------------------

    col3, col4 = st.columns(2)

    with col3:

        fig3 = px.scatter(
            df_infra_filtered,
            x="AIR_CONNECTIVITY_INDEX",
            y="AVG_ARRIVALS",
            color="REGION_NAME",
            size="VISA_OPENNESS_SCORE",
            hover_name="COUNTRY_NAME",
            title="Air Connectivity and Visa Openness vs Arrivals",
            labels={
                "AIR_CONNECTIVITY_INDEX": "Air Connectivity Index",
                "AVG_ARRIVALS": "Average Tourist Arrivals",
                "VISA_OPENNESS_SCORE": "Visa Openness",
            },
        )

        st.plotly_chart(
            fig3,
            use_container_width=True,
        )

    with col4:

        required_columns = {
            "COUNTRY_NAME",
            "SELECTED_MODEL",
            "MOVING_AVG_FORECAST",
            "LINEAR_REGRESSION_FORECAST",
        }

        if required_columns.issubset(df_forecasts.columns):

            forecast_top = df_forecasts.head(10)

            forecast_melted = forecast_top.melt(
                id_vars=[
                    "COUNTRY_NAME",
                    "SELECTED_MODEL",
                ],
                value_vars=[
                    "MOVING_AVG_FORECAST",
                    "LINEAR_REGRESSION_FORECAST",
                ],
                var_name="Forecast Method",
                value_name="Predicted Arrivals",
            )

            fig4 = px.bar(
                forecast_melted,
                x="COUNTRY_NAME",
                y="Predicted Arrivals",
                color="Forecast Method",
                barmode="group",
                title="Tourism Forecast Comparison",
                hover_data=["SELECTED_MODEL"],
            )

            st.plotly_chart(
                fig4,
                use_container_width=True,
            )

        else:
            st.info(
                "The forecast view does not contain all expected "
                "forecast comparison columns."
            )


    # -------------------------------------------------------------------------
    # FORECAST ACCURACY EVALUATION
    # -------------------------------------------------------------------------

    st.divider()

    st.subheader("🎯 Forecast Model Accuracy Evaluation")

    if not df_accuracy.empty:

        best_model = df_accuracy.loc[
            df_accuracy["MAE"].idxmin(), "MODEL"
        ]

        best_mae = df_accuracy["MAE"].min()
        best_rmse = df_accuracy["RMSE"].min()
        best_mape = df_accuracy["MAPE_PCT"].min()

        acc1, acc2, acc3, acc4 = st.columns(4)

        acc1.metric(
            "Countries Tested",
            int(df_accuracy["COUNTRIES_TESTED"].max())
        )

        acc2.metric(
            "Best MAE",
            f"{best_mae:,.2f}"
        )

        acc3.metric(
            "Best RMSE",
            f"{best_rmse:,.2f}"
        )

        acc4.metric(
            "Best MAPE",
            f"{best_mape:.2f}%"
        )

        st.success(
            f"Best overall forecasting model: {best_model}"
        )

        st.dataframe(
            df_accuracy,
            use_container_width=True,
            hide_index=True
        )

        # MAE and RMSE comparison
        accuracy_col1, accuracy_col2 = st.columns(2)

        with accuracy_col1:

            fig_mae = px.bar(
                df_accuracy,
                x="MODEL",
                y="MAE",
                color="MODEL",
                title="Mean Absolute Error (MAE)",
                labels={
                    "MODEL": "Forecast Model",
                    "MAE": "Average Prediction Error"
                },
                text_auto=".2s"
            )

            st.plotly_chart(
                fig_mae,
                use_container_width=True
            )

        with accuracy_col2:

            fig_rmse = px.bar(
                df_accuracy,
                x="MODEL",
                y="RMSE",
                color="MODEL",
                title="Root Mean Squared Error (RMSE)",
                labels={
                    "MODEL": "Forecast Model",
                    "RMSE": "Prediction Error"
                },
                text_auto=".2s"
            )

            st.plotly_chart(
                fig_rmse,
                use_container_width=True
            )

        # MAPE comparison
        fig_mape = px.bar(
            df_accuracy,
            x="MODEL",
            y="MAPE_PCT",
            color="MODEL",
            title="Mean Absolute Percentage Error (MAPE)",
            labels={
                "MODEL": "Forecast Model",
                "MAPE_PCT": "Percentage Error (%)"
            },
            text_auto=".2f"
        )

        st.plotly_chart(
            fig_mape,
            use_container_width=True
        )

        st.info(
            "Lower MAE, RMSE and MAPE indicate better forecasting "
            "accuracy. Evaluation uses one historical holdout "
            "observation per eligible country."
        )

    else:
        st.warning(
            "No forecast accuracy evaluation data is available."
        )


    st.divider()

    st.subheader("📋 Cultural and Natural Promotion Strategies")

    st.dataframe(
        df_plans,
        use_container_width=True,
        hide_index=True,
    )

    with st.expander("View Country Tourism Data"):
        st.dataframe(
            df_filtered,
            use_container_width=True,
            hide_index=True,
        )

    with st.expander("View Forecast Data"):
        st.dataframe(
            df_forecasts,
            use_container_width=True,
            hide_index=True,
        )


# =============================================================================
# 12. MAIN APPLICATION NAVIGATION
# =============================================================================

st.sidebar.title("🧭 AfriTour Navigation")

active_page = st.sidebar.radio(
    "Choose Module",
    [
        "Role-Based User Portal",
        "Interactive Analytics",
        "AfriTour AI Assistant",
    ],
)

# =============================================================================
# MODULE 1: ROLE-BASED USER PORTAL
# =============================================================================

if active_page == "Role-Based User Portal":

    try:
        df_users = get_users()

    except Exception as exc:
        st.error(f"Unable to load Oracle users: {exc}")
        st.stop()

    if "logged_in_user_id" not in st.session_state:

        render_login(df_users)

    else:

        caller_id = st.session_state["logged_in_user_id"]

        user_row = df_users[
            df_users["USER_ID"] == caller_id
        ]

        if user_row.empty:

            st.error("The selected user no longer exists.")
            st.session_state.pop("logged_in_user_id", None)
            st.rerun()

        user = user_row.iloc[0]

        user_role = str(user["ROLE_NAME"]).strip().upper()

        if str(user["IS_ACTIVE"]).strip().upper() != "Y":

            st.error("This account is inactive.")
            st.session_state.pop("logged_in_user_id", None)
            st.rerun()

        # ---------------------------------------------------------------------
        # USER HEADER
        # ---------------------------------------------------------------------

        header_col, logout_col = st.columns([5, 1])

        with header_col:

            st.success(
                f"Logged in: {user['USERNAME']} | "
                f"ID: {caller_id} | Role: {user_role}"
            )

        with logout_col:

            if st.button(
                "🚪 Logout",
                use_container_width=True,
            ):

                st.session_state.pop("logged_in_user_id", None)
                st.session_state.pop("plsql_result", None)
                st.rerun()

        # ---------------------------------------------------------------------
        # ROLE-BASED WORKSPACE ACCESS
        # ---------------------------------------------------------------------

        if user_role == "ADMIN":

            available_portals = [
                "Analyst Portal",
                "Officer Portal",
                "Admin Portal",
            ]

        elif user_role == "OFFICER":

            available_portals = [
                "Analyst Portal",
                "Officer Portal",
            ]

        elif user_role == "ANALYST":

            available_portals = [
                "Analyst Portal",
            ]

        else:

            st.error("This user has an unrecognized role.")
            st.stop()

        selected_portal = st.radio(
            "Select Workspace",
            available_portals,
            horizontal=True,
        )

        st.divider()

        if selected_portal == "Analyst Portal":

            render_analyst_portal(caller_id)

        elif selected_portal == "Officer Portal":

            render_officer_portal(caller_id)

        elif selected_portal == "Admin Portal":

            render_admin_portal(caller_id)

        show_operation_result()

        # AI is available to every logged-in role.
        render_ai_assistant(user_role.title())


# =============================================================================
# MODULE 2: INTERACTIVE ANALYTICS
# =============================================================================

elif active_page == "Interactive Analytics":

    render_analytics()


# =============================================================================
# MODULE 3: STANDALONE AI ASSISTANT
# =============================================================================

elif active_page == "AfriTour AI Assistant":

    render_ai_assistant("General")
