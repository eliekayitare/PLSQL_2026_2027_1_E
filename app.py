"""
Earthquake Preparedness System - web interface (Option A, Streamlit)

Every action calls a PL/SQL procedure, and every page first asks PL/SQL
(pkg_security.begin_action) whether this user may see it. All business
rules and role checks stay in the database; this file only shows results.

Run:   streamlit run app.py --theme.base light
"""
import datetime as dt
import json
import re
import urllib.request

import altair as alt
import oracledb
import pandas as pd
import streamlit as st

DSN = "localhost:1521/XEPDB1"
APP_USER, APP_PASSWORD = "eq_app", "Root.123"
READER_USER, READER_PASSWORD = "eq_reader", "Root.123"
OLLAMA_MODEL = "llama3"

st.set_page_config(page_title="Earthquake Preparedness", page_icon="🌍", layout="wide",
                   initial_sidebar_state="expanded")

# ---------------------------------------------------------------------
# Look and feel: one light palette, one accent colour
# ---------------------------------------------------------------------
ACCENT = "#475467"                     # charts: neutral grey
INK, MUTED, LINE = "#101828", "#667085", "#EAECF0"
DARK = "#1F2937"                       # buttons and highlights
BADGE = {   # soft colours only where they carry meaning (risk / alert level)
    "CRITICAL": ("#FEF3F2", "#B42318"), "SEVERE": ("#FEF3F2", "#B42318"),
    "HIGH": ("#FFF6ED", "#C4320A"),     "WARNING": ("#FFF6ED", "#C4320A"),
    "MEDIUM": ("#FEFBE8", "#A15C07"),   "WATCH": ("#FEFBE8", "#A15C07"),
    "LOW": ("#F2F4F7", "#344054"),
    "OPEN": ("#F2F4F7", "#344054"), "IN PROGRESS": ("#F2F4F7", "#344054"),
    "NEW": ("#F2F4F7", "#344054"), "ACK": ("#F9FAFB", "#667085"),
}

st.markdown(f"""
<style>
/* page: white, sidebar: light grey */
.stApp, [data-testid="stAppViewContainer"], [data-testid="stHeader"] {{background: #FFFFFF; color: {INK};}}
[data-testid="stSidebar"] {{background: #F9FAFB; border-right: 1px solid {LINE};}}
[data-testid="stSidebar"] * {{color: {INK};}}
.block-container {{padding-top: 1.6rem; max-width: 1250px;}}
h1, h2, h3, h4, p, li, label, span {{color: {INK};}}
h1 {{font-weight: 700; letter-spacing: -0.02em; font-size: 2.1rem;}}
h3 {{font-weight: 600;}}

/* top bar */
[data-testid="stAppDeployButton"], [data-testid="stToolbar"] {{display: none;}}
.brand {{font-weight: 700; font-size: 1.05rem; color: {INK};}}
.userline {{text-align: right; color: {MUTED}; font-size: .85rem; margin-top: -6px;}}
.dot {{display: inline-block; width: 8px; height: 8px; border-radius: 50%; margin-right: 6px;}}
.topline {{border-bottom: 1px solid {LINE}; margin: 4px 0 18px;}}

/* cards */
[data-testid="stMetric"] {{background: #F9FAFB; border: 1px solid {LINE}; border-radius: 10px; padding: 16px 20px;}}
[data-testid="stMetricLabel"] * {{color: {MUTED} !important; font-weight: 500;}}
[data-testid="stMetricValue"] {{color: {INK}; font-weight: 600;}}
[data-testid="stForm"] {{background: #FFFFFF; border: 1px solid {LINE}; border-radius: 10px; padding: 1.1rem 1.3rem;}}
[data-testid="stDataFrame"] {{border: 1px solid {LINE}; border-radius: 8px;}}
.card {{background: #F9FAFB; border: 1px solid {LINE}; border-radius: 10px; padding: 14px 18px; margin: 8px 0 12px;}}
.muted {{color: {MUTED}; font-size: .92rem;}}
.rule {{display: inline-block; background: #F2F4F7; color: #344054; border: 1px solid {LINE};
    border-radius: 6px; padding: 0 8px; font-size: .78rem; font-weight: 600; margin-right: 6px;}}

/* buttons: dark grey primary, white secondary */
.stButton > button, .stFormSubmitButton > button {{border-radius: 8px; font-weight: 600;
    background: #FFFFFF; color: {DARK}; border: 1px solid #D0D5DD;}}
.stButton > button:hover, .stFormSubmitButton > button:hover {{border-color: {DARK}; color: {DARK};}}
button[kind="primary"], button[kind="primaryFormSubmit"] {{background: {DARK} !important;
    color: #FFFFFF !important; border: 1px solid {DARK} !important;}}
button[kind="primary"] *, button[kind="primaryFormSubmit"] * {{color: #FFFFFF !important;}}
button[kind="primary"]:hover, button[kind="primaryFormSubmit"]:hover {{background: #344054 !important;}}

/* tabs, inputs, radio, toggle: grey instead of red */
[data-baseweb="tab-highlight"] {{background-color: {DARK} !important;}}
[data-baseweb="tab"][aria-selected="true"] p {{color: {DARK}; font-weight: 600;}}
[data-baseweb="input"]:focus-within, [data-baseweb="select"] > div:focus-within,
[data-baseweb="textarea"]:focus-within {{border-color: {DARK} !important;}}
[data-baseweb="radio"] div:first-child {{border-color: {DARK} !important;}}
[data-testid="stSidebar"] [role="radiogroup"] label {{padding: 4px 0;}}
</style>
""", unsafe_allow_html=True)


def badge_style(value):
    colors = BADGE.get(str(value).upper().replace("_", " "))
    return f"background-color: {colors[0]}; color: {colors[1]}; font-weight: 600;" if colors else ""


def table(df, badge_cols=(), height=None):
    """Light table: 1 decimal for decimals, thousands separators, coloured level columns."""
    cols = [c for c in badge_cols if c in df.columns]
    styler = df.style.format(precision=1, thousands=",", na_rep="-")
    if cols:
        styler = styler.map(badge_style, subset=cols)
    if height:
        st.dataframe(styler, hide_index=True, use_container_width=True, height=height)
    else:
        st.dataframe(styler, hide_index=True, use_container_width=True)


def bar_chart(df, value, label, height=None, horizontal=True):
    axis = dict(labelColor="#344054", titleColor="#344054", gridColor=LINE, domainColor=LINE, tickColor=LINE)
    if horizontal:
        enc = dict(x=alt.X(f"{value}:Q", title=value.replace("_", " ")),
                   y=alt.Y(f"{label}:N", sort="-x", title=None))
    else:
        enc = dict(x=alt.X(f"{label}:N", sort=None, title=None),
                   y=alt.Y(f"{value}:Q", title=value.replace("_", " ")))
    chart = (alt.Chart(df).mark_bar(color=ACCENT, cornerRadiusEnd=3)
             .encode(**enc, tooltip=[label, value])
             .properties(height=height or max(180, 26 * len(df)), background="#FFFFFF")
             .configure_axis(**axis).configure_view(strokeWidth=0))
    st.altair_chart(chart, use_container_width=True)


def note(rule, text):
    st.markdown(f'<span class="rule">{rule}</span><span class="muted">{text}</span>', unsafe_allow_html=True)


# =====================================================================
# Database helpers
# =====================================================================
@st.cache_resource
def app_conn():
    return oracledb.connect(user=APP_USER, password=APP_PASSWORD, dsn=DSN)


@st.cache_resource
def reader_conn():
    return oracledb.connect(user=READER_USER, password=READER_PASSWORD, dsn=DSN)


def query(sql, params=None, conn=None):
    cur = (conn or app_conn()).cursor()
    cur.execute(sql, params or {})
    cols = [d[0] for d in cur.description]
    return pd.DataFrame(cur.fetchall(), columns=cols)


def error_text(exc):
    return exc.args[0].message.splitlines()[0]


def run(procedure, *args):
    """Call a PL/SQL procedure. Returns (ok, DBMS_OUTPUT lines or error message)."""
    conn = app_conn()
    cur = conn.cursor()
    cur.callproc("dbms_output.disable")
    cur.callproc("dbms_output.enable", [None])
    try:
        cur.callproc(procedure, list(args))
    except oracledb.DatabaseError as exc:
        conn.rollback()
        return False, error_text(exc)
    line, status, lines = cur.var(str), cur.var(int), []
    while True:
        cur.callproc("dbms_output.get_line", (line, status))
        if status.getvalue() != 0:
            break
        lines.append(line.getvalue() or "")
    return True, lines


def act(procedure, *args, success=None):
    """Run an action, keep its result, refresh the page so the tables update."""
    ok, out = run(procedure, *args)
    if ok:
        msg = success or next((l[4:] for l in out if l.startswith("OK: ")), "Done.")
        st.session_state.flash = ("success", msg, out)
    else:
        st.session_state.flash = ("error", out, None)
    st.rerun()


def show_error(msg):
    code, _, text = msg.partition(": ")
    st.error(f"**{text or msg}**  \n`{code}` returned by the database")


def show_flash():
    flash = st.session_state.pop("flash", None)
    if not flash:
        return
    kind, msg, details = flash
    if kind == "success":
        st.success(msg)
        if details and not any(l.startswith("OK: ") for l in details):
            with st.expander("Output from the database", expanded=True):
                st.code("\n".join(details), language=None)
    else:
        show_error(msg)


def allowed(action):
    """Ask PL/SQL whether the signed-in user may do this; stop the page if not."""
    ok, out = run("pkg_security.begin_action", user_id, action)
    run("pkg_security.end_action")
    if not ok:
        show_error(out)
        st.stop()


@st.cache_data(ttl=120)
def region_names():
    return query("SELECT region_name FROM regions ORDER BY region_name").REGION_NAME.tolist()


@st.cache_data(ttl=120)
def regions_with_history():
    """Regions with enough monthly history for trend charts (named single events excluded)."""
    return query("""SELECT DISTINCT g.region_name FROM v_monthly_damaging m
                    JOIN regions g ON g.region_id = m.region_id ORDER BY g.region_name""").REGION_NAME.tolist()


@st.cache_data(ttl=120)
def busy_regions(min_events=100):
    """Regions with at least min_events earthquakes, busiest first."""
    return query("""SELECT region_name FROM regions WHERE event_count >= :n
                    ORDER BY event_count DESC""", {"n": min_events}).REGION_NAME.tolist()


def region_select(label, key, default="Japan", names=None):
    names = names or region_names()
    return st.selectbox(label, names, index=names.index(default) if default in names else 0, key=key)


# =====================================================================
# Sidebar: sign in as a user, role-based menu
# =====================================================================
users = query("""SELECT u.user_id, u.username, u.full_name, r.role_name, u.is_active
                 FROM app_users u JOIN roles r ON r.role_id = u.role_id ORDER BY u.user_id""")
labels = [f"{r.FULL_NAME} ({r.ROLE_NAME.title()})" for r in users.itertuples()]

PAGES = {
    "ADMIN":   ["Dashboard", "Data loads", "Users and roles", "Alert thresholds",
                "Correct an event", "Explore data", "Ask the system", "History"],
    "ANALYST": ["Dashboard", "Record and review", "Alert desk", "Risk and forecast",
                "Explore data", "Ask the system", "History"],
    "OFFICER": ["Dashboard", "My regions", "My alerts", "Preparedness plans",
                "Explore data", "Ask the system"],
}
ALL_PAGES = list(dict.fromkeys(p for ps in PAGES.values() for p in ps))

# Top bar: app name on the left, signed-in user on the far right, then a line
bar_left, bar_right = st.columns([3, 1.4], vertical_alignment="center")
with bar_left:
    st.markdown('<div class="brand">Earthquake Preparedness System</div>', unsafe_allow_html=True)
with bar_right:
    who = st.selectbox("Signed in as", labels, key="who", label_visibility="collapsed")
    me = users.iloc[labels.index(who)]
    user_id, role = int(me.USER_ID), me.ROLE_NAME
    dot = "#12B76A" if me.IS_ACTIVE == "Y" else "#F04438"
    st.markdown(f'<div class="userline"><span class="dot" style="background:{dot}"></span>'
                f'{me.USERNAME} &middot; {role.title()} &middot; '
                f'{"Active" if me.IS_ACTIVE == "Y" else "Inactive"}</div>', unsafe_allow_html=True)
st.markdown('<div class="topline"></div>', unsafe_allow_html=True)

with st.sidebar:
    st.markdown('<p class="muted">Global monitoring and risk analytics</p>', unsafe_allow_html=True)
    page = st.radio("Menu", ALL_PAGES if st.session_state.get("demo") else PAGES[role])
    st.divider()
    st.toggle("Show every page (demo)", key="demo",
              help="Also shows other roles' pages, so you can see the database refuse them.")

st.title(page)
show_flash()


# =====================================================================
# Pages
# =====================================================================
if page == "Dashboard":
    allowed("VIEW_REPORTS")
    m = query("""SELECT
        (SELECT COUNT(*) FROM earthquakes WHERE event_type = 'earthquake')    AS quakes,
        (SELECT COUNT(*) FROM region_risk WHERE risk_level = 'CRITICAL')      AS critical,
        (SELECT COUNT(*) FROM alerts WHERE status <> 'CLOSED')                AS open_alerts,
        (SELECT COUNT(*) FROM preparedness_plans WHERE status <> 'COMPLETED') AS open_plans
        FROM dual""").iloc[0]
    c = st.columns(4)
    c[0].metric("Earthquakes recorded", f"{int(m.QUAKES):,}")
    c[1].metric("Critical-risk regions", int(m.CRITICAL))
    c[2].metric("Open alerts", int(m.OPEN_ALERTS))
    c[3].metric("Unfinished plans", int(m.OPEN_PLANS))

    left, right = st.columns([3, 2], gap="large")
    with left:
        st.subheader("Regions to prepare first")
        top = query("""SELECT g.region_name AS "Region", k.risk_level AS "Risk",
                              ROUND(k.damaging_per_year, 1) AS "Damaging_per_year",
                              k.max_magnitude AS "Strongest", ROUND(k.risk_score) AS "Score"
                       FROM region_risk k JOIN regions g ON g.region_id = k.region_id
                       ORDER BY k.risk_score DESC FETCH FIRST 10 ROWS ONLY""")
        if top.empty:
            st.info("No risk data yet. An analyst must run **Compute region risk**.")
        else:
            bar_chart(top, "Damaging_per_year", "Region")
            table(top.rename(columns={"Damaging_per_year": "Damaging per year"}), ["Risk"])
    with right:
        st.subheader("Forecast: next 12 months")
        fc = query("""SELECT region_name AS "Region", last_12m AS "Last 12 months",
                             next_12m AS "Next 12 months"
                      FROM v_q5_forecast ORDER BY next_12m DESC FETCH FIRST 10 ROWS ONLY""")
        if fc.empty:
            st.info("No forecast yet. An analyst must run **Run forecast**.")
        else:
            fc["Trend"] = (fc["Next 12 months"] > fc["Last 12 months"]).map(
                {True: "Rising", False: "Stable or falling"})
            table(fc)
        st.markdown('<p class="muted">Damaging = magnitude 5+ and shallower than 70 km. '
                    'These are planning rates, not predictions of individual earthquakes.</p>',
                    unsafe_allow_html=True)

elif page == "Data loads":
    allowed("RUN_LOAD")
    runs = query("""SELECT load_id AS "Load", source_file AS "File", status AS "Status",
                           rows_read AS "Read", rows_loaded AS "Loaded", rows_rejected AS "Rejected",
                           TO_CHAR(started_at, 'YYYY-MM-DD HH24:MI') AS "Started"
                    FROM load_runs ORDER BY load_id DESC""")
    table(runs)
    if not runs.empty:
        load_id = st.selectbox("Load", runs["Load"].tolist())
        c1, c2 = st.columns(2, gap="large")
        with c1:
            st.subheader("Rejected rows by reason")
            rej = query("""SELECT REGEXP_SUBSTR(reject_reason, '^[A-Z_]+') AS "Reason", COUNT(*) AS "Rows"
                           FROM eq_rejects WHERE load_id = :l GROUP BY REGEXP_SUBSTR(reject_reason, '^[A-Z_]+')
                           ORDER BY 2 DESC""", {"l": load_id})
            if rej.empty:
                st.info("No rejected rows in this load.")
            else:
                bar_chart(rej, "Rows", "Reason")
        with c2:
            st.subheader("Load report")
            ok, out = run("pkg_etl.print_report", load_id)
            st.code("\n".join(out) if ok else out, language=None)
        st.subheader("Data quality: how complete each raw column is")
        dq = query("""SELECT column_name AS "Column", pct_complete AS "Complete_pct"
                      FROM v_data_quality WHERE load_id = :l ORDER BY pct_complete""", {"l": load_id})
        if not dq.empty:
            bar_chart(dq, "Complete_pct", "Column")
        st.subheader("Summary table (materialized view)")
        st.markdown('<p class="muted">Pre-computed region-by-year totals, refreshed after each load '
                    'instead of being recalculated on every query.</p>', unsafe_allow_html=True)
        if st.button("Refresh summary table", type="primary"):
            act("refresh_gold_layer", user_id)
        st.subheader("Examples of rejected rows (kept, with their reason)")
        table(query("""SELECT reject_reason AS "Reason", event_id_raw AS "Event", mag_raw AS "Magnitude",
                              depth_raw AS "Depth", place_raw AS "Place"
                       FROM eq_rejects WHERE load_id = :l FETCH FIRST 15 ROWS ONLY""", {"l": load_id}))
        st.subheader("Region codes merged into one region (cleaning decision)")
        table(query("""SELECT a.alias AS "Code in the data", r.region_name AS "Stored as"
                       FROM region_aliases a JOIN regions r ON r.region_id = a.region_id ORDER BY a.alias"""))

elif page == "Users and roles":
    allowed("MANAGE_USERS")
    view = users.rename(columns={"FULL_NAME": "Name", "USERNAME": "Username", "ROLE_NAME": "Role"})
    view["Account"] = users.IS_ACTIVE.map({"Y": "Active", "N": "Inactive"})
    table(view[["Name", "Username", "Role", "Account"]])
    with st.form("account"):
        st.markdown("**Activate or deactivate an account**")
        target = st.selectbox("User", labels)
        tid = int(users.iloc[labels.index(target)].USER_ID)
        active = st.radio("Account", ["Y", "N"], horizontal=True,
                          format_func=lambda v: "Active" if v == "Y" else "Inactive")
        note("Access", "An inactive user cannot do any action (ORA-20001).")
        if st.form_submit_button("Save", type="primary"):
            act("pkg_admin.set_user_active", user_id, tid, active)
    with st.expander("What each role may do (role_permissions)"):
        perms = query("""SELECT r.role_name AS "Role", LISTAGG(p.action_code, ', ')
                                WITHIN GROUP (ORDER BY p.action_code) AS "Allowed actions"
                         FROM role_permissions p JOIN roles r ON r.role_id = p.role_id
                         GROUP BY r.role_name ORDER BY r.role_name""")
        table(perms)

elif page == "Alert thresholds":
    allowed("SET_THRESHOLD")
    thr = query("""SELECT g.region_name AS "Region", t.min_alert_mag AS "Alert from magnitude"
                   FROM alert_thresholds t JOIN regions g ON g.region_id = t.region_id
                   ORDER BY g.region_name""")
    st.markdown('<p class="muted">Regions without their own threshold alert from magnitude 6.0.</p>',
                unsafe_allow_html=True)
    if not thr.empty:
        table(thr)
    with st.form("threshold"):
        reg = region_select("Region", "thr_reg")
        mag = st.number_input("Alert from magnitude", value=5.5, step=0.5, format="%.1f")
        note("R4", "The threshold must be between 4.0 and 9.0, and only an admin can set it.")
        if st.form_submit_button("Save threshold", type="primary"):
            act("pkg_admin.set_threshold", user_id, reg, mag)

elif page == "Correct an event":
    allowed("CORRECT_EVENT")
    note("R5", "Reviewed events are locked. Only an admin can correct them.")
    reviewed = query("""SELECT event_id, magnitude FROM earthquakes
                        WHERE review_status = 'reviewed' AND place_text LIKE 'Recorded by%'
                        ORDER BY created_at DESC FETCH FIRST 20 ROWS ONLY""")
    with st.form("correct"):
        default = reviewed.EVENT_ID.iloc[0] if not reviewed.empty else "demo002"
        ev_id = st.text_input("Event ID", default)
        mag = st.number_input("Correct magnitude", value=7.1, step=0.1, format="%.1f")
        if st.form_submit_button("Save correction", type="primary"):
            act("pkg_admin.correct_event", user_id, ev_id.strip(), mag)

elif page == "Record and review":
    allowed("RECORD_EVENT")
    st.subheader("Record a new earthquake")
    with st.form("record"):
        c1, c2, c3 = st.columns(3)
        event_id = c1.text_input("Event ID", "demo002")
        names = region_names()
        reg = c1.selectbox("Region", names, index=names.index("Japan") if "Japan" in names else 0)
        magnitude = c2.number_input("Magnitude", value=7.3, step=0.1, format="%.1f")
        depth = c2.number_input("Depth (km)", value=15.0, step=1.0)
        lat = c3.number_input("Latitude", value=36.2, format="%.4f")
        lon = c3.number_input("Longitude", value=140.1, format="%.4f")
        note("R1", "Magnitude -1 to 10, depth -10 to 800 km, coordinates on Earth.")
        note("R3", "The database classifies the event and creates an alert automatically.")
        if st.form_submit_button("Record earthquake", type="primary"):
            now = dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)
            act("pkg_analyst.record_event", user_id, event_id.strip(), now, lat, lon, depth,
                magnitude, reg, success=f"Earthquake {event_id.strip()} recorded in {reg}.")

    st.subheader("Review an event")
    pending = query("""SELECT e.event_id, g.region_name, e.magnitude,
                              TO_CHAR(e.event_time, 'YYYY-MM-DD HH24:MI') AS t
                       FROM earthquakes e JOIN regions g ON g.region_id = e.region_id
                       WHERE e.review_status = 'automatic'
                       ORDER BY e.created_at DESC FETCH FIRST 30 ROWS ONLY""")
    if pending.empty:
        st.info("No events waiting for review.")
    else:
        opts = {f"{r.EVENT_ID} · {r.REGION_NAME} · M{r.MAGNITUDE} · {r.T}": r.EVENT_ID
                for r in pending.itertuples()}
        ev = st.selectbox("Event waiting for review", list(opts))
        note("R5", "Once reviewed, the event is locked; only an admin can correct it.")
        if st.button("Mark as reviewed", type="primary"):
            act("pkg_analyst.review_event", user_id, opts[ev])

    st.subheader("Try to change a reviewed event directly")
    st.markdown('<p class="muted">This sends a plain UPDATE, not a package call, to show that the '
                'trigger trg_eq_lock_reviewed protects the data even outside the application.</p>',
                unsafe_allow_html=True)
    lock_id = st.text_input("Reviewed event ID", "demo002", key="lock")
    if st.button("Send UPDATE earthquakes SET magnitude = 6.0"):
        try:
            cur = app_conn().cursor()
            cur.execute("UPDATE earthquakes SET magnitude = 6.0 WHERE event_id = :e", {"e": lock_id.strip()})
            app_conn().rollback()
            st.warning(f"{cur.rowcount} row(s) would change: the event is not reviewed yet (rolled back).")
        except oracledb.DatabaseError as exc:
            app_conn().rollback()
            show_error(error_text(exc))

elif page == "Alert desk":
    allowed("HANDLE_ALERT")
    alerts = query("""SELECT a.alert_id, a.alert_level, a.status, g.region_name, e.magnitude,
                             TO_CHAR(e.event_time, 'YYYY-MM-DD HH24:MI') AS t
                      FROM alerts a JOIN earthquakes e ON e.event_id = a.event_id
                      JOIN regions g ON g.region_id = a.region_id
                      WHERE a.status <> 'CLOSED'
                      ORDER BY e.event_time DESC FETCH FIRST 100 ROWS ONLY""")
    if alerts.empty:
        st.info("No open alerts. Record a strong earthquake to see one created automatically.")
    else:
        table(pd.DataFrame({"Alert": alerts.ALERT_ID, "Level": alerts.ALERT_LEVEL,
                            "Status": alerts.STATUS, "Region": alerts.REGION_NAME,
                            "Magnitude": alerts.MAGNITUDE, "Time (UTC)": alerts.T}),
              ["Level", "Status"])
        opts = {f"#{r.ALERT_ID} · {r.ALERT_LEVEL} · {r.REGION_NAME} · M{r.MAGNITUDE} ({r.STATUS})": r.ALERT_ID
                for r in alerts.itertuples()}
        chosen = opts[st.selectbox("Alert", list(opts))]
        c1, c2 = st.columns(2)
        if c1.button("Acknowledge", use_container_width=True):
            act("pkg_analyst.handle_alert", user_id, int(chosen), "ACK")
        if c2.button("Close", type="primary", use_container_width=True):
            act("pkg_analyst.handle_alert", user_id, int(chosen), "CLOSED")

elif page == "Risk and forecast":
    allowed("COMPUTE_RISK")
    c1, c2 = st.columns(2, gap="large")
    with c1:
        st.subheader("Region risk")
        note("R7", "When a region's level rises, its preparedness plans are created automatically.")
        if st.button("Compute region risk", type="primary"):
            act("pkg_analyst.compute_risk", user_id, success="Region risk updated.")
        levels = query("""SELECT risk_level AS "Risk", COUNT(*) AS "Regions" FROM region_risk
                          GROUP BY risk_level""")
        if not levels.empty:
            order = ["CRITICAL", "HIGH", "MEDIUM", "LOW"]
            levels = levels.set_index("Risk").reindex(order).dropna().reset_index()
            levels["Regions"] = levels["Regions"].astype(int)
            bar_chart(levels, "Regions", "Risk", horizontal=False, height=240)
    with c2:
        st.subheader("Forecast of damaging earthquakes")
        st.markdown('<p class="muted">Moving average vs linear regression, tested on the same '
                    '12 months; the lower error is used.</p>', unsafe_allow_html=True)
        if st.button("Run forecast", type="primary"):
            act("pkg_forecast.run_forecast", user_id, success="Forecast updated.")
        ev = query("""SELECT method AS "Method", ROUND(mae, 3) AS "Error (MAE)",
                             DECODE(is_chosen, 'Y', 'Used', '-') AS "Chosen"
                      FROM prediction_eval ORDER BY mae""")
        if not ev.empty:
            st.dataframe(ev, hide_index=True, use_container_width=True)
    st.subheader("Warnings from the forecast")
    ok, out = run("pkg_forecast.forecast_warnings", user_id)
    st.code("\n".join(out) if ok else out, language=None)

elif page == "My regions":
    allowed("WATCH_REGION")
    watched = query("""SELECT g.region_name AS "Region", NVL(k.risk_level, '-') AS "Risk",
                              g.event_count AS "Earthquakes", g.max_magnitude AS "Strongest",
                              TO_CHAR(w.added_at, 'YYYY-MM-DD') AS "Watching since"
                       FROM user_watchlist w JOIN regions g ON g.region_id = w.region_id
                       LEFT JOIN region_risk k ON k.region_id = w.region_id
                       WHERE w.user_id = :u ORDER BY g.region_name""", {"u": user_id})
    if watched.empty:
        st.info("You are not watching any region yet. Add one to receive its alerts and plans.")
    else:
        table(watched, ["Risk"])
    with st.form("watch"):
        reg = region_select("Add a region to watch", "watch_reg")
        if st.form_submit_button("Watch this region", type="primary"):
            act("pkg_officer.watch_region", user_id, reg)

elif page == "My alerts":
    allowed("VIEW_ALERTS")
    alerts = query("""SELECT a.alert_level AS "Level", g.region_name AS "Region",
                             e.magnitude AS "Magnitude", e.depth_km AS "Depth (km)",
                             TO_CHAR(e.event_time, 'YYYY-MM-DD HH24:MI') AS "Time (UTC)",
                             a.status AS "Status"
                      FROM alerts a JOIN earthquakes e ON e.event_id = a.event_id
                      JOIN regions g ON g.region_id = a.region_id
                      WHERE a.region_id IN (SELECT region_id FROM user_watchlist WHERE user_id = :u)
                      ORDER BY e.event_time DESC FETCH FIRST 50 ROWS ONLY""", {"u": user_id})
    if alerts.empty:
        st.info("No alerts in the regions you watch. Add regions on the My regions page.")
    else:
        table(alerts, ["Level", "Status"])

elif page == "Preparedness plans":
    allowed("MANAGE_PLAN")
    plans = query("""SELECT p.plan_id, g.region_name, p.risk_level, a.action_text, p.status, p.due_date
                     FROM preparedness_plans p JOIN regions g ON g.region_id = p.region_id
                     JOIN preparedness_actions a ON a.action_id = p.action_id
                     WHERE p.status <> 'COMPLETED'
                     AND p.region_id IN (SELECT region_id FROM user_watchlist WHERE user_id = :u)
                     ORDER BY p.due_date, p.plan_id""", {"u": user_id})
    if plans.empty:
        st.info("No unfinished plans in your watched regions. Add regions on the My regions page.")
    else:
        due = pd.to_datetime(plans.DUE_DATE)
        view = pd.DataFrame({
            "Plan": plans.PLAN_ID, "Region": plans.REGION_NAME, "Risk": plans.RISK_LEVEL,
            "Action": plans.ACTION_TEXT, "Status": plans.STATUS.str.replace("_", " "),
            "Due": due.dt.strftime("%Y-%m-%d") + due.lt(pd.Timestamp.today().normalize()).map(
                {True: " (overdue)", False: ""}),
        })
        table(view, ["Risk", "Status"])
        st.subheader("Work on a plan")
        options = {f"#{r.PLAN_ID} · {r.REGION_NAME} · {r.ACTION_TEXT} ({r.STATUS.replace('_', ' ').lower()})": r
                   for r in plans.itertuples()}
        chosen = options[st.selectbox("Plan", list(options))]
        c1, c2 = st.columns(2, gap="large")
        with c1:
            st.markdown("**Start the plan** (assigns it to you)")
            if st.button("Start plan", disabled=chosen.STATUS != "OPEN"):
                act("pkg_officer.start_plan", user_id, int(chosen.PLAN_ID))
        with c2:
            with st.form("complete"):
                note_text = st.text_area("What was done?")
                note("R6", "A plan cannot be completed without a note.")
                if st.form_submit_button("Mark as completed", type="primary"):
                    act("pkg_officer.complete_plan", user_id, int(chosen.PLAN_ID), note_text.strip() or None)

elif page == "Explore data":
    allowed("VIEW_REPORTS")
    st.markdown('<p class="muted">Read-only: these tables come from the database user EQ_READER, '
                'which can only read views.</p>', unsafe_allow_html=True)
    tabs = st.tabs(["Regions", "By year", "Hotspots", "Rolling 12 months", "Strong earthquakes",
                    "Forecast", "Your own query"])
    with tabs[0]:
        s = st.text_input("Search region", key="s0")
        table(query("""SELECT * FROM eq_app.v_ai_region_stats WHERE UPPER(region_name) LIKE UPPER(:s)
                       ORDER BY damaging_events DESC""", {"s": f"%{s}%"}, reader_conn()), ["RISK_LEVEL"])
    with tabs[1]:
        reg = region_select("Region (100+ earthquakes, busiest first)", "yr_reg", names=busy_regions())
        df = query("""SELECT TO_CHAR(year) AS year, earthquakes, m5_plus, max_magnitude
                      FROM eq_app.v_ai_yearly_counts WHERE region_name = :r ORDER BY year""",
                   {"r": reg}, reader_conn())
        if not df.empty:
            bar_chart(df, "EARTHQUAKES", "YEAR", horizontal=False, height=260)
        table(df)
    with tabs[2]:
        st.markdown('<p class="muted">Spatial binning: earthquakes grouped into 2 x 2 degree cells '
                    '(cell centre shown), busiest areas first.</p>', unsafe_allow_html=True)
        table(query("""SELECT cell_lat AS "Cell latitude", cell_lon AS "Cell longitude",
                              earthquakes AS "Earthquakes", damaging AS "Damaging",
                              max_magnitude AS "Strongest"
                       FROM eq_app.v_ai_hotspots ORDER BY damaging DESC, earthquakes DESC
                       FETCH FIRST 50 ROWS ONLY""", conn=reader_conn()))
    with tabs[3]:
        st.markdown('<p class="muted">Window functions: damaging earthquakes in the last 12 months, '
                    'recalculated for every month.</p>', unsafe_allow_html=True)
        reg2 = region_select("Region (regions with enough history)", "roll_reg", names=regions_with_history())
        ra = query("""SELECT month_start, damaging_this_month, rolling_12_months
                      FROM v_rolling_activity WHERE region_name = :r ORDER BY month_start""", {"r": reg2})
        if ra.empty:
            st.info("Not enough history for this region.")
        else:
            line = (alt.Chart(ra).mark_line(color=ACCENT, strokeWidth=2.5)
                    .encode(x=alt.X("MONTH_START:T", title=None),
                            y=alt.Y("ROLLING_12_MONTHS:Q", title="Damaging earthquakes, last 12 months"))
                    .properties(height=300, background="#FFFFFF")
                    .configure_axis(labelColor="#344054", titleColor="#344054", gridColor=LINE)
                    .configure_view(strokeWidth=0))
            st.altair_chart(line, use_container_width=True)
    with tabs[4]:
        table(query("SELECT * FROM eq_app.v_ai_strong_events ORDER BY magnitude DESC FETCH FIRST 200 ROWS ONLY",
                    conn=reader_conn()))
    with tabs[5]:
        table(query("SELECT * FROM eq_app.v_ai_forecast ORDER BY expected_damaging_next_12_months DESC",
                    conn=reader_conn()))
    with tabs[6]:
        own = st.text_area("SELECT query (eq_app.v_ai_region_stats, v_ai_yearly_counts, "
                           "v_ai_strong_events, v_ai_forecast, v_ai_open_plans)",
                           "SELECT region_name, year, m5_plus\nFROM eq_app.v_ai_yearly_counts\n"
                           "WHERE region_name = 'Japan'\nORDER BY year")
        if st.button("Run query", type="primary"):
            text = own.strip().rstrip(";")
            if not text.upper().startswith(("SELECT", "WITH")):
                st.error("Only SELECT queries are allowed here.")
            else:
                try:
                    table(query(text, conn=reader_conn()))
                except oracledb.DatabaseError as exc:
                    show_error(error_text(exc))

elif page == "Ask the system":
    allowed("VIEW_REPORTS")
    st.markdown('<p class="muted">A local AI model (Ollama) answers questions using only this system\'s '
                'data. It reads through EQ_READER, which can only SELECT from the v_ai_* views, '
                'so it can never change data, and it says so when the data cannot answer.</p>',
                unsafe_allow_html=True)

    cols = query("""SELECT table_name, LISTAGG(column_name, ', ') WITHIN GROUP (ORDER BY column_id) AS cols
                    FROM all_tab_columns WHERE owner = 'EQ_APP' AND table_name LIKE 'V\\_AI\\_%' ESCAPE '\\'
                    GROUP BY table_name""", conn=reader_conn())
    allowed_views = set(cols.TABLE_NAME)
    schema = "\n".join(f"EQ_APP.{r.TABLE_NAME}({r.COLS})" for r in cols.itertuples())
    forbidden = re.compile(r"\b(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|GRANT|REVOKE|TRUNCATE|"
                           r"EXEC|EXECUTE|BEGIN|DECLARE|CALL)\b", re.I)

    def ollama(prompt, max_tokens):
        body = json.dumps({"model": OLLAMA_MODEL, "prompt": prompt, "stream": False,
                           "keep_alive": "60m",            # keep the model loaded between questions
                           "options": {"temperature": 0, "num_predict": max_tokens, "num_ctx": 2048}}).encode()
        req = urllib.request.Request("http://localhost:11434/api/generate", body,
                                     {"Content-Type": "application/json"})
        return json.loads(urllib.request.urlopen(req, timeout=600).read())["response"].strip()

    def safe_sql(sql):
        sql = sql.strip().strip("`").replace("sql\n", "", 1).strip().rstrip(";")
        if not re.match(r"^(SELECT|WITH)\b", sql, re.I) or ";" in sql or forbidden.search(sql):
            return None
        used = {t.split(".")[-1].upper() for t in re.findall(r"\b(?:FROM|JOIN)\s+([\w.]+)", sql, re.I)}
        return sql if used and used <= allowed_views else None

    examples = ["Which 5 regions had the most damaging earthquakes, and what was their strongest magnitude?",
                "How many earthquakes of magnitude 5 or more did Japan have each year?",
                "Will an earthquake hit Kigali tomorrow?"]
    pick = st.selectbox("Example questions", ["(type your own)"] + examples)
    question = st.text_input("Your question", "" if pick == "(type your own)" else pick)
    st.caption(f"Model: {OLLAMA_MODEL} on this computer. The first question loads the model "
               "and can take 1-2 minutes; the next ones are faster.")
    if st.button("Ask", type="primary") and question.strip():
        with st.status("Step 1 of 3: writing a read-only SQL query...", expanded=True) as status:
            sql_prompt = f"""You write ONE Oracle SQL SELECT that answers the question, using ONLY these views:
{schema}
Rules:
- The views are ALREADY summarised: v_ai_region_stats has ONE row per region, v_ai_yearly_counts ONE row
  per region and year. Usually no GROUP BY is needed. If you use GROUP BY, every selected column that is
  not inside COUNT/SUM/MAX/MIN/AVG must be in the GROUP BY.
- Always write view names with the EQ_APP. prefix. Use FETCH FIRST n ROWS ONLY to limit rows.
- If these views cannot answer the question, reply exactly NO_DATA.
- Reply with the SQL only, no explanation, no semicolon.
Examples:
Q: Which 3 regions had the most earthquakes?
SELECT region_name, earthquakes FROM EQ_APP.V_AI_REGION_STATS ORDER BY earthquakes DESC FETCH FIRST 3 ROWS ONLY
Q: How many M5+ earthquakes did Chile have each year?
SELECT year, m5_plus FROM EQ_APP.V_AI_YEARLY_COUNTS WHERE region_name = 'Chile' ORDER BY year
Question: {question}"""
            try:
                sql = ollama(sql_prompt, 200)
            except Exception as exc:
                status.update(label="Could not reach the AI model", state="error")
                st.error(f"Ollama did not answer at localhost:11434 ({exc}). "
                         "Open a terminal and run: ollama serve")
                st.stop()
            if "NO_DATA" in sql.upper():
                status.update(label="Done", state="complete")
                st.markdown('<div class="card">I don\'t have that data. I can only answer from the earthquake '
                            'views in this system (region statistics, yearly counts, strong events, hotspots, '
                            'forecasts and preparedness plans).</div>', unsafe_allow_html=True)
                st.stop()

            rows, checked = None, None
            for attempt in (1, 2):                      # one self-correction if Oracle rejects the SQL
                checked = safe_sql(sql)
                if checked is None:
                    status.update(label="Refused: not a safe read-only query", state="error")
                    st.code(sql, language="sql")
                    st.stop()
                st.code(checked, language="sql")
                status.update(label="Step 2 of 3: reading the data as EQ_READER...")
                try:
                    rows = query(checked, conn=reader_conn())
                    break
                except oracledb.DatabaseError as exc:
                    err = error_text(exc)
                    if attempt == 2:
                        status.update(label="The AI could not write a working query", state="error")
                        show_error(err)
                        st.stop()
                    st.caption(f"Oracle rejected it ({err}). Asking the model to correct its query...")
                    status.update(label="Step 1 of 3: correcting the SQL...")
                    sql = ollama(sql_prompt + f"\n\nYour previous SQL was:\n{checked}\nOracle returned: {err}\n"
                                              "Write a corrected SQL query. Reply with the SQL only.", 200)
            if rows.empty:
                status.update(label="Done", state="complete")
                st.markdown('<div class="card">The views returned no rows, so I don\'t have data to answer that.'
                            '</div>', unsafe_allow_html=True)
                st.stop()
            table(rows.head(15))
            status.update(label="Step 3 of 3: writing the answer from these rows...")
            answer = ollama(f"""Answer the question in 2-4 sentences using ONLY the data rows below.
Do not add facts, do not guess, do not predict individual earthquakes. Mention the numbers.
If the rows do not answer the question, say "I don't have that data".
Question: {question}
Data rows:
{rows.head(15).to_string(index=False)}""", 250)
            status.update(label="Answer ready (click to see the SQL and the rows used)",
                          state="complete", expanded=False)
        st.markdown(f'<div class="card">{answer}</div>', unsafe_allow_html=True)

elif page == "History":
    allowed("VIEW_REPORTS")
    tab1, tab2, tab3 = st.tabs(["Audit log", "Recent alerts", "Automatic actions (triggers)"])
    with tab1:
        table(query("""SELECT TO_CHAR(action_time, 'YYYY-MM-DD HH24:MI:SS') AS "When",
                              username AS "Who", action AS "Action", table_name AS "Table",
                              record_key AS "Record", old_value AS "Before", new_value AS "After"
                       FROM audit_log ORDER BY audit_id DESC FETCH FIRST 200 ROWS ONLY"""), height=520)
    with tab2:
        table(query("""SELECT a.alert_id AS "Alert", a.alert_level AS "Level", a.status AS "Status",
                              g.region_name AS "Region", e.magnitude AS "Magnitude",
                              TO_CHAR(a.created_at, 'YYYY-MM-DD HH24:MI') AS "Created"
                       FROM alerts a JOIN regions g ON g.region_id = a.region_id
                       JOIN earthquakes e ON e.event_id = a.event_id
                       ORDER BY a.alert_id DESC FETCH FIRST 50 ROWS ONLY"""), ["Level", "Status"])
    with tab3:
        table(query("""SELECT trigger_name AS "Trigger", table_name AS "Table",
                              triggering_event AS "Fires on", status AS "Status"
                       FROM user_triggers ORDER BY table_name, trigger_name"""))
