import plotly.express as px
import plotly.graph_objects as go
import streamlit as st

import common
import db

common.setup("Insights", "📈")
user_id, role = common.require_login()
common.hero("📈 Insights", "What the data says: seven questions, the findings and the prediction.")


def plot(fig, view, height=360):
    fig.update_layout(height=height, margin=dict(l=10, r=10, t=30, b=10), plot_bgcolor="white")
    st.plotly_chart(fig, width="stretch")
    common.caption_view(view)


def findings_tab():
    ok, text = db.call("pkg_report.findings", [user_id])
    if not ok:
        st.error(text, icon="⛔")
        return
    n = 0
    for line in [l for l in text.splitlines() if l.strip()]:
        if line.startswith("Finding"):
            n += 1
            head, _, body = line.partition("): ")
            source = head.split("(", 1)[1] if "(" in head else ""
            st.markdown(f"<div class='cw-finding'><span class='n'>{n}</span><b>{common.esc(body)}</b>"
                        f"<div class='cw-sub' style='margin-top:6px'>Source: {common.esc(source)}</div></div>",
                        unsafe_allow_html=True)
        else:
            st.info(line)
    st.caption("Printed by pkg_report.findings; every number is read from the views, none is typed by hand.")


def q1_tab():
    q1 = db.query("SELECT * FROM v_q1_class_timeline ORDER BY class_id")
    st.markdown("#### How long does beef stay in each class at room temperature?")
    cols = st.columns(4)
    for col, r in zip(cols, q1.itertuples()):
        color = common.CLASS_COLORS[r.class_name]
        col.markdown(f"<div class='cw-card' style='--c:{color}'>{common.badge(r.class_name, color)}"
                     f"<div class='cw-big'>{r.minutes_in_class} min</div>"
                     f"<div class='cw-sub'>{r.hours_in_class} h · minutes {r.first_minute}-{r.last_minute} · "
                     f"avg TVC {r.avg_tvc}</div></div>", unsafe_allow_html=True)
    fig = go.Figure()
    for r in q1.itertuples():
        fig.add_trace(go.Bar(x=[r.minutes_in_class], y=["reference beef"], base=[r.first_minute - 1],
                             orientation="h", name=r.class_name, marker_color=common.CLASS_COLORS[r.class_name],
                             text=r.class_name, textposition="inside"))
    fig.update_layout(barmode="stack", xaxis_title="minute of the run", showlegend=False)
    plot(fig, "v_q1_class_timeline", 180)
    hourly = db.query("SELECT hour_no, avg_tvc FROM v_hourly_profile ORDER BY hour_no")
    plot(px.line(hourly, x="hour_no", y="avg_tvc", markers=True,
                 labels={"hour_no": "hour", "avg_tvc": "average TVC"}), "v_hourly_profile", 300)


def q2_tab():
    q2 = db.query("SELECT * FROM v_q2_sensor_correlation ORDER BY corr_with_tvc DESC")
    st.markdown("#### Which gas sensor tracks spoilage best?")
    best = q2.iloc[0]
    st.markdown(f"Best: **{best.sensor_code}** ({best.target_gases}), correlation **{best.corr_with_tvc}** with TVC.")
    fig = px.bar(q2, x="sensor_code", y="corr_with_tvc", text="corr_with_tvc", hover_data=["target_gases"],
                 color="corr_with_tvc", color_continuous_scale=["#c62828", "#eceff1", "#00796b"], range_color=[-1, 1])
    plot(fig, "v_q2_sensor_correlation")
    st.dataframe(q2, hide_index=True, width="stretch")


def q3_tab():
    q3 = db.query("SELECT class_name, sensor_code, avg_value FROM v_q3_class_signature ORDER BY sensor_code, class_id")
    st.markdown("#### What is the smell signature of each class?")
    fig = px.bar(q3, x="sensor_code", y="avg_value", color="class_name", barmode="group", log_y=True,
                 color_discrete_map=common.CLASS_COLORS, category_orders={"class_name": common.CLASS_ORDER},
                 labels={"avg_value": "average raw value (log scale)", "sensor_code": ""})
    plot(fig, "v_q3_class_signature", 400)


def q4_tab():
    q4 = db.query("SELECT * FROM v_q4_climate_by_class ORDER BY class_id")
    st.markdown("#### Do temperature and humidity separate fresh from spoiled beef?")
    c1, c2 = st.columns(2)
    common.kpi(c1, "correlation humidity - TVC", q4.humidity_corr_with_tvc.iloc[0])
    common.kpi(c2, "correlation temperature - TVC", q4.temperature_corr_with_tvc.iloc[0])
    long = q4.melt(id_vars="class_name", value_vars=["avg_temperature_c", "avg_humidity_pct"])
    fig = px.bar(long, x="class_name", y="value", color="variable", barmode="group",
                 color_discrete_map={"avg_temperature_c": "#ef6c00", "avg_humidity_pct": "#1565c0"},
                 category_orders={"class_name": common.CLASS_ORDER})
    plot(fig, "v_q4_climate_by_class")


def q5_q6_tab():
    st.markdown("#### Which batches are at risk now? (Q5)")
    for r in db.query("SELECT * FROM v_q5_batches_at_risk").itertuples():
        color = common.CLASS_COLORS.get(r.class_name, "#90a4ae")
        st.markdown(f"<div class='cw-card' style='--c:{color};padding:10px 14px'><b>{common.esc(r.batch_code)}</b> "
                    f"{common.badge(r.class_name, color)}{common.badge(r.status)} TVC {r.last_tvc_est}"
                    f"<span style='float:right'><b>{common.minutes_text(r.minutes_to_spoil)}</b></span></div>",
                    unsafe_allow_html=True)
    common.caption_view("v_q5_batches_at_risk")
    st.markdown("#### Alerts by type and severity (Q6)")
    st.dataframe(db.query("SELECT * FROM v_q6_alert_summary"), hide_index=True, width="stretch")
    common.caption_view("v_q6_alert_summary")


def q7_tab():
    q7 = db.query("SELECT * FROM v_q7_data_quality")
    st.markdown("#### How clean was the data?")
    read = int(q7.loc[q7.category == "READ", "row_count"].sum())
    loaded = int(q7.loc[q7.category == "LOADED", "row_count"].sum())
    rejected = int(q7.loc[q7.category == "REJECTED", "row_count"].sum())
    c1, c2, c3 = st.columns(3)
    common.kpi(c1, "rows in the file", f"{read:,}")
    common.kpi(c2, "loaded", f"{loaded:,}")
    common.kpi(c3, "rejected (kept with a reason)", f"{rejected:,}")
    rest = q7[q7.category.isin(["REJECTED", "FLAGGED", "ZERO_BY_SENSOR"])]
    fig = px.bar(rest, x="row_count", y="item", color="category", orientation="h", text="row_count")
    fig.update_yaxes(autorange="reversed")
    plot(fig, "v_q7_data_quality")


def prediction_tab():
    models = db.query("SELECT * FROM v_model_list ORDER BY mae")
    st.markdown("#### Time trend vs sensor regression: which predicts the TVC better?")
    cols = st.columns(len(models))
    for col, m in zip(cols, models.itertuples()):
        winner = common.badge("ACTIVE - lower MAE", "#2e7d32") if m.is_active == "Y" else common.badge("not used", "#9e9e9e")
        col.markdown(f"<div class='cw-card' style='--c:{'#2e7d32' if m.is_active == 'Y' else '#b0bec5'}'>"
                     f"<h4>{common.esc(m.method_code)}</h4>{winner}"
                     f"<div class='cw-sub' style='margin-top:6px'>TVC = {m.intercept:.4f} + {m.slope:.6f} × {common.esc(m.feature_name)}</div>"
                     f"<div class='cw-big'>MAE {m.mae}</div><div class='cw-sub'>RMSE {m.rmse} · class accuracy "
                     f"{m.class_accuracy_pct}%</div></div>", unsafe_allow_html=True)
    m0 = models.iloc[0]
    st.caption(f"Both trained on minutes 1-{int(m0.train_to_min)} and tested on the same {int(m0.test_minutes)} "
               f"minutes from minute {int(m0.test_from_min)}. The active one classifies every new reading "
               "(trigger trg_reading_classify) and gives the minutes left on the Dashboard.")
    common.caption_view("v_model_list")
    minutes = db.query("SELECT minute_no, tvc, mq135 FROM v_minute_avg ORDER BY minute_no")
    fig = go.Figure()
    fig.add_vrect(x0=m0.test_from_min, x1=minutes.minute_no.max(), fillcolor="#eceff1", opacity=0.6,
                  line_width=0, annotation_text="test minutes", annotation_position="top left")
    fig.add_trace(go.Scatter(x=minutes.minute_no, y=minutes.tvc, name="lab TVC", line=dict(color="#263238")))
    for m in models.itertuples():
        x = minutes.minute_no if m.feature_name == "MINUTE_NO" else minutes[m.feature_name.lower()]
        fig.add_trace(go.Scatter(x=minutes.minute_no, y=m.intercept + m.slope * x, name=m.method_code,
                                 line=dict(dash="dot" if m.is_active != "Y" else "solid")))
    fig.update_layout(xaxis_title="minute", yaxis_title="TVC (log CFU/g)", legend_orientation="h")
    plot(fig, "v_minute_avg + v_model_list (the stored formulas)", 380)


tabs = st.tabs(["⭐ Findings", "Q1 Freshness time", "Q2 Best sensor", "Q3 Smell signature",
                "Q4 Climate", "Q5-Q6 Risk and alerts", "Q7 Data quality", "🔮 Prediction"])
for tab, show in zip(tabs, [findings_tab, q1_tab, q2_tab, q3_tab, q4_tab, q5_q6_tab, q7_tab, prediction_tab]):
    with tab:
        show()
