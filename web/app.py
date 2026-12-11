"""Simple web interface (Option A) for the Agricultural Production Management System.

Every button calls the PL/SQL package agri_ui_pkg.run_option in Oracle. All checks
(role, account status, business rules) happen in PL/SQL; this page only shows the
DBMS_OUTPUT text that PL/SQL prints, including the PL/SQL error messages.

Run:   python web/app.py      then open http://127.0.0.1:5000
"""
import os
import sys

import oracledb
from flask import Flask, render_template, request, send_from_directory

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "python"))
from db_config import db_params  # noqa: E402  (password from AGRI_DB_PASSWORD)
from output_format import parse  # noqa: E402  (DBMS_OUTPUT text -> tables / messages for the page)

app = Flask(__name__)

# option number -> (group, title, permission, [form fields], chart)
# the numbers are the same as in agri_ui_pkg.run_option
OPTIONS = {
    1:  ("Reports", "Q1 Top crops by district", "VIEW_REPORTS", ["Year (e.g. 2025)", "District (empty = all)"], "01a_top_crop_count.png"),
    2:  ("Reports", "Q2 Post-harvest loss rates", "VIEW_REPORTS", ["Year (e.g. 2025)"], "02_loss_rates.png"),
    3:  ("Reports", "Q3 Fertilizer vs yield", "VIEW_REPORTS", [], "03_fertilizer_vs_yield.png"),
    4:  ("Reports", "Q4 Sold / stored / lost", "VIEW_REPORTS", [], "04_sold_stored_lost.png"),
    5:  ("Reports", "Q5 Lowest-yield districts", "VIEW_REPORTS", ["Year (e.g. 2025)", "Crop (empty = all)"], "05_yield_index.png"),
    6:  ("Prediction", "Forecast 2026 for one series", "RUN_FORECAST", ["District", "Crop", "Season (A or B)"], "06_forecast.png"),
    7:  ("Prediction", "Accuracy: moving average vs trend", "RUN_FORECAST", [], None),
    8:  ("Officer", "List alerts", "REVIEW_ALERT", ["Status (OPEN / REVIEWED / CLOSED)", "Type (LOSS_RATE / YIELD_DROP / FORECAST_DROP, empty = all)"], None),
    9:  ("Officer", "Review an alert", "REVIEW_ALERT", ["Alert id", "New status (REVIEWED or CLOSED)", "Note"], None),
    10: ("Officer", "Verify / reject a harvest", "VERIFY_PRODUCTION", ["Production id", "Decision (VERIFIED or REJECTED)"], None),
    11: ("Reports", "Farm records (sold / stored / lost)", "VIEW_REPORTS", [], None),
    12: ("Data entry", "Register a farmer", "REGISTER_FARMER", ["National ID (16 digits)", "Full name", "Gender (F or M)", "Phone", "District"], None),
    13: ("Data entry", "Register a plot", "REGISTER_PLOT", ["Farmer id", "Plot code", "Area (ha)"], None),
    14: ("Data entry", "Record a harvest", "RECORD_PRODUCTION", ["Farmer id", "Plot id", "Crop", "Year", "Season (A, B or C)", "Planting date (DD-MM-YYYY)", "Harvest date (DD-MM-YYYY)", "Harvest (kg)"], None),
    15: ("Data entry", "Record a sale", "RECORD_POST_HARVEST", ["Production id", "Quantity (kg)", "Price per kg (RWF)"], None),
    16: ("Data entry", "Record storage", "RECORD_POST_HARVEST", ["Production id", "Quantity (kg)"], None),
    17: ("Data entry", "Record a loss", "RECORD_POST_HARVEST", ["Production id", "Quantity (kg)", "Cause"], None),
    18: ("AI", "Ask the AI assistant", "ASK_SYSTEM", ["Your question"], None),
    19: ("Admin", "ETL load / reject report", "RUN_ETL", [], "00_etl_rejections.png"),
    20: ("Admin", "History (audit trail)", "VIEW_AUDIT", ["Number of rows (e.g. 20)"], None),
    21: ("Admin", "Create a user", "MANAGE_USERS", ["Username", "Full name", "Role (DATA_ENTRY / AGRI_OFFICER / ADMIN)"], None),
    22: ("Admin", "Activate / deactivate a user", "MANAGE_USERS", ["User id", "Status (ACTIVE or INACTIVE)"], None),
}


def connect():
    return oracledb.connect(**db_params())


def run_plsql(user_id, option, details):
    """Calls agri_ui_pkg.run_option and returns the DBMS_OUTPUT lines."""
    with connect() as conn:
        cur = conn.cursor()
        cur.callproc("dbms_output.enable", [None])
        cur.callproc("agri_ui_pkg.run_option", [user_id, option, details])
        conn.commit()
        lines, line, status = [], cur.var(str), cur.var(int)
        while True:
            cur.callproc("dbms_output.get_line", (line, status))
            if status.getvalue() != 0:
                break
            lines.append(line.getvalue() or "")
    return lines


def ask_with_python(user_id, question):
    """Fallback for option 18 when PL/SQL cannot reach Ollama (SYS network ACL not granted yet).
    Same idea as agri_ai_pkg: role checked in PL/SQL, facts read only from the views."""
    import ask_system  # python/ask_system.py
    with connect() as conn:
        r = ask_system.ask(conn, user_id, question, verbose=False)
    rows = [[round(v, 2) if isinstance(v, float) else v for v in row] for row in (r["rows"] or [])[:10]]
    return {"kind": "ai", "question": question, "answer": r["answer"], "facts": [],
            "columns": r["columns"] or [], "rows": rows, "sql": r["sql"],
            "note": "answered by python/ask_system.py (Ollama qwen2.5:3b), because PL/SQL could not reach "
                    "Ollama. Run sql/00_optional_sys_setup.sql once as SYS to use the PL/SQL path."}


def db_status():
    """how much data is loaded, so an empty database is obvious on the page"""
    try:
        with connect() as conn:
            cur = conn.cursor()
            cur.execute("SELECT (SELECT COUNT(*) FROM nisr_crop_stats), (SELECT COUNT(*) FROM production_forecasts),"
                        " (SELECT COUNT(*) FROM crop_production) FROM dual")
            stats, forecasts, records = cur.fetchone()
        return {"stats": stats, "forecasts": forecasts, "records": records, "empty": stats == 0}
    except oracledb.DatabaseError:
        return None


@app.route("/charts/<path:name>")
def chart(name):
    return send_from_directory(os.path.join(ROOT, "docs", "charts"), name)


@app.route("/", methods=["GET", "POST"])
def index():
    with connect() as conn:
        cur = conn.cursor()
        cur.execute("SELECT user_id, username, full_name, role_code, account_status FROM system_users ORDER BY user_id")
        users = cur.fetchall()
        user_id = int(request.values.get("user", users[0][0]))
        cur.execute("SELECT action_code FROM role_permissions rp JOIN system_users u ON u.role_code = rp.role_code "
                    "WHERE u.user_id = :u AND u.account_status = 'ACTIVE'", u=user_id)
        allowed = {r[0] for r in cur.fetchall()}
    option = request.values.get("opt", type=int)
    output, blocks, values = None, None, []
    if request.method == "POST" and option in OPTIONS:
        values = [request.form.get(f"f{i}", "").strip() for i in range(len(OPTIONS[option][3]))]
        details = values[0] if option == 18 else " | ".join(values)   # same format as the SQL Developer menu
        output = run_plsql(user_id, option, details)
        blocks = parse(output)
        if option == 18 and any(l.startswith("[AI UNAVAILABLE]") for l in output) and details:
            try:
                blocks = [b for b in blocks if b["kind"] == "action"] + [ask_with_python(user_id, details)]
            except Exception as e:  # Ollama down too, or role refused: show the reason
                blocks.append({"kind": "status", "ok": False, "label": "AI UNAVAILABLE",
                               "text": "Python fallback also failed: " + str(e).split("\n")[0], "code": None})
    me = next((u for u in users if u[0] == user_id), users[0])
    menu = {}
    for n, (group, title, perm, _, _) in OPTIONS.items():
        menu.setdefault(group, []).append((n, title, perm in allowed))
    return render_template("index.html", users=users, me=me, menu=menu, option=option,
                           opt=OPTIONS.get(option), output=output, blocks=blocks, values=values,
                           inactive=me[4] != "ACTIVE", db=db_status())


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=False)
