# app.py - DeadlineRescue website (Streamlit)
#
# The website calls the PL/SQL packages for every action and shows what they print.
# All rules (login, roles, inactive accounts, own records, own course) are checked
# inside the database: when a rule is broken the page shows the Oracle error.
# The dashboard cards only READ the project's views (display, no rules).
#
# Run it from the finalproject folder:
#     python -m streamlit run app.py

import datetime as dt

import altair as alt
import oracledb
import pandas as pd
import streamlit as st

st.set_page_config(page_title="DeadlineRescue", page_icon="⏰", layout="wide")

DSN = "localhost:1521/XEPDB1"
DB_USER = "lecturer"

# colours (mauve dashboard, inspired by the mood board)
MAUVE, MAUVE_DARK, ROSE, TEAL, AMBER = "#8E6E86", "#5E4659", "#E0697A", "#6FB7B0", "#F2B84B"


# ==================================================================
# 1. Style
# ==================================================================

st.markdown("""
<style>
.block-container {padding-top: 1.6rem; padding-bottom: 2rem;}
header[data-testid="stHeader"] {background: transparent;}

/* sidebar = the left panel of the mood board */
section[data-testid="stSidebar"] {background: #F7F1EC; border-right: 1px solid #E7DAE2;}
section[data-testid="stSidebar"] .stRadio label {padding: 10px 14px; border-radius: 12px;
        margin-bottom: 4px; width: 100%; font-weight: 600; color: #5E4659;}
section[data-testid="stSidebar"] .stRadio label:hover {background: #EADCE5;}
section[data-testid="stSidebar"] .stRadio label:has(input:checked) {background: #FFFFFF;
        box-shadow: 0 2px 8px rgba(94,70,89,.12);}
section[data-testid="stSidebar"] .stRadio div[role="radiogroup"] label > div:first-child {display: none;}

/* cards */
.card {background: #F7F1EC; border-radius: 18px; padding: 18px 20px; margin-bottom: 14px;
       box-shadow: 0 2px 10px rgba(94,70,89,.08);}
.card h4 {margin: 0 0 10px 0; color: #5E4659; font-size: 1rem;}
.ring-card {background: #8E6E86; border-radius: 18px; padding: 14px 10px 6px 10px;
            text-align: center; color: #FFFFFF; margin-bottom: 14px;}
.ring-card .label {font-size: .9rem; opacity: .9;}
.hello {font-size: 2rem; font-weight: 700; color: #5E4659; letter-spacing: .5px; margin: 0;}
.sub {color: #8E6E86; margin-top: 2px;}
.pill {display: inline-block; background: #FFFFFF; border-radius: 999px; padding: 6px 14px;
       color: #5E4659; font-weight: 600; box-shadow: 0 1px 4px rgba(94,70,89,.15);}

/* event rows (like "upcoming events") */
.event {display: flex; align-items: center; gap: 12px; background: #FFFFFF; border-radius: 999px;
        padding: 6px 14px 6px 6px; margin-bottom: 8px;}
.event .day {min-width: 46px; height: 46px; border-radius: 50%; background: #EADCE5;
        display: flex; flex-direction: column; align-items: center; justify-content: center;
        color: #5E4659; font-weight: 700; line-height: 1;}
.event .day small {font-size: .65rem; font-weight: 600;}
.event .txt {flex: 1; color: #5E4659; font-size: .9rem;}
.event .txt b {display: block;}
.tag {border-radius: 999px; padding: 3px 10px; font-size: .75rem; font-weight: 700;}
.tag.ok {background: #DDF0EE; color: #2F7C75;}
.tag.no {background: #FBE1E5; color: #B23A4C;}
.tag.HIGH {background: #FBE1E5; color: #B23A4C;}
.tag.MEDIUM {background: #FDF0D5; color: #A06B00;}
.tag.LOW {background: #DDF0EE; color: #2F7C75;}

/* avatar */
.avatar {width: 64px; height: 64px; border-radius: 50%; background: linear-gradient(135deg,#6FB7B0,#8E6E86);
         color: white; display: flex; align-items: center; justify-content: center;
         font-size: 1.4rem; font-weight: 700; margin-bottom: 8px;}
.brand {font-size: 1.5rem; font-weight: 700; color: #5E4659; margin-bottom: 14px;}
.brand span {color: #6FB7B0;}

/* package output */
.out-title {color: #5E4659; font-weight: 700; margin: 6px 0;}
</style>
""", unsafe_allow_html=True)


# ==================================================================
# 2. Database helpers
# ==================================================================

@st.cache_resource
def get_connection(password):
    return oracledb.connect(user=DB_USER, password=password, dsn=DSN)


def run_proc(name, params):
    """Call a package procedure. Returns (printed lines, Oracle error or None)."""
    with conn.cursor() as cur:
        cur.callproc("dbms_output.enable", [None])
        error = None
        try:
            cur.callproc(name, params)
        except oracledb.DatabaseError as e:
            error = e.args[0].message.splitlines()[0]
        lines, line_var, status_var = [], cur.var(str), cur.var(int)
        while True:
            cur.callproc("dbms_output.get_line", (line_var, status_var))
            if status_var.getvalue() != 0:
                break
            lines.append(line_var.getvalue() or "")
    return lines, error


def show(lines, error, success="Done"):
    """Package output in a card; the Oracle error in red when a rule stops the action."""
    if error:
        st.error(error, icon="⛔")
    else:
        st.toast(success, icon="✅")
    if lines:
        st.markdown('<div class="out-title">What the database answered</div>', unsafe_allow_html=True)
        st.code("\n".join(lines), language=None)
    elif not error:
        st.info("Nothing to show.")


def q(sql, **binds):
    """Read-only query for the dashboard cards, returned as a DataFrame."""
    with conn.cursor() as cur:
        cur.execute(sql, binds)
        cols = [c[0].lower() for c in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


def one(sql, **binds):
    df = q(sql, **binds)
    return None if df.empty else df.iloc[0, 0]


# ==================================================================
# 3. Small drawing helpers
# ==================================================================

def ring(pct, color, label, centre=None):
    """Donut ring like the mood board (pure SVG, no library)."""
    pct = 0 if pct is None else max(0, min(100, float(pct)))
    r, c = 42, 2 * 3.1416 * 42
    dash = c * pct / 100
    centre = centre if centre is not None else f"{pct:.0f}%"
    return f"""
    <div class="ring-card">
      <div class="label">{label}</div>
      <svg width="130" height="130" viewBox="0 0 120 120">
        <circle cx="60" cy="60" r="{r}" fill="none" stroke="rgba(255,255,255,.18)" stroke-width="10"/>
        <circle cx="60" cy="60" r="{r}" fill="none" stroke="{color}" stroke-width="10"
                stroke-linecap="round" stroke-dasharray="{dash:.1f} {c:.1f}"
                transform="rotate(-90 60 60)">
          <animate attributeName="stroke-dasharray" from="0 {c:.1f}" to="{dash:.1f} {c:.1f}" dur="0.9s"/>
        </circle>
        <text x="60" y="66" text-anchor="middle" font-size="20" font-weight="700" fill="white">{centre}</text>
      </svg>
    </div>"""


def event_row(date, title, detail, tag_text=None, tag_class="ok"):
    tag = f'<span class="tag {tag_class}">{tag_text}</span>' if tag_text else ""
    return f"""
    <div class="event">
      <div class="day">{date:%d}<small>{date:%b}</small></div>
      <div class="txt"><b>{title}</b>{detail}</div>{tag}
    </div>"""


def card(title, body_html):
    st.markdown(f'<div class="card"><h4>{title}</h4>{body_html}</div>', unsafe_allow_html=True)


LOGIN_ART = """
<svg viewBox="0 0 420 360" width="100%" xmlns="http://www.w3.org/2000/svg">
  <circle cx="250" cy="180" r="170" fill="#EADCE5"/>
  <circle cx="250" cy="180" r="120" fill="#E0CFDA"/>
  <!-- laptop -->
  <polygon points="150,230 290,230 330,270 110,270" fill="#5E4659"/>
  <rect x="160" y="110" width="120" height="118" rx="8" fill="#5E4659"/>
  <rect x="168" y="118" width="104" height="100" rx="4" fill="#FFFFFF"/>
  <rect x="180" y="132" width="60" height="8" rx="4" fill="#6FB7B0"/>
  <rect x="180" y="148" width="80" height="6" rx="3" fill="#EADCE5"/>
  <rect x="180" y="160" width="70" height="6" rx="3" fill="#EADCE5"/>
  <circle cx="200" cy="192" r="14" fill="none" stroke="#E0697A" stroke-width="5"
          stroke-dasharray="60 88" transform="rotate(-90 200 192)"/>
  <circle cx="240" cy="192" r="14" fill="none" stroke="#F2B84B" stroke-width="5"
          stroke-dasharray="40 88" transform="rotate(-90 240 192)"/>
  <!-- mug -->
  <rect x="96" y="214" width="34" height="40" rx="6" fill="#FFFFFF"/>
  <rect x="96" y="214" width="34" height="10" rx="5" fill="#E0697A"/>
  <path d="M130 224 q16 4 0 20" stroke="#FFFFFF" stroke-width="5" fill="none"/>
  <!-- plant -->
  <rect x="330" y="230" width="38" height="40" rx="6" fill="#FFFFFF"/>
  <path d="M349 230 C340 190 320 180 318 160 C336 175 345 195 349 230" fill="#6FB7B0"/>
  <path d="M349 230 C356 185 372 172 380 150 C366 178 360 200 349 230" fill="#4E9C95"/>
  <path d="M349 230 C348 196 350 176 352 150 C356 180 354 205 349 230" fill="#8ACFC8"/>
  <!-- clock -->
  <circle cx="330" cy="90" r="26" fill="#FFFFFF"/>
  <line x1="330" y1="90" x2="330" y2="74" stroke="#5E4659" stroke-width="4" stroke-linecap="round"/>
  <line x1="330" y1="90" x2="342" y2="96" stroke="#E0697A" stroke-width="4" stroke-linecap="round"/>
</svg>
"""


# ==================================================================
# 4. Login page (shown until someone is logged in)
# ==================================================================

def login(username):
    """session_pkg decides who this is; unknown or inactive users raise an Oracle error."""
    with conn.cursor() as cur:
        cur.callproc("session_pkg.set_user", [username])
        return cur.callfunc("session_pkg.get_role", str)


if "user" not in st.session_state:
    st.markdown("<style>section[data-testid='stSidebar']{display:none;}</style>", unsafe_allow_html=True)
    left, right = st.columns([1, 1.2], gap="large")

    with left:
        st.markdown('<div class="brand" style="margin-top:40px">Deadline<span>Rescue</span></div>',
                    unsafe_allow_html=True)
        st.markdown('<p class="hello">Welcome back</p>'
                    '<p class="sub">Never miss a deadline again: reminders, progress and support in one place.</p>',
                    unsafe_allow_html=True)
        with st.form("login"):
            password = st.text_input("Database password", type="password")
            username = st.text_input("Username", placeholder="e.g. STU_24734, LEC_AAA, ADMIN1")
            submitted = st.form_submit_button("Log in", type="primary", use_container_width=True)

        if submitted:
            if not password or not username.strip():
                st.warning("Enter the password and a username.")
            else:
                try:
                    conn = get_connection(password)
                    role = login(username.strip().upper())
                    st.session_state.update(user=username.strip().upper(), role=role, pwd=password)
                    st.rerun()
                except oracledb.DatabaseError as e:
                    # wrong password, unknown user (-20001) or inactive account (-20002, rule 3)
                    st.error(e.args[0].message.splitlines()[0], icon="⛔")
        st.caption("Try LEC_GGG to see an inactive account refused by the database (rule 3).")

    with right:
        st.markdown(LOGIN_ART, unsafe_allow_html=True)
    st.stop()


# ---------- logged in ----------
conn = get_connection(st.session_state["pwd"])
user, role = st.session_state["user"], st.session_state["role"]
today = one("select fn_today from dual").date()

PAGES = {
    "STUDENT":  ["🏠  Dashboard", "📅  My deadlines", "📈  My progress", "🔔  My reminders", "🤝  Ask for support"],
    "LECTURER": ["🏠  Dashboard", "🎓  My students", "📅  Deadlines", "🤝  Support cases"],
    "ADMIN":    ["🏠  Dashboard", "👥  Users", "🗓️  System date", "🔔  Reminders"],
}

with st.sidebar:
    st.markdown('<div class="brand">Deadline<span>Rescue</span></div>', unsafe_allow_html=True)
    initials = user.split("_")[-1][:3]
    st.markdown(f'<div class="avatar">{initials}</div><b style="color:{MAUVE_DARK}">{user}</b><br>'
                f'<span style="color:{MAUVE}">{role.title()}</span>', unsafe_allow_html=True)
    st.write("")
    page = st.radio("Menu", PAGES.get(role, ["🏠  Dashboard"]), label_visibility="collapsed")
    st.write("")
    if st.button("↩  Log out", use_container_width=True):
        for k in ("user", "role", "pwd"):
            st.session_state.pop(k, None)
        st.rerun()

# header: greeting + system date
h1, h2 = st.columns([3, 1])
h1.markdown(f'<p class="hello">HELLO, {user}!</p><p class="sub">{page.split("  ")[1]}</p>',
            unsafe_allow_html=True)
h2.markdown(f'<div style="text-align:right;margin-top:12px"><span class="pill">📆 {today:%d %b %Y}</span></div>',
            unsafe_allow_html=True)

all_courses = q("select code_module || '-' || code_presentation as course from courses order by 1")["course"].tolist()


def course_box(key, options=None):
    """All courses are listed on purpose: choosing one that is not yours shows the PL/SQL error."""
    module, presentation = st.selectbox("Course", options or all_courses, key=key).split("-")
    return module, presentation


# ==================================================================
# 5. STUDENT
# ==================================================================

if role == "STUDENT":

    if page.endswith("Dashboard"):
        prog = q("select course, course_status, due_so_far, submitted, late, missing, avg_score, verdict "
                 "from v_student_progress where username = :u order by course_status desc, course", u=user)
        running = prog[prog["course_status"] == "RUNNING"]
        cur = running.iloc[0] if not running.empty else (prog.iloc[0] if not prog.empty else None)

        upcoming = q("""
            select a.code_module || '-' || a.code_presentation as course, a.id_assessment,
                   a.assessment_type, a.due_date,
                   case when s.submission_id is null then 'N' else 'Y' end as done
            from registration r
            join assessments a on a.code_module = r.code_module and a.code_presentation = r.code_presentation
            left join submissions s on s.registration_id = r.registration_id and s.id_assessment = a.id_assessment
                                   and s.submitted_date <= fn_today
            where 'STU_' || r.id_student = :u
              and a.due_date between fn_today and fn_today + 14
              and (r.date_unregistration is null or r.date_unregistration > fn_today)
            order by a.due_date""", u=user)
        risk = q("select course, risk_level, predicted_value from v_risk_predictions where username = :u", u=user)

        c_main, c_rings = st.columns([2.2, 1], gap="large")
        with c_main:
            a, b = st.columns(2)
            with a:
                rows = "".join(event_row(r.due_date, f"{r.assessment_type} {r.id_assessment}", f"{r.course}",
                                         "Submitted" if r.done == "Y" else "To do",
                                         "ok" if r.done == "Y" else "no")
                               for r in upcoming.itertuples()) or "<p>No deadline in the next 14 days 🎉</p>"
                card("Upcoming deadlines (14 days)", rows)
            with b:
                if risk.empty:
                    body = "<p>No prediction for your running courses.</p>"
                else:
                    r0 = risk.iloc[0]
                    body = (f'<p style="color:{MAUVE_DARK}">Risk that your next TMA is late in <b>{r0.course}</b>:</p>'
                            f'<span class="tag {r0.risk_level}" style="font-size:1rem">{r0.risk_level}</span>'
                            f'<p style="color:{MAUVE};margin-top:10px">Estimated chance: {r0.predicted_value:.0%}</p>')
                card("Your risk this week", body)

            if not prog.empty:
                st.markdown(f'<div class="card"><h4>My courses</h4></div>', unsafe_allow_html=True)
                view = prog.rename(columns={"course": "Course", "course_status": "Status", "due_so_far": "TMAs due",
                                            "submitted": "Submitted", "late": "Late", "missing": "Missing",
                                            "avg_score": "Avg score", "verdict": "Verdict"})
                st.dataframe(view, hide_index=True, use_container_width=True)

        with c_rings:
            if cur is not None and cur.due_so_far:
                on_time = 100 * (cur.submitted - (0 if pd.isna(cur.late) else cur.late)) / cur.due_so_far
                done = 100 * cur.submitted / cur.due_so_far
                st.markdown(ring(on_time, ROSE, f"On time · {cur.course}"), unsafe_allow_html=True)
                st.markdown(ring(done, TEAL, "TMAs submitted"), unsafe_allow_html=True)
                score = None if pd.isna(cur.avg_score) else float(cur.avg_score)
                st.markdown(ring(score or 0, AMBER, "Average score",
                                 f"{score:.0f}" if score is not None else "-"),
                            unsafe_allow_html=True)
            else:
                st.info("No TMA due yet in your current course.")

    elif page.endswith("My deadlines"):
        days = st.slider("Deadlines in the next ... days", 1, 30, 7)
        if st.button("Show deadlines", type="primary"):
            show(*run_proc("student_pkg.my_deadlines", [user, days]))

    elif page.endswith("My progress"):
        if st.button("Show my progress", type="primary"):
            show(*run_proc("student_pkg.my_progress", [user]))

    elif page.endswith("My reminders"):
        if st.button("Show my reminders", type="primary"):
            show(*run_proc("student_pkg.my_reminders", [user]))

    elif page.endswith("Ask for support"):
        st.caption("Rule 4: you can only ask in a course you are registered in. Try another course to see the database refuse.")
        module, presentation = course_box("stu_course")
        reason = st.text_area("Reason", "I am falling behind and need help")
        if st.button("Send request", type="primary"):
            show(*run_proc("student_pkg.request_support", [user, module, presentation, reason]),
                 success="Support request sent")


# ==================================================================
# 6. LECTURER
# ==================================================================

elif role == "LECTURER":
    my_courses = q("select c.code_module || '-' || c.code_presentation as course "
                   "from courses c join users u on u.user_id = c.lecturer_id "
                   "where u.username = :u order by 1", u=user)["course"].tolist()

    if page.endswith("Dashboard"):
        if not my_courses:
            st.info("No course assigned to you.")
            st.stop()
        course = st.selectbox("Course", my_courses, index=len(my_courses) - 1)

        lat = q("select course, late_pct, avg_days_late_when_late, avg_score from v_course_lateness order by course")
        prog = q("select verdict, count(*) n from v_student_progress "
                 "where course = :c and course_status = 'RUNNING' group by verdict", c=course)
        risk = q("select risk_level, count(*) n from v_risk_predictions where course = :c group by risk_level", c=course)
        upcoming = q("""
            select a.id_assessment, a.assessment_type, a.due_date,
                   (select count(*) from submissions s
                    where s.id_assessment = a.id_assessment and s.submitted_date <= fn_today) as submitted
            from assessments a
            where a.code_module || '-' || a.code_presentation = :c
              and a.due_date between fn_today and fn_today + 14
            order by a.due_date""", c=course)
        enrolled = one("""select count(*) from registration
                          where code_module || '-' || code_presentation = :c
                            and (date_unregistration is null or date_unregistration > fn_today)""", c=course)

        this = lat[lat["course"] == course]
        late_pct = float(this["late_pct"].iloc[0]) if not this.empty else 0
        n_prog = int(prog["n"].sum()) if not prog.empty else 0
        n_behind = int(prog.loc[prog["verdict"] == "FALLING BEHIND", "n"].sum()) if not prog.empty else 0
        n_risk = int(risk["n"].sum()) if not risk.empty else 0
        n_high = int(risk.loc[risk["risk_level"] == "HIGH", "n"].sum()) if not risk.empty else 0

        m1, m2, m3, m4 = st.columns(4)
        m1.metric("Students enrolled", f"{enrolled:,}")
        m2.metric("Falling behind", f"{n_behind:,}")
        m3.metric("High-risk students", f"{n_high:,}")
        m4.metric("Deadlines in 14 days", len(upcoming))

        c_main, c_rings = st.columns([2.2, 1], gap="large")
        with c_main:
            lat["this"] = lat["course"].eq(course).map({True: "This course", False: "Other courses"})
            chart = (alt.Chart(lat).mark_bar(cornerRadiusEnd=6)
                     .encode(x=alt.X("late_pct:Q", title="% of TMAs late"),
                             y=alt.Y("course:N", sort="-x", title=None),
                             color=alt.Color("this:N", scale=alt.Scale(domain=["This course", "Other courses"],
                                                                       range=[ROSE, "#D9C6D3"]), legend=None),
                             tooltip=["course", "late_pct", "avg_days_late_when_late", "avg_score"])
                     .properties(height=380, title="Late rate per course (hover for details)"))
            st.altair_chart(chart, use_container_width=True)

            rows = "".join(event_row(r.due_date, f"{r.assessment_type} {r.id_assessment}",
                                     f"{r.submitted:,} of {enrolled:,} submitted so far")
                           for r in upcoming.itertuples()) or "<p>No deadline in the next 14 days.</p>"
            card(f"Upcoming deadlines · {course}", rows)

        with c_rings:
            st.markdown(ring(late_pct, ROSE, "TMAs submitted late"), unsafe_allow_html=True)
            st.markdown(ring(100 * n_behind / n_prog if n_prog else 0, TEAL, "Falling behind"),
                        unsafe_allow_html=True)
            st.markdown(ring(100 * n_high / n_risk if n_risk else 0, AMBER, "High risk next TMA"),
                        unsafe_allow_html=True)

    elif page.endswith("My students"):
        t1, t2, t3 = st.tabs(["Falling behind", "Frequently late", "At risk (prediction)"])
        with t1:
            st.caption("Rule 5: only your own courses. Pick another lecturer's course to see the database refuse.")
            module, presentation = course_box("fb_course")
            if st.button("Show students falling behind", type="primary"):
                show(*run_proc("lecturer_pkg.students_falling_behind", [user, module, presentation]))
        with t2:
            module, presentation = course_box("fl_course")
            min_late = st.number_input("At least ... late TMAs", 1, 10, 3)
            if st.button("Show frequent late submitters", type="primary"):
                show(*run_proc("lecturer_pkg.frequent_late", [user, module, presentation, min_late]))
        with t3:
            module, presentation = course_box("risk_course")
            level = st.segmented_control("Risk level", ["HIGH", "MEDIUM", "LOW"], default="HIGH") \
                if hasattr(st, "segmented_control") else st.selectbox("Risk level", ["HIGH", "MEDIUM", "LOW"])
            if st.button("Show at-risk students", type="primary"):
                show(*run_proc("lecturer_pkg.at_risk_students", [user, module, presentation, level or "HIGH"]))

    elif page.endswith("Deadlines"):
        t1, t2 = st.tabs(["Upcoming", "Change a deadline"])
        with t1:
            days = st.slider("Deadlines in the next ... days", 1, 30, 7)
            if st.button("Show upcoming deadlines", type="primary"):
                show(*run_proc("lecturer_pkg.upcoming_deadlines", [user, days]))
        with t2:
            st.warning("This saves the change (commit). Pending reminders move with the deadline (rule 12).", icon="⚠️")
            id_assessment = st.number_input("Assessment id", min_value=1, step=1)
            new_date = st.date_input("New due date", value=today)
            if st.button("Change deadline", type="primary"):
                show(*run_proc("lecturer_pkg.change_deadline", [user, int(id_assessment), new_date]),
                     success="Deadline changed")

    elif page.endswith("Support cases"):
        if st.button("Show my cases", type="primary"):
            show(*run_proc("lecturer_pkg.my_cases", [user]))
        st.divider()
        c1, c2 = st.columns(2)
        case_id = c1.number_input("Case id", min_value=1, step=1)
        status = c2.selectbox("New status", ["IN_PROGRESS", "CLOSED", "OPEN"])
        if st.button("Update case"):
            show(*run_proc("lecturer_pkg.update_case", [user, int(case_id), status]), success="Case updated")


# ==================================================================
# 7. ADMIN
# ==================================================================

elif role == "ADMIN":

    if page.endswith("Dashboard"):
        users = q("select role_name, status, count(*) n from users group by role_name, status")
        rem = q("select status, count(*) n from reminders group by status")
        sup = q("select status, count(*) n from support group by status")
        pred = q("select risk_level, count(*) n from predictions group by risk_level")

        m1, m2, m3, m4 = st.columns(4)
        m1.metric("Active users", f"{int(users.loc[users.status == 'ACTIVE', 'n'].sum()):,}")
        m2.metric("Inactive users", f"{int(users.loc[users.status == 'INACTIVE', 'n'].sum()):,}")
        m3.metric("Pending reminders", f"{int(rem.loc[rem.status == 'PENDING', 'n'].sum()):,}")
        m4.metric("Open support cases", f"{int(sup.loc[sup.status == 'OPEN', 'n'].sum()):,}")

        c1, c2 = st.columns(2, gap="large")
        with c1:
            if not pred.empty:
                donut = (alt.Chart(pred).mark_arc(innerRadius=70, cornerRadius=6)
                         .encode(theta="n:Q",
                                 color=alt.Color("risk_level:N", title="Risk",
                                                 scale=alt.Scale(domain=["HIGH", "MEDIUM", "LOW"],
                                                                 range=[ROSE, AMBER, TEAL])),
                                 tooltip=["risk_level", "n"])
                         .properties(height=300, title="Predicted risk, all running courses"))
                st.altair_chart(donut, use_container_width=True)
        with c2:
            if not users.empty:
                bars = (alt.Chart(users).mark_bar(cornerRadiusEnd=6)
                        .encode(x=alt.X("n:Q", title="Users"), y=alt.Y("role_name:N", title=None),
                                color=alt.Color("status:N", scale=alt.Scale(domain=["ACTIVE", "INACTIVE"],
                                                                            range=[MAUVE, "#D9C6D3"])),
                                tooltip=["role_name", "status", "n"])
                        .properties(height=300, title="Accounts by role and status"))
                st.altair_chart(bars, use_container_width=True)

        if st.button("Print system summary (admin_pkg)"):
            show(*run_proc("admin_pkg.system_summary", [user]))

    elif page.endswith("Users"):
        st.caption("Rule 3: an inactive account cannot log in or act. Try it: deactivate, then log in as that user.")
        c1, c2 = st.columns(2)
        target = c1.text_input("Username", placeholder="e.g. LEC_GGG").strip().upper()
        new_status = c2.selectbox("New status", ["ACTIVE", "INACTIVE"])
        if st.button("Change status", type="primary"):
            show(*run_proc("admin_pkg.set_user_status", [user, target, new_status]), success="Status changed")

    elif page.endswith("System date"):
        st.warning("Every answer depends on this date. The project uses 18 Nov 2014.", icon="⚠️")
        new_today = st.date_input("New system date", value=today,
                                  min_value=dt.date(2013, 1, 1), max_value=dt.date(2015, 12, 31))
        c1, c2 = st.columns(2)
        if c1.button("Set date", type="primary"):
            show(*run_proc("admin_pkg.set_today", [user, new_today]), success="Date changed")
        if c2.button("Back to 18 Nov 2014"):
            show(*run_proc("admin_pkg.set_today", [user, dt.date(2014, 11, 18)]), success="Date reset")

    elif page.endswith("Reminders"):
        c1, c2 = st.columns(2)
        days_ahead = c1.number_input("Deadlines in the next ... days", 1, 30, 7)
        days_before = c2.number_input("Remind ... days before", 1, 10, 3)
        b1, b2 = st.columns(2)
        if b1.button("Generate reminders", type="primary"):
            show(*run_proc("admin_pkg.generate_reminders", [user, days_ahead, days_before]))
        if b2.button("Send reminders due today"):
            show(*run_proc("admin_pkg.send_due_reminders", [user]))

else:
    st.write(f"No screens for role {role}.")
