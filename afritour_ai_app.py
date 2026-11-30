import streamlit as st
import oracledb
import pandas as pd
import plotly.express as px
import requests
import warnings

warnings.filterwarnings("ignore", category=UserWarning)

# ==============================================================================
# 1. PAGE CONFIGURATION & ORACLE DATABASE CONNECTION
# ==============================================================================
st.set_page_config(page_title="AfriTour Pulse System", page_icon="🌍", layout="wide")
st.title("🌍 AfriTour Pulse — Integrated PL/SQL, Analytics & AI Portal")
st.caption("Connected live to Oracle PL/SQL (`AFRITOUR_CORE_PKG` on `xepdb1`) & Local Ollama (`llama3.2`)")

@st.cache_resource
def get_db_connection():
    return oracledb.connect(
        user="lecturer",
        password="AUCA2025",
        dsn="localhost:1521/xepdb1"
    )

conn = get_db_connection()

# ==============================================================================
# 2. HELPER FUNCTIONS (PL/SQL EXECUTOR & GROUNDED OLLAMA AI)
# ==============================================================================
def run_plsql_procedure(plsql_block: str):
    cur = conn.cursor()
    cur.callproc("dbms_output.enable", [1000000])
    try:
        cur.execute(plsql_block)
        lines = []
        status_var = cur.var(int)
        line_var = cur.var(str)
        while True:
            cur.callproc("dbms_output.get_line", [line_var, status_var])
            if status_var.getvalue() != 0:
                break
            lines.append(line_var.getvalue() or "")
        return True, "\n".join(lines) if lines else "Procedure executed successfully."
    except oracledb.DatabaseError as e:
        error_obj, = e.args
        return False, f"Oracle Database Error:\n{error_obj.message.strip()}"
    finally:
        cur.close()

def ask_afritour_ai(user_question: str) -> str:
    try:
        df_summary = pd.read_sql("""
            SELECT country_name, region_name, tourism_tier, dominant_asset_type,
                   avg_annual_arrivals, avg_annual_receipts_usd, unesco_sites
              FROM vw_ai_country_summary
             WHERE avg_annual_arrivals IS NOT NULL
             ORDER BY avg_annual_arrivals DESC
        """, conn)
        df_plans = pd.read_sql(
            "SELECT country_name, focus_area, recommended_action FROM vw_ai_promotion_plans",
            conn
        )
        df_forecasts = pd.read_sql(
            "SELECT country_name, target_year, selected_model, final_predicted_arrivals FROM vw_ai_forecasts FETCH FIRST 20 ROWS ONLY",
            conn
        )

        context_text = f"""
VIEW 1 (ALL AFRICAN COUNTRIES):
{df_summary.to_csv(index=False)}
VIEW 2 (PROMOTION STRATEGIES):
{df_plans.to_csv(index=False)}
VIEW 3 (FORECASTS):
{df_forecasts.to_csv(index=False)}
"""

        prompt = (
            "You are the AfriTour Pulse AI assistant. You answer questions about African tourism, "
            "tourist arrivals, tourism receipts, cultural and natural heritage sites, promotion strategies, "
            "and forecasts using ONLY the DATABASE CONTEXT below.\n\n"
            "STRICT RULES:\n"
            "1. If the user asks about ANY unrelated topic outside tourism and Africa (such as banking, loans, "
            "finance, sports, politics, coding, medicine, or cooking), reply ONLY with: "
            "'I cannot respond to this question. I am only authorized to answer questions based on the African tourism data.'\n"
            "2. Never invent numbers or facts not in the context below.\n\n"
            f"DATABASE CONTEXT:\n{context_text}\n"
            f"USER QUESTION: {user_question}"
        )

        res = requests.post(
            "http://localhost:11434/api/generate",
            json={
                "model": "llama3.2",
                "prompt": prompt,
                "options": {"temperature": 0.0, "num_predict": 250},
                "stream": False
            },
            timeout=180
        )
        res.raise_for_status()
        return res.json().get("response", "Error: No response from Ollama.")
    except Exception as e:
        return f"Connection Error: Ensure Ollama is running (`ollama run llama3.2`). Details: {e}"

# ==============================================================================
# 3. SINGLE-VIEW SIDEBAR NAVIGATION (Hides inactive modules)
# ==============================================================================
st.sidebar.title("🧭 Navigation")
active_page = st.sidebar.radio(
    "Select Module:",
    [
        "🔐 Role-Based User Portal (PL/SQL)",
        "📊 Interactive Analytics & Charts",
        "🤖 Ask AfriTour AI"
    ]
)

# ==============================================================================
# MODULE 1: ROLE-BASED USER PORTAL (Login Gate -> Inside Portal -> Oracle Errors)
# ==============================================================================
if active_page == "🔐 Role-Based User Portal (PL/SQL)":
    df_users = pd.read_sql("""
        SELECT u.user_id, u.username, r.role_name, u.is_active
          FROM users u
          JOIN roles r ON u.role_id = r.role_id
         ORDER BY u.user_id
    """, conn)

    # STEP A: INITIAL LOGIN GATE
    if "logged_in_user_id" not in st.session_state:
        st.subheader("🔐 AfriTour Pulse — User Authentication Gate")
        st.info("Enter your **User ID** or select your **Role Type** to enter the portal.")

        login_mode = st.radio(
            "Choose Login Method:",
            ["Enter User ID (e.g., 1, 2, 3, or 99 to test invalid ID)", "Select Role Type (Analyst, Officer, Admin)"],
            horizontal=True
        )

        with st.form("login_form"):
            if login_mode.startswith("Enter User ID"):
                entered_id = st.number_input("Type User ID:", min_value=1, max_value=9999, value=1, step=1)
                submitted = st.form_submit_button("Enter Portal ➔", use_container_width=True)
                if submitted:
                    st.session_state["logged_in_user_id"] = int(entered_id)
                    st.session_state.pop("plsql_result", None)
                    st.rerun()
            else:
                entered_role = st.selectbox("Select Role Type:", ["Analyst", "Officer", "Admin"])
                submitted = st.form_submit_button("Enter Portal ➔", use_container_width=True)
                if submitted:
                    matched = df_users[df_users["ROLE_NAME"].str.upper() == entered_role.upper()]
                    if not matched.empty:
                        st.session_state["logged_in_user_id"] = int(matched.iloc[0]["USER_ID"])
                        st.session_state.pop("plsql_result", None)
                        st.rerun()
                    else:
                        st.error(f"No user found with role '{entered_role}'.")

        with st.expander("📋 Reference: Registered Users in Oracle `USERS` Table"):
            st.dataframe(df_users, use_container_width=True, hide_index=True)

    # STEP B: INSIDE THE PORTAL
    else:
        caller_id = st.session_state["logged_in_user_id"]
        user_row = df_users[df_users["USER_ID"] == caller_id]

        head_col, logout_col = st.columns([4, 1])
        with head_col:
            if not user_row.empty:
                u_info = user_row.iloc[0]
                st.success(
                    f"👤 Logged in as **{u_info['USERNAME']}** (User ID: `{caller_id}` | "
                    f"Role: **{u_info['ROLE_NAME']}** | Active: `{u_info['IS_ACTIVE']}`)"
                )
            else:
                st.warning(f"⚠️ Entered with Unregistered User ID: `{caller_id}` (Any task will trigger Oracle `ORA-20001`)")

        with logout_col:
            if st.button("🚪 Switch User / Logout", use_container_width=True):
                st.session_state.pop("logged_in_user_id", None)
                st.session_state.pop("plsql_result", None)
                st.rerun()

        st.divider()
        c_analyst, c_officer, c_admin = st.columns(3)

        # --- COLUMN 1: ANALYST TASKS ---
        with c_analyst:
            st.markdown("### 📘 Analyst Tasks")
            st.caption("Allowed: `Analyst, Officer, Admin`")

            top_n = st.number_input("Top N Under-Visited Countries", min_value=3, max_value=25, value=8)
            if st.button("▶ View Least-Visited Countries", use_container_width=True):
                ok, out = run_plsql_procedure(f"""
                    BEGIN
                        afritour_core_pkg.view_least_visited_countries(p_caller_id => {caller_id}, p_top_n => {top_n});
                    END;
                """)
                st.session_state["plsql_result"] = (ok, out)

            focus_filter = st.selectbox("Strategy Focus Filter", ["ALL", "Cultural Heritage", "Eco-Wildlife"])
            if st.button("▶ View Cultural/Natural Strategies", use_container_width=True):
                ok, out = run_plsql_procedure(f"""
                    BEGIN
                        afritour_core_pkg.view_promotion_strategies(p_caller_id => {caller_id}, p_focus_area => '{focus_filter}');
                    END;
                """)
                st.session_state["plsql_result"] = (ok, out)

        # --- COLUMN 2: OFFICER TASKS ---
        with c_officer:
            st.markdown("### 📙 Officer Tasks")
            st.caption("Allowed: `Officer, Admin`")

            new_arrivals = st.number_input("Min Annual Arrivals Threshold", min_value=10000, max_value=5000000, value=250000, step=10000)
            new_growth = st.number_input("Min Growth % Threshold", min_value=0.0, max_value=50.0, value=3.5, step=0.5)
            if st.button("⚡ Update Alert Thresholds", use_container_width=True):
                ok, out = run_plsql_procedure(f"""
                    BEGIN
                        afritour_core_pkg.update_alert_threshold(
                            p_caller_id => {caller_id},
                            p_new_arrivals => {new_arrivals},
                            p_new_growth => {new_growth}
                        );
                    END;
                """)
                st.session_state["plsql_result"] = (ok, out)

            if st.button("📋 View Rejected Records Report", use_container_width=True):
                ok, out = run_plsql_procedure(f"""
                    BEGIN
                        afritour_core_pkg.update_alert_threshold(
                            p_caller_id => {caller_id},
                            p_new_arrivals => {new_arrivals},
                            p_new_growth => {new_growth}
                        );
                    END;
                """)
        if st.button("📋 View Rejected Records Report", key="officer_rejected_btn", use_container_width=True):
                ok, out = run_plsql_procedure(f"""
                    BEGIN
                        afritour_core_pkg.view_rejected_records_report(p_caller_id => {caller_id}, p_sample_n => 5);
                    END;
                """)
                st.session_state["plsql_result"] = (ok, out)

                st.session_state["plsql_result"] = (ok, out)

        # --- COLUMN 3: ADMIN TASKS ---
        with c_admin:
            st.markdown("### 📕 Admin Tasks")
            st.caption("Allowed: `Admin ONLY`")

            target_uid = st.selectbox("Target User ID to Toggle", df_users["USER_ID"].tolist())
            new_stat = st.radio("Set Active Status", ["Y", "N"], horizontal=True)
            if st.button("🔒 Toggle User Active Status", use_container_width=True):
                ok, out = run_plsql_procedure(f"""
                    BEGIN
                        afritour_core_pkg.toggle_user_status(
                            p_caller_id => {caller_id},
                            p_target_user => {int(target_uid)},
                            p_new_status => '{new_stat}'
                        );
                    END;
                """)
                st.session_state["plsql_result"] = (ok, out)

            if st.button("🛡️ View System Audit Log", use_container_width=True):
                ok, out = run_plsql_procedure(f"""
                    BEGIN
                        afritour_core_pkg.view_audit_log(p_caller_id => {caller_id}, p_limit => 12);
                    END;
                """)
                st.session_state["plsql_result"] = (ok, out)

        # --- LIVE ORACLE OUTPUT / ERROR BOX ---
        st.divider()
        st.markdown("### 🖥️ Live Oracle PL/SQL Response")
        if "plsql_result" in st.session_state:
            ok, message = st.session_state["plsql_result"]
            if ok:
                st.success("✅ PL/SQL Procedure Executed Successfully")
                st.code(message, language="text")
            else:
                st.error("🚫 ROLE / ACCESS VIOLATION — DIRECT ORACLE SQL ERROR")
                st.code(message, language="sql")
        else:
            st.caption("Click any task button above to execute the PL/SQL procedure.")

# ==============================================================================
# MODULE 2: INTERACTIVE ANALYTICS & CHARTS
# ==============================================================================
elif active_page == "📊 Interactive Analytics & Charts":
    df_c = pd.read_sql("SELECT * FROM vw_ai_country_summary WHERE avg_annual_arrivals IS NOT NULL", conn)
    df_plans = pd.read_sql("SELECT * FROM vw_ai_promotion_plans", conn)
    df_forecasts = pd.read_sql("SELECT * FROM vw_ai_forecasts", conn)
    df_infra = pd.read_sql("""
        SELECT c.country_name, r.region_name, i.air_connectivity_index, i.visa_openness_score,
               AVG(ts.tourist_arrivals) AS avg_arrivals
          FROM infrastructure_metrics i
          JOIN countries c ON i.country_id = c.country_id
          JOIN regions r ON c.region_id = r.region_id
          JOIN tourism_stats ts ON c.country_id = ts.country_id
         GROUP BY c.country_name, r.region_name, i.air_connectivity_index, i.visa_openness_score
    """, conn)

    regions = ["All Regions"] + sorted(df_c["REGION_NAME"].dropna().unique().tolist())
    selected_region = st.selectbox("Filter Dashboard by African Sub-Region:", regions)

    if selected_region != "All Regions":
        df_filtered = df_c[df_c["REGION_NAME"] == selected_region]
        df_infra_filtered = df_infra[df_infra["REGION_NAME"] == selected_region]
    else:
        df_filtered = df_c
        df_infra_filtered = df_infra

    k1, k2, k3, k4 = st.columns(4)
    k1.metric("Countries Analyzed", len(df_filtered))
    k2.metric("Avg Annual Arrivals", f"{int(df_filtered['AVG_ANNUAL_ARRIVALS'].mean()):,}")
    k3.metric("Avg Tourism Receipts", f"${int(df_filtered['AVG_ANNUAL_RECEIPTS_USD'].dropna().mean()):,}")
    k4.metric("Active Promotion Plans", len(df_plans))

    st.divider()

    col1, col2 = st.columns(2)
    with col1:
        bottom10 = df_filtered.nsmallest(10, "AVG_ANNUAL_ARRIVALS").sort_values("AVG_ANNUAL_ARRIVALS", ascending=True)
        fig1 = px.bar(
            bottom10, x="AVG_ANNUAL_ARRIVALS", y="COUNTRY_NAME", color="DOMINANT_ASSET_TYPE",
            orientation="h", title="1. Under-Visited African Countries",
            labels={"AVG_ANNUAL_ARRIVALS": "Avg Annual Arrivals", "COUNTRY_NAME": "", "DOMINANT_ASSET_TYPE": "Asset Strength"},
            hover_data=["REGION_NAME", "UNESCO_SITES", "TOURISM_TIER"]
        )
        st.plotly_chart(fig1, use_container_width=True)

    with col2:
        top10_rev = df_filtered.dropna(subset=["AVG_ANNUAL_RECEIPTS_USD"]).nlargest(10, "AVG_ANNUAL_RECEIPTS_USD").sort_values("AVG_ANNUAL_RECEIPTS_USD", ascending=True)
        fig2 = px.bar(
            top10_rev, x="AVG_ANNUAL_RECEIPTS_USD", y="COUNTRY_NAME", color="REGION_NAME",
            orientation="h", title="2. Top Tourism Revenue Earners (USD)",
            labels={"AVG_ANNUAL_RECEIPTS_USD": "Avg Annual Receipts (USD)", "COUNTRY_NAME": "", "REGION_NAME": "Region"},
            hover_data=["AVG_ANNUAL_ARRIVALS", "DOMINANT_ASSET_TYPE"]
        )
        st.plotly_chart(fig2, use_container_width=True)

    col3, col4 = st.columns(2)
    with col3:
        fig3 = px.scatter(
            df_infra_filtered, x="AIR_CONNECTIVITY_INDEX", y="AVG_ARRIVALS",
            color="REGION_NAME", size="VISA_OPENNESS_SCORE", hover_name="COUNTRY_NAME",
            title="3. Air Connectivity & Visa Openness vs. Arrivals",
            labels={"AIR_CONNECTIVITY_INDEX": "Air Connectivity Index", "AVG_ARRIVALS": "Avg Tourist Arrivals"}
        )
        st.plotly_chart(fig3, use_container_width=True)

    with col4:
        df_fc_top = df_forecasts.head(10).melt(
            id_vars=["COUNTRY_NAME", "SELECTED_MODEL"],
            value_vars=["MOVING_AVG_FORECAST", "LINEAR_REGRESSION_FORECAST"],
            var_name="Forecast_Method", value_name="Predicted_Arrivals"
        )
        fig4 = px.bar(
            df_fc_top, x="COUNTRY_NAME", y="Predicted_Arrivals", color="Forecast_Method",
            barmode="group", title="4. Prediction Comparison: Moving Avg vs. Oracle Linear Regression",
            labels={"COUNTRY_NAME": "", "Predicted_Arrivals": "Predicted Arrivals"},
            hover_data=["SELECTED_MODEL"]
        )
        st.plotly_chart(fig4, use_container_width=True)

    st.subheader("📋 Auto-Generated Cultural & Natural Promotion Strategies")
    st.dataframe(df_plans, use_container_width=True, hide_index=True)

# ==============================================================================
# MODULE 3: GROUNDED AI ASSISTANT ("ASK YOUR SYSTEM")
# ==============================================================================
elif active_page == "🤖 Ask AfriTour AI":
    st.subheader("🤖 Ask AfriTour Pulse (Grounded in Oracle Read-Only Views)")
    st.caption("Reads strictly from VW_AI_COUNTRY_SUMMARY, VW_AI_PROMOTION_PLANS, and VW_AI_FORECASTS.")

    if "messages" not in st.session_state:
        st.session_state.messages = [
            {"role": "assistant", "content": "Hello! Ask me about top-earning African countries, under-visited destinations, cultural/natural strategies, or arrival forecasts."}
        ]

    for msg in st.session_state.messages:
        with st.chat_message(msg["role"]):
            st.markdown(msg["content"])

    if prompt := st.chat_input("Ask a question about African tourism..."):
        st.session_state.messages.append({"role": "user", "content": prompt})
        with st.chat_message("user"):
            st.markdown(prompt)

        with st.chat_message("assistant"):
            with st.spinner("Querying Oracle views & generating answer..."):
                reply = ask_afritour_ai(prompt)
                st.markdown(reply)

        st.session_state.messages.append({"role": "assistant", "content": reply})
