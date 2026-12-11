"""
JetTurn — Streamlit website for Aircraft Turnaround and Gate Readiness.
Author : Murerwa Hornella (ID 28229, Group E)
Course : INSY 8311 Database Development with PL/SQL

Run with:
    streamlit run jetturn_app.py

Install once with:
    pip install streamlit oracledb pandas matplotlib groq
"""

import streamlit as st
import oracledb
import pandas as pd
import matplotlib.pyplot as plt
from datetime import datetime

# ------------------------------------------------------------------
# App configuration
# ------------------------------------------------------------------
st.set_page_config(
    page_title="JetTurn | Turnaround Operations",
    page_icon="✈",
    layout="wide",
)

ORACLE_USER = "jetturn"
ORACLE_PASS = "JetTurn2026"
ORACLE_DSN  = "localhost:1521/XEPDB1"

# Groq AI key (replace with yours or leave as placeholder)
GROQ_API_KEY = "PASTE_YOUR_KEY_HERE"


# ------------------------------------------------------------------
# Styling
# ------------------------------------------------------------------
st.markdown("""
<style>
    .stApp { background-color: #F5F8FA; }
    .block-container { padding-top: 1.5rem; }
    .header-bar {
        background: linear-gradient(90deg, #0F4C5C 0%, #1C7C8C 100%);
        padding: 1.2rem 1.6rem;
        border-radius: 8px;
        color: white;
        margin-bottom: 1.4rem;
    }
    .header-bar h1 { color: white; margin: 0; font-size: 1.5rem; }
    .header-bar p  { color: #D1EAF0; margin: 0.2rem 0 0 0; font-size: 0.9rem; }
    div[data-testid="stSidebar"] { background-color: #0F4C5C; }
    div[data-testid="stSidebar"] * { color: #FFFFFF !important; }
    .stButton button {
        background-color: #FF8A00; color: white; border: none; font-weight: 600;
    }
    .stButton button:hover { background-color: #CC6E00; color: white; }
    .success-box {
        background-color: #E6F4EA; border-left: 4px solid #2E7D32;
        padding: 0.8rem 1rem; border-radius: 4px; color: #1B5E20;
    }
    .error-box {
        background-color: #FDECEA; border-left: 4px solid #C62828;
        padding: 0.8rem 1rem; border-radius: 4px; color: #B71C1C;
        font-family: monospace;
    }
    .info-box {
        background-color: #E3F2FD; border-left: 4px solid #1976D2;
        padding: 0.8rem 1rem; border-radius: 4px; color: #0D47A1;
    }
</style>
""", unsafe_allow_html=True)


# ------------------------------------------------------------------
# Session state defaults
# ------------------------------------------------------------------
if "logged_in"    not in st.session_state: st.session_state.logged_in = False
if "username"     not in st.session_state: st.session_state.username = None
if "password"     not in st.session_state: st.session_state.password = None
if "role"         not in st.session_state: st.session_state.role = None
if "ai_history"   not in st.session_state: st.session_state.ai_history = []


# ------------------------------------------------------------------
# Database helpers
# ------------------------------------------------------------------
@st.cache_resource
def get_connection():
    """Reusable Oracle connection (cached by Streamlit)."""
    return oracledb.connect(user=ORACLE_USER, password=ORACLE_PASS, dsn=ORACLE_DSN)


def reset_connection():
    """Drop and rebuild the cached connection, e.g. after logout."""
    get_connection.clear()


def run_plsql(plsql_block, bind_vars=None, capture_output=True):
    """
    Run a PL/SQL block and return (dbms_output_lines, oracle_error_or_None).
    When capture_output is True, DBMS_OUTPUT from the block is collected.
    Logs the current user in for every call so role checks fire correctly.
    """
    output_lines = []
    try:
        conn   = get_connection()
        cursor = conn.cursor()

        if capture_output:
            cursor.callproc("dbms_output.enable", [10000])

        # Re-authenticate inside the session so role checks are enforced
        if st.session_state.logged_in:
            cursor.callproc(
                "jetturn_session.login",
                [st.session_state.username, st.session_state.password],
            )

        cursor.execute(plsql_block, bind_vars or {})
        conn.commit()

        if capture_output:
            status_var = cursor.var(int)
            line_var   = cursor.var(str)
            while True:
                cursor.callproc("dbms_output.get_line", [line_var, status_var])
                if status_var.getvalue() != 0:
                    break
                if line_var.getvalue():
                    output_lines.append(line_var.getvalue())

        cursor.close()
        return output_lines, None
    except oracledb.DatabaseError as e:
        err_obj, = e.args
        return output_lines, err_obj.message


def run_query(sql, bind_vars=None):
    """Return a pandas DataFrame for a SELECT."""
    conn = get_connection()
    return pd.read_sql(sql, conn, params=bind_vars or {})


# ------------------------------------------------------------------
# Login screen
# ------------------------------------------------------------------
def render_login():
    st.markdown(
        """
        <div class="header-bar">
          <h1>✈  JetTurn — Aircraft Turnaround and Gate Readiness</h1>
          <p>Single-airline hub operations · Kigali International Airport</p>
        </div>
        """, unsafe_allow_html=True,
    )

    col1, col2, col3 = st.columns([1, 2, 1])
    with col2:
        st.subheader("Sign in")
        with st.form("login_form"):
            username = st.text_input("Username", placeholder="e.g. hornella_admin")
            password = st.text_input("Password", type="password", placeholder="pass123")
            submit = st.form_submit_button("Sign in", use_container_width=True)

        if submit:
            # Temporarily store credentials to run the login call
            st.session_state.username = username
            st.session_state.password = password
            st.session_state.logged_in = False   # so run_plsql does not try to re-login

            output, err = run_plsql(
                "BEGIN jetturn_session.login(:u, :p); END;",
                {"u": username, "p": password},
                capture_output=True,
            )

            if err:
                st.markdown(f'<div class="error-box">❌ {err}</div>', unsafe_allow_html=True)
                st.session_state.username = None
                st.session_state.password = None
            else:
                # Pull the role for display in the sidebar
                try:
                    df = run_query(
                        "SELECT role_name FROM staff s JOIN roles r USING(role_id) "
                        "WHERE LOWER(username)=LOWER(:u)", {"u": username}
                    )
                    st.session_state.role = df.iloc[0, 0] if len(df) else "UNKNOWN"
                except Exception:
                    st.session_state.role = "UNKNOWN"
                st.session_state.logged_in = True
                st.rerun()

        st.markdown(
            '<div class="info-box">Need access? Contact your ground operations supervisor.</div>',
            unsafe_allow_html=True,
        )


# ------------------------------------------------------------------
# Page: Dashboard
# ------------------------------------------------------------------
def page_dashboard():
    st.subheader("Operations overview")

    try:
        counts = run_query("""
            SELECT
              (SELECT COUNT(*) FROM flights)                              AS total_flights,
              (SELECT COUNT(*) FROM flights WHERE delay_flag=1)           AS delayed,
              (SELECT COUNT(*) FROM alerts WHERE acknowledged='N')        AS open_alerts,
              (SELECT COUNT(*) FROM flight_tasks WHERE status='PENDING')  AS pending_tasks
            FROM dual
        """)
        c1, c2, c3, c4 = st.columns(4)
        c1.metric("Total flights",   f"{int(counts.iloc[0,0]):,}")
        c2.metric("Delayed",         f"{int(counts.iloc[0,1]):,}")
        c3.metric("Open alerts",     int(counts.iloc[0,2]))
        c4.metric("Pending tasks",   int(counts.iloc[0,3]))
    except Exception as e:
        st.error(f"Could not load counts: {e}")

    st.markdown("---")
    st.subheader("Recent flights sample")
    sample = run_query("""
        SELECT flight_id, flight_number, tail_number, origin_airport,
               dest_airport, day_of_week, sched_dep_minutes,
               flight_length_min, delay_flag
        FROM flights
        WHERE ROWNUM <= 20
        ORDER BY flight_id
    """)
    st.dataframe(sample, use_container_width=True, hide_index=True)


# ------------------------------------------------------------------
# Page: Ground Operations
# ------------------------------------------------------------------
def page_ground_ops():
    st.subheader("Ground Operations")
    st.caption("Log refueling, cabin cleaning and catering activities for a flight.")

    flight_id = st.number_input("Flight ID", min_value=1, max_value=200000, value=100, step=1)
    task      = st.selectbox("Task type", ["REFUEL", "CLEAN", "CATER"])

    col1, col2 = st.columns(2)
    if col1.button("▶  Start task", use_container_width=True):
        out, err = run_plsql(
            "BEGIN jetturn_core.start_task(:fid, :t); END;",
            {"fid": int(flight_id), "t": task},
        )
        if err:
            st.markdown(f'<div class="error-box">❌ {err}</div>', unsafe_allow_html=True)
        else:
            for line in out:
                st.markdown(f'<div class="success-box">✓ {line}</div>', unsafe_allow_html=True)

    if col2.button("■  Complete task", use_container_width=True):
        out, err = run_plsql(
            "BEGIN jetturn_core.complete_task(:fid, :t); END;",
            {"fid": int(flight_id), "t": task},
        )
        if err:
            st.markdown(f'<div class="error-box">❌ {err}</div>', unsafe_allow_html=True)
        else:
            for line in out:
                st.markdown(f'<div class="success-box">✓ {line}</div>', unsafe_allow_html=True)

    st.markdown("---")
    st.subheader(f"Tasks for flight {int(flight_id)}")
    tasks_df = run_query(
        """SELECT task_type_code, status,
                  TO_CHAR(started_at,'HH24:MI:SS')  started,
                  TO_CHAR(completed_at,'HH24:MI:SS') completed,
                  assigned_staff
           FROM flight_tasks WHERE flight_id = :fid
           ORDER BY task_type_code""",
        {"fid": int(flight_id)},
    )
    if len(tasks_df):
        st.dataframe(tasks_df, use_container_width=True, hide_index=True)
    else:
        st.info("No tasks logged for this flight yet.")


# ------------------------------------------------------------------
# Page: Gate and Boarding
# ------------------------------------------------------------------
def page_gate_boarding():
    st.subheader("Gate Assignment and Boarding")
    st.caption("Assign gate windows and manage boarding status for departing flights.")

    tab1, tab2 = st.tabs(["Assign gate", "Open / close boarding"])

    with tab1:
        fid   = st.number_input("Flight ID", 1, 200000, 100, step=1, key="gate_fid")
        gate_df = run_query("SELECT gate_code FROM gates ORDER BY gate_code")
        gate  = st.selectbox("Gate", gate_df["GATE_CODE"].tolist())
        start = st.number_input("Window start (minutes from midnight)", 0, 1439, 500, step=5)
        end   = st.number_input("Window end (minutes from midnight)",   0, 1439, 540, step=5)
        if st.button("Assign gate", use_container_width=True):
            out, err = run_plsql(
                "BEGIN jetturn_core.assign_gate(:f,:g,:s,:e); END;",
                {"f": int(fid), "g": gate, "s": int(start), "e": int(end)},
            )
            if err:
                st.markdown(f'<div class="error-box">❌ {err}</div>', unsafe_allow_html=True)
            else:
                for line in out:
                    st.markdown(f'<div class="success-box">✓ {line}</div>', unsafe_allow_html=True)

    with tab2:
        bfid = st.number_input("Flight ID", 1, 200000, 100, step=1, key="board_fid")
        c1, c2 = st.columns(2)
        if c1.button("Open boarding", use_container_width=True):
            out, err = run_plsql(
                "BEGIN jetturn_core.open_boarding(:f); END;", {"f": int(bfid)}
            )
            if err:
                st.markdown(f'<div class="error-box">❌ {err}</div>', unsafe_allow_html=True)
            else:
                for line in out:
                    st.markdown(f'<div class="success-box">✓ {line}</div>', unsafe_allow_html=True)
        if c2.button("Close boarding", use_container_width=True):
            out, err = run_plsql(
                "BEGIN jetturn_core.close_boarding(:f); END;", {"f": int(bfid)}
            )
            if err:
                st.markdown(f'<div class="error-box">❌ {err}</div>', unsafe_allow_html=True)
            else:
                for line in out:
                    st.markdown(f'<div class="success-box">✓ {line}</div>', unsafe_allow_html=True)


# ------------------------------------------------------------------
# Page: Analytics
# ------------------------------------------------------------------
def page_analytics():
    st.subheader("Operations Analytics")
    st.caption("Historical performance across 94,097 flights.")

    st.markdown("### On-time performance by shift")
    df_shift = run_query("SELECT * FROM v_ontime_by_shift ORDER BY ontime_pct DESC")
    col1, col2 = st.columns([1, 2])
    col1.dataframe(df_shift, hide_index=True, use_container_width=True)
    fig, ax = plt.subplots(figsize=(6, 3.5))
    ax.bar(df_shift["SHIFT_CODE"], df_shift["ONTIME_PCT"],
           color=["#2E8B57", "#DAA520", "#CD5C5C"])
    ax.set_ylabel("On-time rate (%)"); ax.set_title("On-time by shift")
    for i, v in enumerate(df_shift["ONTIME_PCT"]):
        ax.text(i, v + 1, f"{v:.2f}%", ha="center", fontweight="bold")
    col2.pyplot(fig)

    st.markdown("### Delays by day of week")
    df_dow = run_query("SELECT * FROM v_delay_by_dow ORDER BY day_of_week")
    col1, col2 = st.columns([1, 2])
    col1.dataframe(df_dow, hide_index=True, use_container_width=True)
    fig2, ax2 = plt.subplots(figsize=(6, 3.5))
    ax2.bar(df_dow["DAY_NAME"], df_dow["DELAY_PCT"], color="#1C7C8C")
    ax2.set_ylabel("Delay rate (%)"); ax2.set_title("Delay rate by day of week")
    plt.xticks(rotation=30)
    col2.pyplot(fig2)

    st.markdown("### Hourly delay pattern")
    df_hour = run_query("SELECT * FROM v_delay_by_hour ORDER BY hour_of_day")
    fig3, ax3 = plt.subplots(figsize=(10, 3.5))
    ax3.plot(df_hour["HOUR_OF_DAY"], df_hour["DELAY_PCT"], marker="o", color="#0F4C5C")
    ax3.set_xlabel("Hour of day"); ax3.set_ylabel("Delay rate (%)")
    ax3.set_title("Delay rate across the operational day")
    ax3.set_xticks(range(0, 24)); ax3.grid(alpha=0.3)
    st.pyplot(fig3)

    with st.expander("Delays by aircraft type"):
        st.dataframe(run_query(
            "SELECT * FROM v_delay_by_aircraft_type ORDER BY delay_pct DESC"
        ), hide_index=True, use_container_width=True)

    with st.expander("Worst-performing routes"):
        st.dataframe(run_query("SELECT * FROM v_delay_by_route"),
                     hide_index=True, use_container_width=True)

    st.markdown("---")
    st.subheader("Key insights")
    st.markdown("""
- **Morning flights outperform.** Morning on-time rate is 43.27%, compared to
  21.99% in the afternoon and 18.71% at night.
- **Wednesday is the worst day.** Wednesday delays peak at 73.53%, while
  Saturday is lowest at 63.70%.
- **Risk model in production.** The hour × day-of-week risk model reaches
  71.73% accuracy and drives automatic alerts for high-risk flights.
""")


# ------------------------------------------------------------------
# Page: Prediction
# ------------------------------------------------------------------
def page_prediction():
    st.subheader("Flight Delay Risk")
    st.caption("Historical risk model used by operations to flag high-risk departures.")

    with st.expander("Model performance"):
        st.dataframe(run_query("SELECT * FROM v_prediction_accuracy"),
                     hide_index=True, use_container_width=True)

    st.markdown("### Check risk for a flight")
    fid = st.number_input("Flight ID", 1, 200000, 500, step=1, key="pred_fid")
    if st.button("Predict delay risk", use_container_width=True):
        out, err = run_plsql(
            "BEGIN check_delay_risk(:f); END;", {"f": int(fid)}
        )
        if err:
            st.markdown(f'<div class="error-box">❌ {err}</div>', unsafe_allow_html=True)
        else:
            for line in out:
                box_class = "error-box" if "HIGH" in line else "info-box"
                st.markdown(f'<div class="{box_class}">{line}</div>', unsafe_allow_html=True)


# ------------------------------------------------------------------
# Page: Ask JetTurn (AI)
# ------------------------------------------------------------------
def page_ai():
    st.subheader("Ask JetTurn")
    st.caption("Ask a question about flights, delays, routes or shifts.")

    if GROQ_API_KEY == "PASTE_YOUR_KEY_HERE":
        st.warning("Paste your Groq API key into GROQ_API_KEY at the top of jetturn_app.py.")
        return

    try:
        from groq import Groq
    except ImportError:
        st.error("`groq` package is missing. Install with: pip install groq")
        return

    client = Groq(api_key=GROQ_API_KEY)

    for h in st.session_state.ai_history:
        with st.chat_message(h["role"]):
            st.markdown(h["content"])

    question = st.chat_input("Ask about JetTurn's operations...")
    if question:
        st.session_state.ai_history.append({"role": "user", "content": question})
        with st.chat_message("user"):
            st.markdown(question)

        # Build view context
        views = {
            "On-time by shift":        "SELECT * FROM v_ontime_by_shift",
            "Delay by day of week":    "SELECT * FROM v_delay_by_dow ORDER BY day_of_week",
            "Delay by aircraft type":  "SELECT * FROM v_delay_by_aircraft_type",
            "Delay by hour of day":    "SELECT * FROM v_delay_by_hour ORDER BY hour_of_day",
            "Top 10 worst routes":     "SELECT * FROM v_delay_by_route",
            "Prediction accuracy":     "SELECT * FROM v_prediction_accuracy",
        }
        ctx = []
        for name, sql in views.items():
            try:
                df = run_query(sql)
                ctx.append(f"--- {name} ---\n{df.to_string(index=False)}")
            except Exception:
                continue
        context = "\n\n".join(ctx)

        prompt = (
            "You are JetTurn's analytics assistant. Answer using ONLY the data below. "
            "Never invent numbers. If the data lacks the answer, say so plainly. "
            "Keep answers short (2-4 sentences), cite specific numbers.\n\n"
            f"JETTURN DATA:\n{context}\n\nQUESTION: {question}\n\nANSWER:"
        )

        with st.chat_message("assistant"):
            with st.spinner("Thinking..."):
                try:
                    resp = client.chat.completions.create(
                        model="openai/gpt-oss-120b",
                        messages=[{"role": "user", "content": prompt}],
                        temperature=0.2,
                    )
                    answer = resp.choices[0].message.content
                except Exception as e:
                    answer = f"AI error: {e}"
                st.markdown(answer)
                st.session_state.ai_history.append({"role": "assistant", "content": answer})


# ------------------------------------------------------------------
# Page: Audit log and alerts
# ------------------------------------------------------------------
def page_history():
    st.subheader("Activity Log")
    st.caption("Recent changes and operational alerts.")

    st.markdown("### Recent activity")
    audit = run_query("""
        SELECT action_type, table_name, record_id, old_value, new_value,
               performed_by, TO_CHAR(performed_at,'YYYY-MM-DD HH24:MI:SS') AS performed_at
        FROM audit_log
        ORDER BY performed_at DESC
        FETCH FIRST 30 ROWS ONLY
    """)
    st.dataframe(audit, hide_index=True, use_container_width=True)

    st.markdown("### Alerts")
    alerts = run_query("""
        SELECT alert_type, flight_id, priority, message,
               TO_CHAR(created_at,'YYYY-MM-DD HH24:MI:SS') AS created_at
        FROM alerts
        ORDER BY created_at DESC
        FETCH FIRST 30 ROWS ONLY
    """)
    st.dataframe(alerts, hide_index=True, use_container_width=True)


# ------------------------------------------------------------------
# Main layout
# ------------------------------------------------------------------
if not st.session_state.logged_in:
    render_login()
else:
    # Sidebar
    st.sidebar.markdown(f"**Logged in as**  \n{st.session_state.username}")
    st.sidebar.markdown(f"**Role**  \n{st.session_state.role}")
    st.sidebar.markdown("---")
    page = st.sidebar.radio(
        "Navigate",
        ["Dashboard", "Ground Operations", "Gate & Boarding",
         "Analytics", "Prediction", "Ask JetTurn (AI)", "History & Alerts"],
    )
    st.sidebar.markdown("---")
    if st.sidebar.button("Sign out"):
        run_plsql("BEGIN jetturn_session.logout; END;")
        st.session_state.logged_in = False
        st.session_state.username = None
        st.session_state.password = None
        st.session_state.role = None
        st.session_state.ai_history = []
        reset_connection()
        st.rerun()

    # Header
    st.markdown(
        f"""
        <div class="header-bar">
          <h1>✈  JetTurn — {page}</h1>
          <p>Kigali International Airport · Signed in as <b>{st.session_state.username}</b></p>
        </div>
        """, unsafe_allow_html=True,
    )

    if   page == "Dashboard":           page_dashboard()
    elif page == "Ground Operations":   page_ground_ops()
    elif page == "Gate & Boarding":     page_gate_boarding()
    elif page == "Analytics":           page_analytics()
    elif page == "Prediction":          page_prediction()
    elif page == "Ask JetTurn (AI)":    page_ai()
    elif page == "History & Alerts":    page_history()
