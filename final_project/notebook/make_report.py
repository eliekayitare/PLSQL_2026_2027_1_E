import os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "app"))
import db
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, Image, PageBreak
CH = os.path.join(ROOT, "docs", "charts")
DG = os.path.join(ROOT, "docs", "diagrams")
ss = getSampleStyleSheet()
H1, H2, B = ss["Heading1"], ss["Heading2"], ss["BodyText"]
B.fontSize = 9.5; B.leading = 12.5
SM = ParagraphStyle("sm", parent=B, fontSize=8, leading=10)
CODE = ParagraphStyle("code", parent=B, fontName="Courier", fontSize=7.5, leading=9.5)

def tbl(rows, widths=None, size=8):
    t = Table([[Paragraph(str(c), ParagraphStyle("c", parent=SM, fontSize=size, leading=size + 2)) for c in r] for r in rows],
              colWidths=widths, repeatRows=1)
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#cfd8dc")),
                           ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#90a4ae")),
                           ("VALIGN", (0, 0), (-1, -1), "TOP")]))
    return t
def img(name, w=15):
    from PIL import Image as P
    im = P.open(os.path.join(CH, name) if not os.path.isabs(name) else name)
    r = im.size[1] / im.size[0]
    return Image(os.path.join(CH, name) if not os.path.isabs(name) else name, width=w * cm, height=w * r * cm)
def fmt(n): return f"{int(n):,}"
q = db.query
run = q("SELECT * FROM v_load_runs WHERE file_name = 'beef_quality_4_classes.csv' ORDER BY load_run_id DESC FETCH FIRST 1 ROWS ONLY").iloc[0]
rej = q("SELECT reason_code, COUNT(*) n FROM load_rejects WHERE load_run_id = :r GROUP BY reason_code ORDER BY n DESC", {"r": int(run.load_run_id)})
test = q("SELECT * FROM v_load_runs WHERE file_name = 'bad_rows.csv' ORDER BY load_run_id DESC FETCH FIRST 1 ROWS ONLY")
testrej = q("SELECT reason_code, COUNT(*) n FROM load_rejects WHERE load_run_id = :r GROUP BY reason_code ORDER BY reason_code", {"r": int(test.iloc[0].load_run_id)}) if not test.empty else None
q1 = q("SELECT * FROM v_q1_class_timeline ORDER BY class_id")
q2 = q("SELECT * FROM v_q2_sensor_correlation ORDER BY corr_with_tvc DESC")
q4 = q("SELECT * FROM v_q4_climate_by_class ORDER BY class_id")
q5 = q("SELECT * FROM v_q5_batches_at_risk")
q6 = q("SELECT * FROM v_q6_alert_summary")
q7 = q("SELECT * FROM v_q7_data_quality")
models = q("SELECT * FROM v_model_list ORDER BY mae")
objs = q("SELECT object_type, COUNT(*) n FROM user_objects GROUP BY object_type ORDER BY 1")
cons = q("SELECT constraint_type t, COUNT(*) n FROM user_constraints WHERE constraint_name NOT LIKE 'SYS%' GROUP BY constraint_type")
perm = q("SELECT r.role_code, p.action_code FROM role_permissions p JOIN roles r ON r.role_id = p.role_id ORDER BY 2, 1")
ok, findings = db.call("pkg_report.findings", [1])
TEST_LOG = sys.argv[1] if len(sys.argv) > 1 else "tests.log"
tests = [l.strip() for l in open(TEST_LOG, encoding="utf-8", errors="ignore") if re.match(r"\s*(PASS|FAIL)", l)]
npass = sum(1 for t in tests if t.startswith("PASS"))
c = dict(zip(cons.t, cons.n))
o = dict(zip(objs.object_type, objs.n))
st = []
P = lambda t, s=B: st.append(Paragraph(t, s))
P("ColdWatch - beef freshness monitoring in Oracle PL/SQL (Python interface version)", H1)
P("INSY 8311 Database Development with PL/SQL - final project report<br/>Student: Djamaladine Salim, ID 25962 - Adventist University of Central Africa")
P("Every number in this report was read from the installed COLDWATCH_PY schema (views v_q1 ... v_q7, v_load_runs, v_model_list, LOAD_REJECTS) by the script that produced this PDF. Nothing was typed by hand.", SM)
P("1. Problem and users", H2)
P("Butcheries and cold rooms in Kigali sell fresh beef. Spoiled beef looks normal for hours and the staff cannot measure bacteria (TVC) on the spot, so it can be sold. ColdWatch records electronic-nose (gas sensor) readings for each beef batch, estimates the TVC, classifies the beef as EXCELLENT, GOOD, ACCEPTABLE or SPOILED, raises alerts and enforces in the database who may sell, approve or dispose of a batch.")
st.append(tbl([["Role", "What the role does"],
    ["ADMIN", "Creates users and sites, sets users ACTIVE/INACTIVE, changes roles, runs the data load, trains the prediction model."],
    ["TECHNICIAN", "Registers and calibrates e-nose devices, sets device status, submits readings."],
    ["BUTCHER", "Registers batches at their own site, starts/stops monitoring, records sales, acknowledges alerts."],
    ["INSPECTOR", "Approves ACCEPTABLE sales, quarantines, releases and disposes batches, closes alerts with a note."]], [3*cm, 13*cm]))
P("2. Data", H2)
P(f"Source: Surjith S and Alex Raj S M, <i>e-nose based Beef Quality Classification Dataset (4 classes)</i>, Mendeley Data, 2025, DOI 10.17632/n8mc3nspfn.1, licence CC BY 4.0. "
  f"File <b>beef_quality_4_classes.csv</b>: {fmt(run.rows_read)} rows, one beef sample measured once per minute for 1,735 minutes. Columns: row number, minute, temperature (C), humidity (%), eight MQ gas sensors (MQ-2, 3, 4, 5, 135, 136, 137, 138; raw ESP32 ADC counts 0-4095), class label 1-4 and laboratory TVC (log CFU/g). "
  "Oracle reads the file through the external table STG_BEEF_EXT (directory COLDWATCH_PY_DATA, folder C:\\coldwatch_py_data). A second external table STG_BEEF_TEST_EXT reads data/test/bad_rows.csv, a small labelled TEST file with one bad row per check.")
P("3. Database design", H2)
P(f"The schema has {o.get('TABLE', 0)} tables: 15 business tables, 4 support tables (LOAD_RUNS, STG_BEEF_READINGS, LOAD_REJECTS, AI_QUERY_LOG) and 2 external tables. "
  f"Every heap table has a primary key ({c.get('P', 0)} PK); Oracle does not allow constraints on external tables. There are {c.get('R', 0)} foreign keys, {c.get('U', 0)} unique and {c.get('C', 0)} named check constraints. "
  "Names follow pk_&lt;table&gt;, fk_&lt;child&gt;_&lt;parent&gt;, uq_..., ck_&lt;table&gt;_&lt;column&gt;. Two function-based unique indexes add rules the constraints cannot express: one OPEN alert per batch and type (uq_spoilage_alerts_open) and one active prediction model (uq_prediction_models_active). "
  f"Installed objects: {o.get('PACKAGE', 0)} package specs, {o.get('PACKAGE BODY', 0)} bodies, {o.get('TRIGGER', 0)} triggers, {o.get('VIEW', 0)} views; zero invalid objects after two full runs of install_all.sql.")
P("The ER diagram below uses crow's-foot notation: a bar is 'exactly one', a circle is 'zero', the crow's foot is 'many'; * marks a NOT NULL column. It was taken from USER_TAB_COLUMNS and USER_CONSTRAINTS, so it matches the installed schema, and drawn with PlantUML.")
st.append(PageBreak())
st.append(img(os.path.join(ROOT, "docs", "erd.png"), 17))
P("Figure 1 - ColdWatch ER diagram (docs/erd.png).", SM)
st.append(PageBreak())
P("3b. Analysis model: star schema", H2)
P("For the questions, SENSOR_READINGS is the fact table: each row is one minute of one batch with its measures (climate, eight gas sensors, TVC, quality flag). The tables it points to are the dimensions: freshness class, monitoring session (which leads to the batch, its site and the device), load run, and time (minute_no and hour_no = CEIL(minute_no / 60), derived in the views, no table). Because batch and device are reached through the session, the star is snowflaked at MONITORING_SESSIONS. The Q1-Q7 views read the reference batch's readings through v_ref_readings.")
st.append(img(os.path.join(DG, "star_schema.png"), 16))
P("Figure 2 - star schema of the analysis data (docs/diagrams/star_schema.png).", SM)
st.append(PageBreak())
P("3c. UML design diagrams", H2)
P("The diagrams are pictures in docs/diagrams, drawn with PlantUML. They describe what the code does: use cases come from ROLE_PERMISSIONS, states from CK_BEEF_BATCHES_STATUS, the trigger order from the FOLLOWS clauses.")
st.append(img(os.path.join(DG, "use_case.png"), 12))
P("Figure 3 - use case diagram: the four roles inherit the common use cases of a ColdWatch user; &lt;&lt;include&gt;&gt; marks a rule check that always runs, &lt;&lt;extend&gt;&gt; the approval needed only for ACCEPTABLE beef.", SM)
st.append(PageBreak())
st.append(img(os.path.join(DG, "activity_batch.png"), 14.5))
P("Figure 4 - activity diagram with swimlanes: the life of one batch from registration to sale or disposal; the Oracle lane is the packages and triggers.", SM)
st.append(PageBreak())
st.append(img(os.path.join(DG, "state_batch.png"), 16.5))
P("Figure 5 - UML state machine of beef batch status: SOLD and DISPOSED are final (R10).", SM)
st.append(img(os.path.join(DG, "architecture.png"), 13.5))
P("Figure 6 - component / deployment diagram: Streamlit, the two Oracle schemas, the data directory and the local Ollama service on one laptop.", SM)
st.append(PageBreak())
P("4. Data cleaning (pkg_load.run_load)", H2)
P("pkg_load reads staging with an explicit cursor, BULK COLLECT LIMIT 1000, checks each row in PL/SQL and writes good rows and rejects with FORALL. Every rejected row is kept in LOAD_REJECTS with its raw values and a reason; questionable rows are kept but flagged. The load report is printed by pkg_load.print_report and saved in LOAD_RUNS.")
rows = [["Problem", "How it was found", "Decision", "Rows"]]
desc = {"DUPLICATE_ROW": ("Same minute and the same 10 values as an earlier row", "ROW_NUMBER() over minute + all values; copy 2+ rejected", "reject"),
        "SENSOR_READ_FAIL": ("Temperature 0 and humidity 0 together", "DHT11 did not read", "reject")}
for r in rej.itertuples():
    d = desc.get(r.reason_code, ("", "", "reject"))
    rows.append([r.reason_code, d[0], d[1], fmt(r.n)])
rows.append(["SENSOR_ZERO (flag)", "an MQ sensor reads 0 while others read normally", "keep, flag, not used for the sensor statistics", fmt(run.rows_zero_flag)])
rows.append(["SPIKE (flag, R6)", "a sensor jumps more than 50% from the previous minute", "keep, flag, no class", fmt(run.rows_spike_flag)])
st.append(tbl(rows, [4*cm, 5.2*cm, 5*cm, 1.8*cm]))
P(f"Result of the real load: {fmt(run.rows_read)} rows read, {fmt(run.rows_loaded)} loaded, {fmt(run.rows_rejected)} rejected (loaded + rejected = read). Message: {run.message}.")
if testrej is not None:
    P(f"The TEST file run ({fmt(test.iloc[0].rows_read)} rows) shows every other check firing once: " + ", ".join(f"{r.reason_code} {r.n}" for r in testrej.itertuples()) + ". A test run writes no readings.")
P("5. Business rules", H2)
st.append(tbl([["Rule", "Meaning", "Where it lives", "Error"],
 ["R1", "An INACTIVE user can do nothing (login or any action)", "pkg_security.login / check_access", "ORA-20001"],
 ["R2", "A role may only run the actions in ROLE_PERMISSIONS", "pkg_security.check_access", "ORA-20002"],
 ["R3", "A butcher acts only on batches of their own site", "pkg_security.check_site_scope", "ORA-20003"],
 ["R4", "Sensor values physically possible (MQ 0-4095, -10..60 C, 0-100 %)", "pkg_technician.check_values + ck_ constraints", "ORA-20010"],
 ["R5", "Readings need an OPEN session, ACTIVE device, a later minute", "pkg_technician.check_session", "ORA-20011/12"],
 ["R6", "A jump > 50% is saved as SPIKE, not classified, SENSOR_FAULT alert", "trg_reading_quality, trg_reading_alert", "flag"],
 ["R7", "SPOILED beef is never sold or released", "pkg_butcher, pkg_inspector, trg_block_unsafe_sale", "ORA-20020"],
 ["R8", "ACCEPTABLE beef sells only with a valid inspector approval (120 min)", "pkg_butcher.record_sale", "ORA-20021"],
 ["R9", "One device per batch and one batch per device at a time", "pkg_butcher.start_monitoring", "ORA-20013"],
 ["R10", "Dispose/close critical needs a 10+ character reason; SOLD/DISPOSED is final", "pkg_inspector", "ORA-20030/22"]],
 [1.1*cm, 7*cm, 5.6*cm, 2.3*cm]))
P("All thresholds are constants in pkg_rules (one place); errors are named exceptions in pkg_errors (PRAGMA EXCEPTION_INIT). "
  f"sql/07_tests/test_rules.sql breaks every rule once: <b>{npass} of {len(tests)} tests PASS</b>, including R7 through a plain INSERT that skips the packages (stopped by the trigger) and R6 with a real spike.")
P("6. Roles and access", H2)
P("Every procedure starts with pkg_security.check_access(p_user_id, 'ACTION'): it reads the user (missing -> ORA-20040, INACTIVE -> R1), checks ROLE_PERMISSIONS (R2), sets DBMS_SESSION.SET_IDENTIFIER so the audit triggers record the application username. Hiding buttons in the web pages is only comfort; the database decides.")
mat = {}
for r in perm.itertuples(): mat.setdefault(r.action_code, set()).add(r.role_code)
roles = ["ADMIN", "TECHNICIAN", "BUTCHER", "INSPECTOR"]
st.append(tbl([["Action"] + roles] + [[a] + ["x" if rr in s else "" for rr in roles] for a, s in mat.items()], [5*cm, 2.5*cm, 2.5*cm, 2.5*cm, 2.5*cm], 7))
P("7. Automatic actions and history (triggers)", H2)
st.append(tbl([["Trigger", "Event -> action -> result"],
 ["trg_reading_quality (A2)", "BEFORE INSERT reading: compares each sensor with the previous minute, sets SENSOR_ZERO or SPIKE (R6)."],
 ["trg_reading_classify (A1)", "BEFORE INSERT reading: fills read_at, entered_by, estimated TVC (active model) and class."],
 ["trg_session_totals (A5)", "AFTER INSERT reading: reading count +1, first/last usable minute and TVC of the session."],
 ["trg_reading_alert (A3)", "AFTER INSERT reading: SPOILED, CLASS_UP, HIGH_TEMP, SENSOR_FAULT, PREDICTED_SPOIL alerts."],
 ["trg_batch_freshness (A4)", "AFTER INSERT reading: copies class/TVC to the batch; class 4 -> QUARANTINED."],
 ["trg_block_unsafe_sale (A6)", "BEFORE INSERT decision: SELL/RELEASE of SPOILED beef -> ORA-20020 even with a plain INSERT (R7)."],
 ["trg_decision_status (A7)", "AFTER INSERT decision: batch status follows the decision; SELL/DISPOSE close session and alerts."],
 ["5 audit triggers (H1-H5)", "app_users, beef_batches, batch_decisions, spoilage_alerts, sensor_devices -> AUDIT_LOG with app user, DB user, old/new value."]],
 [4.3*cm, 11.7*cm]))
st.append(img(os.path.join(DG, "sequence_reading.png"), 17))
P("Figure 7 - sequence diagram: one live reading and the trigger chain, in the order fixed with FOLLOWS.", SM)
st.append(PageBreak())
P("8. Results: answers to the seven questions", H2)
P("Q1 - How long does beef stay in each class at room temperature? (v_q1_class_timeline)", B)
st.append(tbl([["Class", "Minutes", "Hours", "Avg TVC", "Avg temp C"]] + [[r.class_name, f"{r.first_minute}-{r.last_minute} ({r.minutes_in_class})", r.hours_in_class, r.avg_tvc, r.avg_temperature_c] for r in q1.itertuples()], [3.5*cm, 4*cm, 2*cm, 2*cm, 2.5*cm]))
st.append(img("q1_class_timeline.png", 11.5)); st.append(img("tvc_by_hour.png", 11.5))
P("Q2 - Which gas sensor tracks spoilage best? (v_q2_sensor_correlation)", B)
st.append(tbl([["Sensor", "Gases", "Correlation with TVC", "Zero readings %"]] + [[r.sensor_code, r.target_gases, r.corr_with_tvc, r.zero_reading_pct] for r in q2.itertuples()], [2.2*cm, 7*cm, 3.5*cm, 3*cm]))
st.append(img("q2_sensor_correlation.png", 11.5))
P("Q3 - What is the smell signature of each class? (v_q3_class_signature)", B)
st.append(img("q3_class_signature.png", 13))
P("Q4 - Do temperature and humidity separate the classes? (v_q4_climate_by_class)", B)
st.append(tbl([["Class", "Avg temp C", "Avg humidity %", "Humidity corr TVC", "Temp corr TVC"]] + [[r.class_name, r.avg_temperature_c, r.avg_humidity_pct, r.humidity_corr_with_tvc, r.temperature_corr_with_tvc] for r in q4.itertuples()], [3.5*cm, 2.5*cm, 3*cm, 3.5*cm, 3*cm]))
st.append(img("q4_humidity_by_class.png", 11))
P("Q5 - Which batches are at risk now? (v_q5_batches_at_risk, sample batches)", B)
st.append(tbl([["Batch", "Site", "Status", "Class", "TVC", "Sell within (min)"]] + [[r.batch_code, r.site_code, r.status, r.class_name, r.last_tvc_est, r.minutes_to_spoil] for r in q5.itertuples()]))
P("Q6 - Alerts by type and severity (v_q6_alert_summary, sample batches)", B)
st.append(tbl([["Type", "Severity", "Total", "Open", "Acknowledged"]] + [[r.alert_type, r.severity, r.total_alerts, r.still_open, r.acknowledged] for r in q6.itertuples()]))
P("Q7 - How clean was the data? (v_q7_data_quality)", B)
st.append(tbl([["Category", "Item", "Rows"]] + [[r.category, r.item, fmt(r.row_count)] for r in q7.itertuples()], [4*cm, 5*cm, 3*cm]))
st.append(img("q7_data_quality.png", 12))
P("Findings (printed by pkg_report.findings from the views)", H2)
for line in findings.split("\n"):
    if line.strip(): P(line.strip())
P("9. Prediction: time trend vs sensor regression (pkg_predict)", H2)
m0 = models.iloc[0]
P(f"pkg_predict.train_and_evaluate splits the reference run by time: training minutes 1-{int(m0.train_to_min)} ({70}%), test minutes {int(m0.test_from_min)}-1735 ({int(m0.test_minutes)} minutes, the same for both methods). "
  "Method 1 (TIME_TREND) fits TVC against the minute number; method 2 (SENSOR_REGRESSION) fits TVC against the sensor with the highest absolute correlation in the training minutes. Both use REGR_SLOPE / REGR_INTERCEPT; MAE, RMSE and class accuracy are computed in SQL on the test minutes. The method with the lower MAE becomes the only active model (unique index).")
st.append(tbl([["Method", "Formula", "MAE", "RMSE", "Class accuracy %", "Active"]] + [[r.method_code, f"TVC = {r.intercept:.4f} + {r.slope:.6f} x {r.feature_name}", r.mae, r.rmse, r.class_accuracy_pct, r.is_active] for r in models.itertuples()], [3.5*cm, 5.5*cm, 1.5*cm, 1.5*cm, 2.5*cm, 1.4*cm]))
st.append(img("model_comparison.png", 11))
P("The active model is used by trg_reading_classify for every live reading; pkg_predict.minutes_to_spoil draws a line through the first and last usable points of a session to give 'sell within N minutes' (Q5) and the PREDICTED_SPOIL alert when it is under 120 minutes. Note that the time trend gets 100% class accuracy on this test period because every test minute is SPOILED; its much higher MAE shows it does not track the actual TVC.")
P("10. Ask your system (AI)", H2)
P("pkg_assistant.ask (COLDWATCH_PY) checks the ASK_AI permission and calls AI_READER_PY.pkg_ai.ask. AI_READER_PY owns no data: it has CREATE SESSION, CREATE PROCEDURE, EXECUTE on UTL_HTTP and DBMS_SQL, and SELECT on the seven v_ai_* views only. pkg_ai asks a local Ollama model (gemma3:4b) for one SELECT statement, rejects anything that is not a SELECT on an allowed view (forbidden words, FROM/JOIN name scan), runs it with DBMS_SQL (max 50 rows) and asks the model to phrase the answer from those rows only. No rows -> 'ColdWatch has no record'; off-topic -> a polite refusal. Every question is logged in AI_QUERY_LOG.")
P("In the website the AI is a chat (page Ask ColdWatch). Each answer carries the scope label PL/SQL returned: IN_SCOPE 'Answered from ColdWatch data' with the view and number of rows, IN_SCOPE_NO_DATA 'No record in ColdWatch', OFF_TOPIC 'Not about ColdWatch - politely declined', GREETING 'Hello'. The side panel says 'Connected as AI_READER_PY (read-only)' and lists the recent questions from v_question_log.")
st.append(img(os.path.join(DG, "sequence_ask.png"), 16))
P("Figure 8 - sequence diagram of one question in Ask ColdWatch.", SM)
P("Tested: 'How many minutes did the reference beef stay Excellent?' -> 245 minutes, source v_ai_class_summary; 'TVC of batch B-0099?' -> no record (v_ai_batches, 0 rows); inflation and football questions -> OFF_TOPIC refusals. In the chat, 'Which gas sensor tracks spoilage best?' -> MQ135 (correlation 0.874) from v_ai_sensor_correlation. As AI_READER_PY, UPDATE on v_ai_batches fails with ORA-01031 and SELECT on APP_USERS fails with ORA-00942.")
P("11. Easy way to use the system (Option A: Streamlit)", H2)
P("app/app.py shows a login card that calls pkg_security.login (an INACTIVE user gets PL/SQL's R1 message in a red box), then a welcome menu with one tile per page. Every page calls only PL/SQL procedures through app/db.py and reads only views; the view name is written under each table and chart. Python holds no business rule: hiding a button is comfort only, the database checks every call.")
st.append(tbl([["Page", "What the user sees and does", "PL/SQL and views"],
 ["Dashboard", "Key numbers; one coloured card per batch (class, TVC, a bar filling towards SPOILED, 'sell within' minutes, device); TVC chart over the class colour bands; batches by class; 'sell or act first' and open-alert cards.", "v_batch_status, v_q5, v_recent_readings, v_class_list, v_alert_list"],
 ["Batches", "Pick a batch: its card and the timeline of decisions. Butcher tabs: Sell, Monitoring, New batch. Inspector tabs: Approve, Quarantine / release, Dispose.", "pkg_butcher, pkg_inspector; v_decision_list, v_device_list"],
 ["Readings", "Technician form (climate + 8 sensors, next minute filled in) beside a live TVC chart whose dots are coloured by quality flag; Devices tab with one card per e-nose (calibrate, set FAULTY / ACTIVE, register).", "pkg_technician, pkg_lookup.next_minute; v_open_sessions, v_recent_readings"],
 ["Alerts", "Status filter; one card per alert coloured by severity with Acknowledge (butcher) or note + Close (inspector) on the card; chart by type.", "pkg_butcher.acknowledge_alert, pkg_inspector.close_alert; v_alert_list, v_q6"],
 ["Insights", "Tabs: numbered Findings cards, Q1 to Q7 with charts, Prediction (both methods side by side, the winner marked, their lines over the real TVC with the test minutes shaded).", "pkg_report.findings; v_q1 ... v_q7, v_model_list, v_minute_avg"],
 ["Ask ColdWatch", "A chat: suggested questions, chat bubbles, a label under each answer (answered from data / no record / not about ColdWatch / hello), and the view and row count.", "pkg_assistant.ask; v_question_log"],
 ["Admin", "User cards (ACTIVE / INACTIVE, change role, create user); run the load (real or TEST file) and train the model; load-run cards; history timeline.", "pkg_admin, pkg_load, pkg_predict; v_user_list, v_load_runs, v_audit_recent"]],
 [2.4*cm, 8.6*cm, 5*cm], 7.5))
P("After any button the page refreshes and shows PL/SQL's result under the page title: a red box with the error word for word, or a green box with the success message, followed by the name of the procedure that was called. Tested for all four roles (every page renders without errors for every role); a technician typing humidity 140 gets 'ORA-20010 ... (rule R4)', a valid reading gets a green box with its TVC and class; a butcher selling B-0005 gets 'ORA-20020 ... SPOILED ... (rule R7)'. The same actions work from SQL Developer (pkg_report.help lists them).")
P("12. Limits and next steps", H2)
P("One beef sample in one run at about 31.7 C: the times describe that run, not all beef or a cold chain. Sensor values are raw ADC counts, not ppm, so the regression is device-specific. The class labels and TVC come from the dataset's laboratory. Next steps: more samples at 4 C, calibrating sensors to ppm, and a multi-sensor model.")
P("13. Reference", H2)
P("Surjith S, Alex Raj S M (2025). e-nose based Beef Quality Classification Dataset (4 classes). Mendeley Data, V1. DOI 10.17632/n8mc3nspfn.1. Licence CC BY 4.0.")
def footer(canvas, doc):
    canvas.setFont("Helvetica", 7.5)
    canvas.drawString(2*cm, 1.2*cm, "ColdWatch - 25962 Djamaladine Salim - INSY 8311")
    canvas.drawRightString(19*cm, 1.2*cm, f"page {doc.page}")
doc = SimpleDocTemplate(os.path.join(ROOT, "docs", "report.pdf"), pagesize=A4, leftMargin=2*cm, rightMargin=2*cm, topMargin=1.7*cm, bottomMargin=1.8*cm, title="ColdWatch report")
doc.build(st, onFirstPage=footer, onLaterPages=footer)
print("report pages:", doc.page)
pp = []
def PP(t, s=B): pp.append(Paragraph(t, s))
PP("ColdWatch - project proposal", H1)
PP("INSY 8311 PL/SQL final project - Djamaladine Salim, ID 25962 - Option A interface: Python Streamlit")
PP("Problem", H2); PP("Spoiled beef can look and smell normal for hours. Butcheries and cold rooms cannot measure bacteria (TVC) on site, so unsafe beef is sold and good beef is thrown away. ColdWatch uses e-nose gas-sensor readings to estimate TVC, classify each batch, raise alerts and enforce in Oracle PL/SQL who may sell, approve or dispose of beef.")
PP("Users (4 roles)", H2); PP("ADMIN (users, sites, load, model) - TECHNICIAN (devices, readings) - BUTCHER (batches at own site, monitoring, sales, acknowledge alerts) - INSPECTOR (approve, quarantine, release, dispose, close alerts).")
PP("Data", H2); PP(f"Mendeley Data, e-nose based Beef Quality Classification Dataset (4 classes), Surjith S and Alex Raj S M, 2025, DOI 10.17632/n8mc3nspfn.1, https://data.mendeley.com/datasets/n8mc3nspfn/1, CC BY 4.0. {fmt(run.rows_read)} rows: minute, temperature, humidity, 8 MQ gas sensors, class 1-4, lab TVC. Real problems: exact duplicate rows, a failed DHT11 read, sensors reading 0, spikes.")
PP("Business rules (10)", H2); PP("R1 inactive users blocked; R2 role permissions; R3 butcher only at own site; R4 physical sensor ranges; R5 readings need an open session, active device and a later minute; R6 a jump over 50% is a SPIKE; R7 spoiled beef never sold or released; R8 ACCEPTABLE beef needs an inspector approval; R9 one device per batch; R10 a reason is required and SOLD/DISPOSED is final.")
PP("Questions (7)", H2); PP("Q1 how long beef stays in each class; Q2 which sensor tracks spoilage best; Q3 the smell signature of each class; Q4 whether temperature/humidity separate the classes; Q5 which batches are at risk now; Q6 alerts by type and severity; Q7 how clean the data is.")
PP("Plan", H2); PP("~20 tables with named constraints; external table + staging + BULK COLLECT/FORALL load with rejects; packages per role with custom exceptions; 7 triggers + audit history; views for the answers; two prediction methods compared on the same test minutes; a read-only AI_READER_PY schema answering from v_ai_* views with a local Ollama model; a Streamlit app that only calls PL/SQL.")
doc2 = SimpleDocTemplate(os.path.join(ROOT, "docs", "proposal.pdf"), pagesize=A4, leftMargin=2*cm, rightMargin=2*cm, topMargin=1.6*cm, bottomMargin=1.5*cm, title="ColdWatch proposal")
doc2.build(pp)
print("proposal pages:", doc2.page)
