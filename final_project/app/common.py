import html

import streamlit as st

import db

CLASS_COLORS = {
    "EXCELLENT": "#2e7d32",
    "GOOD": "#00897b",
    "ACCEPTABLE": "#f9a825",
    "SPOILED": "#c62828",
}
CLASS_ORDER = ["EXCELLENT", "GOOD", "ACCEPTABLE", "SPOILED"]
STATUS_COLORS = {
    "REGISTERED": "#607d8b", "MONITORING": "#1565c0", "QUARANTINED": "#ef6c00",
    "SOLD": "#2e7d32", "DISPOSED": "#6d4c41", "ACTIVE": "#2e7d32", "INACTIVE": "#9e9e9e",
    "FAULTY": "#c62828", "RETIRED": "#9e9e9e", "OPEN": "#c62828", "ACKNOWLEDGED": "#ef6c00",
    "CLOSED": "#9e9e9e", "CRITICAL": "#c62828", "WARNING": "#ef6c00", "INFO": "#1565c0",
}
ROLE_ICONS = {"ADMIN": "🛠️", "TECHNICIAN": "🔧", "BUTCHER": "🥩", "INSPECTOR": "🩺"}

CSS = """
<style>
.block-container {padding-top: 2rem; max-width: 1250px;}
[data-testid="stStatusWidget"] {display: none;}   /* no 'running' animation top right */
.cw-hero {background: linear-gradient(120deg, #004d40, #00897b); color: #fff;
          border-radius: 16px; padding: 22px 26px; margin-bottom: 18px;}
.cw-hero h1 {color: #fff; margin: 0; font-size: 1.9rem;}
.cw-hero p {color: #e0f2f1; margin: 6px 0 0 0;}
.cw-card {background: #fff; border: 1px solid #e3e8ea; border-left: 6px solid var(--c, #90a4ae);
          border-radius: 12px; padding: 14px 16px; margin-bottom: 12px;
          box-shadow: 0 1px 3px rgba(0,0,0,.05);}
.cw-card h4 {margin: 0 0 4px 0; font-size: 1.05rem;}
.cw-card .cw-sub {color: #607d8b; font-size: .85rem;}
.cw-card .cw-big {font-size: 1.6rem; font-weight: 700; margin-top: 6px;}
.cw-badge {display: inline-block; padding: 2px 10px; border-radius: 999px; color: #fff;
           font-size: .75rem; font-weight: 600; margin-right: 4px; letter-spacing: .02em;}
.cw-kpi {background: #fff; border: 1px solid #e3e8ea; border-radius: 12px; padding: 14px 16px;}
.cw-kpi .v {font-size: 1.9rem; font-weight: 700; color: #004d40;}
.cw-kpi .l {color: #607d8b; font-size: .85rem;}
.cw-source {color: #90a4ae; font-size: .78rem; margin-top: -6px;}
.cw-finding {background: #fff; border: 1px solid #e3e8ea; border-radius: 12px; padding: 14px 16px;
             margin-bottom: 10px;}
.cw-finding .n {display: inline-block; background: #00796b; color: #fff; border-radius: 50%;
                width: 26px; height: 26px; text-align: center; line-height: 26px; font-weight: 700;
                margin-right: 8px;}
.cw-bar {height: 8px; background: #eceff1; border-radius: 6px; overflow: hidden; margin-top: 8px;}
.cw-bar span {display: block; height: 100%; background: var(--c, #00897b);}
</style>
"""


def setup(title, icon="🥩"):
    st.set_page_config(page_title=f"{title} - ColdWatch", page_icon=icon, layout="wide")
    st.markdown(CSS, unsafe_allow_html=True)


def hero(title, text):
    st.markdown(f"<div class='cw-hero'><h1>{esc(title)}</h1><p>{esc(text)}</p></div>",
                unsafe_allow_html=True)
    show_flash()


def esc(value):
    if value is None or value != value:
        return "-"
    return html.escape(str(value))


def badge(text, color=None):
    color = color or CLASS_COLORS.get(str(text), STATUS_COLORS.get(str(text), "#78909c"))
    return f"<span class='cw-badge' style='background:{color}'>{esc(text)}</span>"


def card(title, sub, body="", color="#90a4ae"):
    st.markdown(
        f"<div class='cw-card' style='--c:{color}'><h4>{title}</h4>"
        f"<div class='cw-sub'>{sub}</div>{body}</div>",
        unsafe_allow_html=True,
    )


def kpi(column, label, value):
    column.markdown(f"<div class='cw-kpi'><div class='v'>{esc(value)}</div>"
                    f"<div class='l'>{esc(label)}</div></div>", unsafe_allow_html=True)


def caption_view(name):
    st.markdown(f"<div class='cw-source'>Source: view {esc(name)}</div>", unsafe_allow_html=True)


def require_login():
    if "user_id" not in st.session_state:
        st.warning("Please log in on the ColdWatch start page first.")
        st.page_link("app.py", label="Go to the login page", icon="🔑")
        st.stop()
    role = st.session_state.role
    with st.sidebar:
        st.markdown(f"### {ROLE_ICONS.get(role, '👤')} {st.session_state.username}")
        st.markdown(badge(role, "#00796b"), unsafe_allow_html=True)
        st.caption("Every action is checked again in PL/SQL.")
        if st.button("Log out"):
            st.session_state.clear()
            st.rerun()
    return st.session_state.user_id, role


def act(procedure, params):
    ok, text = db.call(procedure, params)
    st.session_state.flash = (ok, text, procedure)
    st.rerun()


def show_flash():
    if "flash" not in st.session_state:
        return
    ok, text, procedure = st.session_state.pop("flash")
    if ok and text and "\n" in text:
        st.success("Done. PL/SQL printed:", icon="✅")
        st.code(text, language=None)
    elif ok:
        st.success(text or "Done.", icon="✅")
    else:
        st.error(text, icon="⛔")
    st.caption(f"Called PL/SQL: {procedure}")


def batch_choices(where="is_reference = 'N'"):
    table = db.query(
        "SELECT batch_id, batch_code, status, class_name FROM v_batch_status WHERE "
        + where + " ORDER BY batch_code"
    )
    return {f"{r.batch_code} - {r.class_name or 'no class'} - {r.status}": int(r.batch_id)
            for r in table.itertuples()}


def tvc_text(value):
    if value is None or value != value:
        return "-"
    return f"{value:.2f}"


def batch_top(b, color):
    return (f"<div style='margin-top:6px'>{badge(b.class_name or 'NO CLASS', color)}{badge(b.status)}</div>"
            f"<div class='cw-big' style='color:{color}'>TVC {tvc_text(b.last_tvc_est)}</div>")


def class_bands(fig, classes):
    for c in classes.itertuples():
        fig.add_hrect(y0=c.tvc_min, y1=min(c.tvc_max, 8), fillcolor=CLASS_COLORS[c.class_name],
                      opacity=0.08, line_width=0, annotation_text=c.class_name,
                      annotation_position="right", annotation_font_size=10)


def minutes_text(minutes):
    if minutes is None or minutes != minutes:
        return "no prediction"
    if minutes <= 0:
        return "sell or act now"
    hours, rest = divmod(int(minutes), 60)
    return f"{hours} h {rest} min left" if hours else f"{rest} min left"
