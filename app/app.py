"""
INSY 8311 Final Project: Refugee Displacement Tracker
File: app/app.py
Option A: Streamlit Web Application calling Oracle PL/SQL packages directly.
- ZERO business rules in Python: all validation, RBAC, alerts, and audit logging
  execute inside Oracle PL/SQL packages and triggers.
- "Ask the Data (AI)" connects strictly as AI_READER (SELECT on v_ai_* views only)
  and uses the free-tier Gemini API (gemini-3.5-flash-lite) with strict grounding.
"""
import os
import re
import pandas as pd
import streamlit as st
import oracledb
from dotenv import load_dotenv

load_dotenv()

st.set_page_config(
    page_title="Refugee Displacement Tracker | Early Warning",
    page_icon="🌍",
    layout="wide",
)

# ---------------------------------------------------------------------------
# Oracle Connection Helpers
# ---------------------------------------------------------------------------
ORACLE_DSN = os.getenv("ORACLE_DSN", "localhost:1521/XEPDB1")
APP_USER = os.getenv("ORACLE_USER", "refugee_watch")
APP_PASS = os.getenv("ORACLE_PASSWORD", "Refugee2026!")

AI_USER = os.getenv("ORACLE_AI_USER", "ai_reader")
AI_PASS = os.getenv("ORACLE_AI_PASSWORD", "AiReader2026!")
SCHEMA_OWNER = os.getenv("ORACLE_SCHEMA_OWNER", APP_USER).upper()


def get_app_conn():
    return oracledb.connect(user=APP_USER, password=APP_PASS, dsn=ORACLE_DSN)


def get_ai_conn():
    """Dedicated read-only connection (SELECT on v_ai_* views ONLY)."""
    return oracledb.connect(user=AI_USER, password=AI_PASS, dsn=ORACLE_DSN)


def clean_ora_error(err: Exception) -> str:
    """Extract the clean ORA-20xxx message returned by PL/SQL."""
    msg = str(err).splitlines()[0]
    return msg


def fetch_df(sql: str, params=None, use_ai_conn: bool = False) -> pd.DataFrame:
    conn = get_ai_conn() if use_ai_conn else get_app_conn()
    try:
        with conn.cursor() as cur:
            cur.execute(sql, params or {})
            cols = [d[0].lower() for d in cur.description]
            rows = cur.fetchall()
            return pd.DataFrame(rows, columns=cols)
    finally:
        conn.close()


# ---------------------------------------------------------------------------
# Sidebar: Simulated Session User (passed to PL/SQL for real RBAC check!)
# ---------------------------------------------------------------------------
st.sidebar.title("🌍 Refugee Displacement Tracker")
st.sidebar.caption("INSY 8311 | Oracle PL/SQL Early-Warning System")

try:
    users_df = fetch_df("""
        SELECT u.user_id, u.username, u.full_name, r.role_name,
               NVL(u.assigned_country_code, 'GLOBAL') AS scope, u.status
          FROM app_users u
          JOIN roles r ON r.role_id = u.role_id
         ORDER BY u.user_id
    """)
    db_ok = True
except Exception as e:
    db_ok = False
    st.error(f"Cannot connect to Oracle ({ORACLE_DSN}): {e}")
    st.info("Start Oracle XE / XEPDB1, run scripts 01–06, and check your .env settings.")
    st.stop()

user_labels = [
    f"{row.username} ({row.role_name} | {row.scope} | {row.status})"
    for row in users_df.itertuples()
]
selected_idx = st.sidebar.selectbox("Logged in as (checked in PL/SQL):", range(len(user_labels)), format_func=lambda i: user_labels[i])
active_user = users_df.iloc[selected_idx]

st.sidebar.markdown("---")
st.sidebar.markdown(f"**User ID:** `{int(active_user['user_id'])}`")
st.sidebar.markdown(f"**Role:** `{active_user['role_name']}`")
st.sidebar.markdown(f"**Assigned Country:** `{active_user['scope']}`")
st.sidebar.markdown(f"**Status:** `{active_user['status']}`")

# ---------------------------------------------------------------------------
# Main Navigation Tabs
# ---------------------------------------------------------------------------
tab1, tab2, tab3, tab4 = st.tabs([
    "📝 Submit & Approve (PL/SQL)",
    "🚨 Rwanda & Surge Alerts",
    "📈 2026 Forecast & Eval",
    "🤖 Ask the Data (AI Read-Only)",
])

# ===========================================================================
# TAB 1: Submit & Approve Records (Demo Step 13 — zero rules in Python!)
# ===========================================================================
with tab1:
    st.subheader("Submit a Displacement Record")
    st.caption(f"Logged in: `{active_user['username']}` ({active_user['role_name']}) — All rules enforced in `pkg_officer.submit_record`")

    countries_df = fetch_df("SELECT country_code, country_name FROM countries ORDER BY country_name")
    country_opts = [f"{r.country_code} — {r.country_name}" for r in countries_df.itertuples()]
    default_orig = next((i for i, s in enumerate(country_opts) if s.startswith("COD")), 0)
    default_asyl = next((i for i, s in enumerate(country_opts) if s.startswith("RWA")), 0)

    col_form, col_result = st.columns([1.2, 1])
    with col_form:
        with st.form("submit_record_form"):
            stat_year = st.number_input("Year", min_value=1951, max_value=2030, value=2026, step=1)
            orig_sel = st.selectbox("Origin Country", country_opts, index=default_orig)
            asyl_sel = st.selectbox("Asylum Country", country_opts, index=default_asyl)
            refugees = st.number_input("Refugees Count", value=76000, step=500)
            asylum_seekers = st.number_input("Asylum Seekers Count", value=15500, step=100)
            submitted = st.form_submit_button("Submit via PL/SQL", type="primary")

    with col_result:
        if submitted:
            orig_code = orig_sel.split(" — ")[0]
            asyl_code = asyl_sel.split(" — ")[0]
            conn = get_app_conn()
            try:
                with conn.cursor() as cur:
                    out_id = cur.var(oracledb.NUMBER)
                    cur.callproc(
                        "pkg_officer.submit_record",
                        [
                            int(active_user["user_id"]),
                            int(stat_year),
                            orig_code,
                            asyl_code,
                            int(refugees),
                            int(asylum_seekers),
                            0, 0, 0, 0, 0,
                            out_id,
                        ],
                    )
                    new_id = int(out_id.getvalue())
                    status_val = "APPROVED" if active_user["role_name"] == "ADMIN" else "PENDING_REVIEW"
                    st.success(f"Record saved (id {new_id}). Status: {status_val}.")
            except oracledb.DatabaseError as e:
                st.error(clean_ora_error(e))
            finally:
                conn.close()

    st.markdown("### Pending Records Awaiting Admin Approval")
    pending_df = fetch_df("""
        SELECT record_id, stat_year, origin_code, asylum_code, refugees, asylum_seekers, status
          FROM displacement_records
         WHERE status = 'PENDING_REVIEW'
         ORDER BY record_id DESC
    """)
    if pending_df.empty:
        st.info("No records currently pending review.")
    else:
        st.dataframe(pending_df, use_container_width=True, hide_index=True)
        rec_to_approve = st.selectbox("Select Record ID to Approve:", pending_df["record_id"].tolist())
        if st.button("Approve Selected Record (pkg_officer.approve_record)"):
            conn = get_app_conn()
            try:
                with conn.cursor() as cur:
                    cur.callproc("pkg_officer.approve_record", [int(active_user["user_id"]), int(rec_to_approve)])
                st.success(f"Record {rec_to_approve} approved by {active_user['username']}.")
                st.rerun()
            except oracledb.DatabaseError as e:
                st.error(clean_ora_error(e))
            finally:
                conn.close()

# ===========================================================================
# TAB 2: Rwanda Focus & Active Surge Alerts
# ===========================================================================
with tab2:
    st.subheader("Rwanda Displacement Overview (2022–2025)")
    rwa_df = fetch_df("""
        SELECT stat_year, SUM(refugees) AS refugees, SUM(asylum_seekers) AS asylum_seekers,
               SUM(total_displaced) AS total_displaced
          FROM v_ai_rwanda_trends
         GROUP BY stat_year
         ORDER BY stat_year
    """)
    if not rwa_df.empty:
        latest = rwa_df.iloc[-1]
        c1, c2, c3 = st.columns(3)
        c1.metric(f"Rwanda Refugees ({int(latest['stat_year'])})", f"{int(latest['refugees']):,}")
        c2.metric(f"Rwanda Asylum Seekers ({int(latest['stat_year'])})", f"{int(latest['asylum_seekers']):,}")
        c3.metric(f"Total Displaced ({int(latest['stat_year'])})", f"{int(latest['total_displaced']):,}")
        st.bar_chart(rwa_df.set_index("stat_year")[["refugees", "asylum_seekers"]])

    st.subheader("Active Early-Warning Alerts (Created Automatically by Trigger)")
    alerts_df = fetch_df("""
        SELECT alert_id, stat_year, origin_code, origin_name, asylum_code, asylum_name,
               alert_type, baseline_val, actual_val, abs_change, pct_change, severity, alert_status
          FROM v_ai_active_alerts
         WHERE alert_status = 'OPEN'
         ORDER BY stat_year DESC, abs_change DESC
         FETCH FIRST 25 ROWS ONLY
    """)
    st.dataframe(alerts_df, use_container_width=True, hide_index=True)

    if not alerts_df.empty:
        al_id = st.selectbox("Resolve Alert ID (via pkg_officer.resolve_alert):", alerts_df["alert_id"].tolist())
        note = st.text_input("Resolution Note:", value="Verified with field office and escalated to planning team")
        if st.button("Mark Alert RESOLVED"):
            conn = get_app_conn()
            try:
                with conn.cursor() as cur:
                    cur.callproc("pkg_officer.resolve_alert", [int(active_user["user_id"]), int(al_id), note])
                st.success(f"Alert {al_id} resolved by {active_user['username']}.")
                st.rerun()
            except oracledb.DatabaseError as e:
                st.error(clean_ora_error(e))
            finally:
                conn.close()

# ===========================================================================
# TAB 3: 2026 Forecasts & 2-Method Evaluation
# ===========================================================================
with tab3:
    st.subheader("Prediction Method Comparison (Test Year: 2025)")
    eval_df = fetch_df("""
        SELECT scope_label, method_name, test_year, pairs_evaluated, mae_people, rmse_people, is_selected
          FROM prediction_eval
         ORDER BY scope_label, mae_people
    """)
    st.dataframe(eval_df, use_container_width=True, hide_index=True)

    st.subheader("Stored 2026 Forecasts (Rwanda Priority Corridors)")
    pred_df = fetch_df("""
        SELECT origin_code, origin_name, asylum_code, forecast_year, method_name, predicted_refugees
          FROM v_ai_predictions_2026
         WHERE asylum_code = 'RWA'
         ORDER BY predicted_refugees DESC
    """)
    st.dataframe(pred_df, use_container_width=True, hide_index=True)

# ===========================================================================
# TAB 4: Ask the Data (AI) — Demo Step 12 (Strict Read-Only AI_READER!)
# ===========================================================================
with tab4:
    st.subheader("Ask the Data (AI Assistant)")
    st.caption(f"Connected as `{AI_USER.upper()}` — `SELECT` on `v_ai_*` views ONLY. Never modifies data or invents answers.")

    if "chat_history" not in st.session_state:
        st.session_state.chat_history = []

    for msg in st.session_state.chat_history:
        with st.chat_message(msg["role"]):
            st.markdown(msg["content"])

    question = st.chat_input("Ask about Rwanda trends, top origins, active alerts, 2026 forecasts, or data quality...")
    if question:
        st.session_state.chat_history.append({"role": "user", "content": question})
        with st.chat_message("user"):
            st.markdown(question)

        # Fetch compact grounded context strictly from AI_READER v_ai_* views
        try:
            q_rwa_totals = fetch_df(f"SELECT stat_year, SUM(refugees) AS total_refugees, SUM(asylum_seekers) AS total_asylum_seekers, SUM(total_displaced) AS total_displaced FROM {SCHEMA_OWNER}.v_ai_rwanda_trends GROUP BY stat_year ORDER BY stat_year", use_ai_conn=True)
            q_rwa = fetch_df(f"SELECT stat_year, origin_name, refugees, asylum_seekers FROM {SCHEMA_OWNER}.v_ai_rwanda_trends WHERE stat_year >= 2025 ORDER BY stat_year DESC, refugees DESC FETCH FIRST 15 ROWS ONLY", use_ai_conn=True)
            q_orig = fetch_df(f"SELECT stat_year, origin_name, total_refugees, total_asylum_seekers FROM {SCHEMA_OWNER}.v_ai_top_origins WHERE stat_year = 2025 ORDER BY total_refugees DESC FETCH FIRST 10 ROWS ONLY", use_ai_conn=True)
            q_host = fetch_df(f"SELECT stat_year, asylum_name, total_refugees, total_asylum_seekers FROM {SCHEMA_OWNER}.v_ai_top_asylum_hosts WHERE stat_year = 2025 ORDER BY total_refugees DESC FETCH FIRST 10 ROWS ONLY", use_ai_conn=True)
            q_alerts = fetch_df(f"SELECT stat_year, origin_name, asylum_name, alert_type, abs_change, pct_change, severity FROM {SCHEMA_OWNER}.v_ai_active_alerts ORDER BY stat_year DESC, abs_change DESC FETCH FIRST 15 ROWS ONLY", use_ai_conn=True)
            q_pred = fetch_df(f"SELECT origin_name, asylum_name, forecast_year, method_name, predicted_refugees FROM {SCHEMA_OWNER}.v_ai_predictions_2026 WHERE asylum_code = 'RWA' OR predicted_refugees >= 500000 ORDER BY predicted_refugees DESC FETCH FIRST 15 ROWS ONLY", use_ai_conn=True)
            q_load = fetch_df(f"SELECT rows_read, rows_loaded, rows_rejected, reject_reason, reason_count FROM {SCHEMA_OWNER}.v_ai_load_quality FETCH FIRST 10 ROWS ONLY", use_ai_conn=True)

            context_block = f"""
[VIEW: v_ai_rwanda_trends — Rwanda Annual Totals]
{q_rwa_totals.to_string(index=False)}

[VIEW: v_ai_rwanda_trends — Top Origins in Rwanda (2025-2026)]
{q_rwa.to_string(index=False)}

[VIEW: v_ai_top_origins (2025)]
{q_orig.to_string(index=False)}

[VIEW: v_ai_top_asylum_hosts (2025)]
{q_host.to_string(index=False)}

[VIEW: v_ai_active_alerts]
{q_alerts.to_string(index=False)}

[VIEW: v_ai_predictions_2026]
{q_pred.to_string(index=False)}

[VIEW: v_ai_load_quality]
{q_load.to_string(index=False)}
"""
            api_key = os.getenv("GEMINI_API_KEY", "").strip()
            if not api_key:
                answer = (
                    "Set `GEMINI_API_KEY` in your `.env` file (free tier from Google AI Studio) to enable "
                    "natural-language responses. Connection to `AI_READER` views succeeded!"
                )
            else:
                from google import genai
                client = genai.Client(api_key=api_key)
                system_prompt = (
                    "You are the read-only AI assistant for the Refugee Displacement Tracker Oracle database. "
                    "Answer the user's question USING ONLY the view data provided below. "
                    "Always name the exact source view (e.g., source: v_ai_rwanda_trends). "
                    "If the answer is NOT present in the provided view data, reply strictly with: "
                    "'I don't have that data. I can only answer from the displacement views in this system "
                    "(v_ai_rwanda_trends, v_ai_top_origins, v_ai_top_asylum_hosts, v_ai_active_alerts, "
                    "v_ai_predictions_2026, v_ai_load_quality).' Never guess or invent numbers."
                )
                resp = client.models.generate_content(
                    model="gemini-3.5-flash-lite",
                    contents=f"{system_prompt}\n\n{context_block}\n\nUser question: {question}",
                )
                answer = resp.text.strip()
        except Exception as e:
            answer = f"AI_READER query error: {e}"

        st.session_state.chat_history.append({"role": "assistant", "content": answer})
        with st.chat_message("assistant"):
            st.markdown(answer)
