"""
RSAMS - Road Safety and Accident Analysis Management System
Streamlit website (Option A). Every button calls a PL/SQL package through the
execute-only RSAMS_APP account: no business rule lives in this file.

Run:  streamlit run app/streamlit_app.py
"""
from __future__ import annotations

import datetime as dt

import oracledb
import pandas as pd
import plotly.express as px
import pydeck as pdk
import streamlit as st

import ai
import db

st.set_page_config(page_title="RSAMS · Road Safety", page_icon="🚦", layout="wide")

SEV_COLORS = {"Fatal": "#B2182B", "Serious": "#EF8A62", "Slight": "#67A9CF"}


# ---------------------------------------------------------------------------
# session helpers
# ---------------------------------------------------------------------------
def conn() -> oracledb.Connection:
    if "conn" not in st.session_state:
        st.session_state.conn = db.connect("app")
    return st.session_state.conn


def run(proc: str, args: list | None = None, success: str | None = None) -> bool:
    """Call a procedure; show its DBMS_OUTPUT or the PL/SQL error message."""
    try:
        out = db.call(conn(), proc, args)
    except db.RsamsError as exc:
        st.error(f"⛔ {exc.message}" + (f"  \n`ORA{exc.code}`" if exc.code else ""))
        return False
    msg = success or ("  \n".join(out) if out else "Done.")
    st.success(msg)
    return True


def table(func: str, args: list | None = None) -> pd.DataFrame | None:
    try:
        return db.frame(conn(), func, args)
    except db.RsamsError as exc:
        st.error(f"⛔ {exc.message}")
        return None


def logout():
    try:
        db.call(conn(), "pkg_security.logout")
    except Exception:  # noqa: BLE001
        pass
    for k in ["user", "role", "chat"]:
        st.session_state.pop(k, None)


# ---------------------------------------------------------------------------
# login
# ---------------------------------------------------------------------------
def login_page():
    st.title("🚦 Road Safety & Accident Analysis")
    st.caption("UK Department for Transport road safety data 2025 · 101 523 collisions · 183 944 vehicles · 127 881 casualties")
    c1, c2 = st.columns([1, 1.3])
    with c1:
        with st.form("login"):
            u = st.text_input("Username")
            p = st.text_input("Password", type="password")
            ok = st.form_submit_button("Log in", type="primary", width="stretch")
        if ok:
            try:
                db.call(conn(), "pkg_security.login", [u, p])
                st.session_state.user = db.call_func(conn(), "pkg_security.current_username", str)
                st.session_state.role = db.call_func(conn(), "pkg_security.current_role", str)
                st.rerun()
            except db.RsamsError as exc:
                st.error(f"⛔ {exc.message}")
            except Exception as exc:  # noqa: BLE001
                st.error(f"Cannot reach the database: {exc}")
    with c2:
        st.markdown("""
**Roles**
- **Administrator** – manages user accounts, roles and access
- **Data Officer** – imports data, checks records, fixes wrong information
- **Road Safety Analyst** – trends, reports, high-risk areas, forecasts

All checks run in Oracle PL/SQL. Five wrong passwords lock the account.
""")


# ---------------------------------------------------------------------------
# pages
# ---------------------------------------------------------------------------
def page_dashboard():
    st.header("Dashboard")
    k = table("pkg_analyst.kpis")
    if k is not None and not k.empty:
        r = k.iloc[0]
        cols = st.columns(6)
        for col, (label, key) in zip(cols, [("Collisions", "collisions"), ("Vehicles", "vehicles"), ("Casualties", "casualties"),
                                            ("Killed", "killed"), ("Seriously injured", "seriously_injured"), ("Open alerts", "open_alerts")]):
            col.metric(label, f"{int(r[key]):,}")
        st.caption(f"Unverified collisions: {int(r['unverified']):,} · rejected source rows: {int(r['rejected_rows']):,}")
    st.subheader("Open alerts")
    a = table("pkg_analyst.get_alerts", ["OPEN"])
    if a is not None:
        if a.empty:
            st.info("No open alerts.")
        else:
            st.dataframe(a[["alert_id", "alert_level", "alert_type", "police_force", "message", "created_at"]],
                         width="stretch", hide_index=True)
            if st.session_state.role in ("ANALYST", "ADMIN"):
                c1, c2 = st.columns([1, 3])
                aid = c1.number_input("Alert id", min_value=1, step=1, value=int(a.alert_id.iloc[0]))
                if c2.button("Acknowledge alert"):
                    if run("pkg_analyst.acknowledge_alert", [int(aid)]):
                        st.rerun()


def page_questions():
    st.header("Analysis – the 6 questions")
    q = st.radio("Question", ["1 · Areas", "2 · Months", "3 · Factors", "4 · Vehicle types", "5 · Casualty severity",
                              "6 · Weather & road surface", "High-risk areas"], horizontal=True)
    if q.startswith("1"):
        lvl = st.segmented_control("Level", ["LA", "FORCE"], default="LA", format_func=lambda x: "Local authority" if x == "LA" else "Police force")
        n = st.slider("Top", 5, 30, 15)
        d = table("pkg_analyst.q1_top_areas", [lvl or "LA", n])
        if d is not None:
            st.plotly_chart(px.bar(d.iloc[::-1], x="collisions", y="area", orientation="h", hover_data=["fatal", "serious", "casualties"],
                                   title="Areas with the most collisions"), width="stretch")
            st.dataframe(d, hide_index=True, width="stretch")
    elif q.startswith("2"):
        d = table("pkg_analyst.q2_by_month")
        if d is not None:
            c1, c2 = st.columns(2)
            c1.plotly_chart(px.bar(d, x="month_name", y="collisions", title="Collisions per month"), width="stretch")
            c2.plotly_chart(px.line(d, x="month_name", y="per_day", markers=True, title="Average per day"), width="stretch")
            h = table("pkg_analyst.time_heatmap")
            if h is not None and not h.empty:
                piv = h.pivot_table(index="day_name", columns="hour_of_day", values="collisions", aggfunc="sum")
                piv = piv.reindex(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"])
                st.plotly_chart(px.imshow(piv, aspect="auto", color_continuous_scale="YlOrRd", title="Day × hour"), width="stretch")
    elif q.startswith("3"):
        fac = st.selectbox("Factor", ["SPEED", "LIGHT", "URBAN", "ROAD_TYPE", "JUNCTION", "HAZARD", "SPECIAL", "DAY", "MANOEUVRE"])
        d = table("pkg_analyst.q3_factors", [fac])
        if d is not None:
            d["factor"] = d["factor"].astype(str)
            c1, c2 = st.columns(2)
            c1.plotly_chart(px.bar(d, x="factor", y="collisions", title="How often"), width="stretch")
            c2.plotly_chart(px.bar(d, x="factor", y="fatal_pct", title="How deadly (fatal %)", color_discrete_sequence=["#B2182B"]),
                            width="stretch")
            st.dataframe(d, hide_index=True, width="stretch")
            st.caption("The open data has no police 'contributory factors'; these are the recorded circumstances of each collision.")
    elif q.startswith("4"):
        d = table("pkg_analyst.q4_vehicle_types")
        if d is not None:
            st.plotly_chart(px.bar(d.head(15).iloc[::-1], x="vehicles", y="vehicle_type", orientation="h", log_x=True,
                                   color="vehicle_group", title="Vehicles involved (log scale)"), width="stretch")
            st.dataframe(d, hide_index=True, width="stretch")
    elif q.startswith("5"):
        d = table("pkg_analyst.q5_casualty_severity")
        if d is not None:
            tot = d.groupby("casualty_severity", as_index=False).casualties.sum()
            c1, c2 = st.columns(2)
            c1.plotly_chart(px.bar(tot, x="casualty_severity", y="casualties", color="casualty_severity", log_y=True,
                                   color_discrete_map=SEV_COLORS, title="Casualties by severity"), width="stretch")
            c2.plotly_chart(px.bar(d, x="casualty_class", y="casualties", color="casualty_severity", barmode="stack",
                                   color_discrete_map=SEV_COLORS, title="By casualty class"), width="stretch")
            st.dataframe(tot, hide_index=True)
    elif q.startswith("6"):
        d = table("pkg_analyst.q6_weather_surface")
        if d is not None:
            w = d.groupby("weather", as_index=False).agg(collisions=("collisions", "sum"), fatal=("fatal", "sum"))
            s = d.groupby("road_surface", as_index=False).agg(collisions=("collisions", "sum"), fatal=("fatal", "sum"))
            c1, c2 = st.columns(2)
            c1.plotly_chart(px.bar(w.sort_values("collisions"), x="collisions", y="weather", orientation="h", log_x=True, title="Weather"),
                            width="stretch")
            c2.plotly_chart(px.bar(s.sort_values("collisions"), x="collisions", y="road_surface", orientation="h", log_x=True, title="Road surface"),
                            width="stretch")
            st.dataframe(d, hide_index=True, width="stretch")
    else:
        n = st.slider("Top", 5, 30, 15)
        d = table("pkg_analyst.high_risk_areas", [n, 100])
        if d is not None:
            st.plotly_chart(px.bar(d.iloc[::-1], x="risk_per_100", y="local_authority", orientation="h", hover_data=["collisions", "fatal", "serious"],
                                   title="Risk score per 100 collisions (fatal×10 + serious×3 + slight×1), areas with ≥ 100 collisions"),
                            width="stretch")
            st.dataframe(d, hide_index=True, width="stretch")


def page_forecast():
    st.header("Forecasts – weekly collisions per police force")
    m = table("pkg_prediction.get_model_comparison")
    if m is not None:
        if m.empty:
            st.warning("No model results yet. Run notebooks/03_prediction.ipynb or sql/15_predictions_data.sql.")
            return
        st.subheader("Model comparison (test: last 12 weeks of 2025)")
        st.dataframe(m, hide_index=True, width="stretch")
    only = st.toggle("Only forecasts above the warning threshold")
    f = table("pkg_prediction.get_forecasts", ["Y" if only else "N"])
    if f is not None and not f.empty:
        sel = f[f.selected_model == "Y"] if (f.selected_model == "Y").any() else f
        force = st.selectbox("Police force", sorted(sel.police_force.unique()))
        g = f[f.police_force == force]
        fig = px.line(g, x="week_start", y="predicted", color="model_name", markers=True, title=f"{force}: next 4 weeks")
        thr = g.threshold.dropna()
        if not thr.empty:
            fig.add_hline(y=float(thr.iloc[0]), line_dash="dash", annotation_text="warning threshold")
        st.plotly_chart(fig, width="stretch")
        st.dataframe(f, hide_index=True, width="stretch")


def page_data_officer():
    st.header("Data officer – records")
    tab = st.tabs(["Find / verify", "Add collision", "Add vehicle", "Add casualty", "Correct", "Delete", "Import (ETL)", "Rejected rows"])
    with tab[0]:
        cid = st.text_input("Collision ID", placeholder="e.g. 2025010552583")
        c1, c2 = st.columns(2)
        if c1.button("Find") and cid:
            d = table("pkg_data_ops.get_collision", [cid])
            if d is not None:
                if d.empty:
                    st.warning("Not found.")
                else:
                    st.dataframe(d.T.rename(columns={0: "value"}), width="stretch")
        if c2.button("Mark as verified") and cid:
            run("pkg_data_ops.verify_collision", [cid])
    with tab[1]:
        with st.form("add_collision"):
            c1, c2, c3 = st.columns(3)
            cid = c1.text_input("Collision ID*", placeholder="2025XYZ000001")
            date = c2.date_input("Date*", value=dt.date.today(), max_value=dt.date.today())
            time = c3.text_input("Time (HH:MM)", value="08:30")
            force = c1.number_input("Police force code*", value=1, step=1)
            la = c2.text_input("Local authority code", value="E09000033")
            sev = c3.selectbox("Severity*", [3, 2, 1], format_func={1: "1 Fatal", 2: "2 Serious", 3: "3 Slight"}.get)
            lat = c1.number_input("Latitude*", value=51.5007, format="%.5f")
            lon = c2.number_input("Longitude*", value=-0.1246, format="%.5f")
            speed = c3.selectbox("Speed limit", [20, 30, 40, 50, 60, 70], index=1)
            road = c1.number_input("Road type code", value=6, step=1)
            light = c2.number_input("Light code", value=1, step=1)
            weather = c3.number_input("Weather code", value=1, step=1)
            surface = c1.number_input("Surface code", value=1, step=1)
            if st.form_submit_button("Add collision", type="primary"):
                run("pkg_data_ops.add_collision", [cid, dt.datetime.combine(date, dt.time()), time or None, int(force), la or None,
                                                   float(lat), float(lon), int(sev), int(road), int(speed), int(light),
                                                   int(weather), int(surface), 1])
    with tab[2]:
        with st.form("add_vehicle"):
            c1, c2, c3 = st.columns(3)
            cid = c1.text_input("Collision ID*")
            ref = c2.number_input("Vehicle reference*", min_value=1, value=1, step=1)
            vtype = c3.number_input("Vehicle type code* (9 = car, 1 = pedal cycle, 5 = motorcycle > 500cc)", value=9, step=1)
            sex = c1.selectbox("Driver sex", [None, 1, 2, 3], format_func=lambda x: {None: "-", 1: "Male", 2: "Female", 3: "Not known"}[x])
            age = c2.number_input("Driver age", min_value=0, max_value=200, value=35)
            cc = c3.number_input("Engine cc", min_value=0, value=1598)
            if st.form_submit_button("Add vehicle", type="primary"):
                run("pkg_data_ops.add_vehicle", [cid, int(ref), int(vtype), sex, int(age) or None, int(cc) or None, None])
    with tab[3]:
        with st.form("add_casualty"):
            c1, c2, c3 = st.columns(3)
            cid = c1.text_input("Collision ID*")
            cref = c2.number_input("Casualty reference*", min_value=1, value=1, step=1)
            vref = c3.number_input("Vehicle reference*", min_value=1, value=1, step=1)
            cls = c1.selectbox("Class*", [1, 2, 3], format_func={1: "Driver/rider", 2: "Passenger", 3: "Pedestrian"}.get)
            sev = c2.selectbox("Severity*", [3, 2, 1], format_func={1: "1 Fatal", 2: "2 Serious", 3: "3 Slight"}.get)
            age = c3.number_input("Age", min_value=0, max_value=200, value=30)
            if st.form_submit_button("Add casualty", type="primary"):
                run("pkg_data_ops.add_casualty", [cid, int(cref), int(vref), int(cls), int(sev), None, int(age)])
    with tab[4]:
        st.caption("Leave a field empty to keep its current value. A reason is required and stored in the audit log.")
        with st.form("correct"):
            c1, c2, c3 = st.columns(3)
            cid = c1.text_input("Collision ID*")
            sev = c2.selectbox("New severity", [None, 1, 2, 3])
            speed = c3.selectbox("New speed limit", [None, 20, 30, 40, 50, 60, 70])
            weather = c1.selectbox("New weather code", [None, 1, 2, 3, 4, 5, 6, 7, 8, 9])
            surface = c2.selectbox("New surface code", [None, 1, 2, 3, 4, 5, 6, 7, 9])
            reason = c3.text_input("Reason*")
            if st.form_submit_button("Save correction", type="primary"):
                run("pkg_data_ops.update_collision", [cid, sev, speed, weather, surface, None, None, None, None, None, None, reason or None])
        with st.form("correct_cas"):
            c1, c2, c3, c4 = st.columns(4)
            cid = c1.text_input("Collision ID*", key="cc_id")
            cref = c2.number_input("Casualty ref*", min_value=1, value=1)
            sev = c3.selectbox("New severity*", [1, 2, 3])
            reason = c4.text_input("Reason*", key="cc_r")
            if st.form_submit_button("Correct casualty severity"):
                run("pkg_data_ops.update_casualty_severity", [cid, int(cref), int(sev), reason or None])
    with tab[5]:
        with st.form("delete"):
            cid = st.text_input("Collision ID*")
            reason = st.text_input("Reason* (at least 5 characters)")
            st.warning("Deletes the collision with all its vehicles and casualties. Every row is kept in the audit log.")
            if st.form_submit_button("Delete collision"):
                run("pkg_data_ops.delete_collision", [cid, reason])
    with tab[6]:
        st.write("Re-runs the big-data pipeline: CSV → external tables → staging → validation → FORALL load. "
                 "Already loaded keys are rejected as duplicates, so a re-run is safe.")
        if st.button("Run ETL now", type="primary"):
            with st.spinner("Loading… (1–3 minutes)"):
                ok = run("pkg_data_ops.run_etl")
            if ok:
                st.balloons()
    with tab[7]:
        d = table("pkg_data_ops.get_rejects", [500])
        if d is not None:
            st.dataframe(d, hide_index=True, width="stretch")


def page_admin():
    st.header("Administration – users & access")
    d = table("pkg_admin.list_users")
    if d is not None:
        st.dataframe(d, hide_index=True, width="stretch")
    users = list(d.username) if d is not None else []
    c1, c2 = st.columns(2)
    with c1:
        with st.form("new_user"):
            st.subheader("Create user")
            u = st.text_input("Username*")
            n = st.text_input("Full name*")
            e = st.text_input("Email")
            p = st.text_input("Initial password* (8+ chars, letters and digits)", type="password")
            r = st.selectbox("Role*", ["ANALYST", "DATA_OFFICER", "ADMIN"])
            if st.form_submit_button("Create", type="primary"):
                if run("pkg_admin.create_user", [u, n, e or None, p, r]):
                    st.rerun()
    with c2:
        st.subheader("Change access")
        u = st.selectbox("User", users)
        r = st.selectbox("New role", ["ANALYST", "DATA_OFFICER", "ADMIN"])
        a, b, c = st.columns(3)
        if a.button("Assign role"):
            run("pkg_admin.assign_role", [u, r])
        if b.button("Deactivate"):
            run("pkg_admin.set_active", [u, "N"])
        if c.button("Activate"):
            run("pkg_admin.set_active", [u, "Y"])
        pw = st.text_input("New password", type="password")
        if st.button("Reset password"):
            run("pkg_admin.reset_password", [u, pw])


def page_audit():
    st.header("Audit trail (append-only)")
    c1, c2 = st.columns(2)
    obj = c1.selectbox("Object", [None, "COLLISIONS", "VEHICLES", "CASUALTIES", "APP_USERS", "RISK_ALERTS", "SECURITY", "PREDICTIONS"])
    actor = c2.text_input("Actor (username)")
    d = table("pkg_admin.get_audit_log", [obj, actor or None, 1000])
    if d is not None:
        st.dataframe(d, hide_index=True, width="stretch")


def page_hotspots():
    st.header("🗺️ Accident hotspots")
    st.caption("Great Britain is split into squares of the chosen size. PL/SQL (PKG_HOTSPOTS.FIND_HOTSPOTS, a pipelined "
               "table function) counts the collisions in each square and ranks them.")
    c1, c2, c3, c4 = st.columns(4)
    rank_by = c1.segmented_control("Rank by", ["HARM", "SEVERITY"], default="HARM",
                                   format_func=lambda x: "Total harm" if x == "HARM" else "Severity (% KSI)")
    cell_km = c2.select_slider("Square size (km)", options=[0.5, 1, 2, 5], value=1)
    min_n = c3.number_input("Min. collisions per square", min_value=1, max_value=200, value=10)
    top = c4.slider("Show top", 10, 200, 50)
    d = table("pkg_hotspots.get_hotspots", [cell_km, rank_by or "HARM", int(min_n), None, int(top)])
    if d is None or d.empty:
        st.info("No squares match these settings.")
        return
    try:
        st.info(db.call_func(conn(), "pkg_hotspots.squares_for_share", str, [25, cell_km]))
    except db.RsamsError:
        pass
    for col in ["centre_lat", "centre_lon", "risk_score", "ksi_pct", "collisions", "fatal", "serious"]:
        d[col] = d[col].astype(float)
    # colour: yellow (mostly slight) -> dark red (many killed or seriously injured)
    k = (d.ksi_pct.clip(0, 60) / 60).fillna(0)
    d["r"] = 255
    d["g"] = (200 * (1 - k)).astype(int)
    d["b"] = 40
    d["radius"] = (d.risk_score ** 0.5) * 35 * cell_km
    d["label"] = d.rank_no.astype(int).astype(str)
    layer = pdk.Layer("ScatterplotLayer", data=d, get_position="[centre_lon, centre_lat]", get_radius="radius",
                      get_fill_color="[r, g, b, 170]", get_line_color=[80, 0, 0], line_width_min_pixels=1,
                      radius_min_pixels=5, radius_max_pixels=40, stroked=True, pickable=True)
    # rank numbers on the top 10 so you can match the map to the table
    labels = pdk.Layer("TextLayer", data=d.head(10), get_position="[centre_lon, centre_lat]", get_text="label",
                       get_size=14, get_color=[20, 20, 20], get_pixel_offset=[0, -16], font_weight=700)
    # zoom to fit the squares we found (London only for "total harm", the whole country for "severity")
    # (severity spots are spread out, so fit all of them and leave a bit of margin)
    spread = rank_by == "SEVERITY"
    view = pdk.data_utils.compute_view(d[["centre_lon", "centre_lat"]].values.tolist(),
                                       view_proportion=1.0 if spread else 0.9)
    view.zoom = min(max(view.zoom - (0.4 if spread else 0), 5), 12)
    tooltip = {"html": "<b>#{rank_no} {local_authority}</b><br/>{main_road}<br/>{collisions} collisions · "
                       "{fatal} fatal · {serious} serious<br/>risk {risk_score} · KSI {ksi_pct}%",
               "style": {"fontSize": "12px"}}
    st.pydeck_chart(pdk.Deck(layers=[layer, labels], initial_view_state=view, tooltip=tooltip, map_style="light"),
                    height=520)
    st.caption("Circle size = risk score (fatal×10 + serious×3 + slight). Colour = share killed or seriously injured "
               "(yellow = low, dark red = high). Hover a circle for details.")
    show = d[["rank_no", "local_authority", "main_road", "police_force", "collisions", "fatal", "serious", "slight",
              "risk_score", "ksi_pct", "dark_pct", "cell_id"]]
    st.dataframe(show, hide_index=True, width="stretch")

    st.subheader("Look inside a hotspot")
    pick = st.selectbox("Hotspot", d.rank_no.astype(int).tolist(),
                        format_func=lambda r: f"#{r} {d.loc[d.rank_no == r, 'local_authority'].iat[0]} – "
                                              f"{d.loc[d.rank_no == r, 'main_road'].iat[0]}")
    cell = d.loc[d.rank_no == pick, "cell_id"].iat[0]
    x = table("pkg_hotspots.hotspot_collisions", [cell, cell_km])
    if x is not None and not x.empty:
        a, b, c = st.columns(3)
        a.plotly_chart(px.histogram(x, x="light_condition", title="Light"), width="stretch")
        b.plotly_chart(px.histogram(x, x="junction_detail", title="Junction"), width="stretch")
        c.plotly_chart(px.histogram(x, x="collision_severity", color="collision_severity",
                                    color_discrete_map=SEV_COLORS, title="Severity"), width="stretch")
        st.dataframe(x, hide_index=True, width="stretch")


@st.cache_resource(show_spinner="Reading the AI views…")
def ai_context():
    schema = db.ai_schema()
    return schema, db.ai_sample_values(schema)


def page_chat():
    st.header("💬 Ask your system")
    ok, msg = ai.ollama_status()
    (st.success if ok else st.warning)(msg)
    st.caption("Answers come only from the read-only V_AI_* views, through the read-only RSAMS_AI account. "
               "The assistant can never change data.")
    try:
        schema, values = ai_context()
    except Exception as exc:  # noqa: BLE001
        st.error(f"Cannot read the AI views: {exc}")
        return
    st.session_state.setdefault("chat", [])
    cols = st.columns(len(ai.QUICK))
    quick = None
    for col, (label, sql) in zip(cols, ai.QUICK.items()):
        if col.button(label, width="stretch"):
            quick = (label, sql)
    for turn in st.session_state.chat:
        with st.chat_message(turn["role"]):
            st.markdown(turn["text"])
            if turn.get("data") is not None and not turn["data"].empty:
                show_result(turn["data"], turn.get("sql"))
    q = st.chat_input("e.g. Which police force had the most fatal collisions in rain?")
    if quick or q:
        question = quick[0] if quick else q
        st.session_state.chat.append({"role": "user", "text": question})
        with st.chat_message("user"):
            st.markdown(question)
        with st.chat_message("assistant"):
            with st.spinner("Thinking…"):
                try:
                    res = ai.ask(conn(), question, schema, values, fixed_sql=quick[1] if quick else None)
                except ai.AiUnavailable as exc:
                    res = {"status": "ERROR", "answer": str(exc), "sql": None, "data": None}
            st.markdown(res["answer"])
            if res.get("data") is not None and not res["data"].empty:
                show_result(res["data"], res["sql"])
        st.session_state.chat.append({"role": "assistant", "text": res["answer"], "data": res.get("data"), "sql": res.get("sql")})


def show_result(data: pd.DataFrame, sql: str | None):
    num = data.select_dtypes("number").columns
    txt = [c for c in data.columns if c not in num]
    if len(data) > 1 and len(num) >= 1 and len(txt) >= 1 and len(data) <= 40:
        st.plotly_chart(px.bar(data, x=txt[0], y=num[-1] if "month_number" in num else num[0]), width="stretch")
    with st.expander("Data and SQL used"):
        st.dataframe(data, hide_index=True, width="stretch")
        if sql:
            st.code(sql, language="sql")


# ---------------------------------------------------------------------------
# router
# ---------------------------------------------------------------------------
def main():
    if "user" not in st.session_state:
        login_page()
        return
    role = st.session_state.role
    pages = {"Dashboard": page_dashboard}
    if role in ("ANALYST", "ADMIN"):
        pages["Analysis (Q1–Q6)"] = page_questions
    pages["Hotspot map 🗺️"] = page_hotspots
    pages["Forecasts"] = page_forecast
    if role == "DATA_OFFICER":
        pages["Records & import"] = page_data_officer
    if role == "ADMIN":
        pages["Users & access"] = page_admin
    if role in ("ADMIN", "ANALYST"):
        pages["Audit trail"] = page_audit
    pages["Ask your system 💬"] = page_chat
    with st.sidebar:
        st.markdown(f"### 🚦 RSAMS\n**{st.session_state.user}** · `{role}`")
        choice = st.radio("Menu", list(pages), label_visibility="collapsed")
        st.divider()
        st.caption("Tip: menus only hide pages. The real role checks run in PL/SQL. "
                   "Try an action your role doesn't allow to see the error.")
        if st.button("Log out", width="stretch"):
            logout()
            st.rerun()
    pages[choice]()


main()
