# =============================================================
# oracle.py
# Everything the website asks Oracle, in one place.
# The website connects as phl_web, which may only RUN our
# packages and READ the summary views. Every rule is checked in
# Oracle; we only pass on its answer. The chatbot connects as
# the read-only phl_ai_reader.
# =============================================================

from pathlib import Path

import chatbot
import db
import joblib
import oracledb
import pandas as pd

PKG = db.OWNER + "."                             # rwanda_phl_v2.
MODEL_FILE = Path(db.__file__).resolve().parent / "prediction" / "best_model.joblib"
_model = None                                    # loaded the first time


def connect(username):
    """A connection as phl_web. CLIENT_IDENTIFIER = the logged-in
    user, so the audit triggers record WHO did each action."""
    connection = db.connect("web")
    connection.client_identifier = username or "website"
    return connection


def message(error):
    """Our rule errors (ORA-20001..20011) carry a clear message:
    give its first line. Anything else: a general message."""
    if isinstance(error, oracledb.DatabaseError):
        code = error.args[0].code
        if 20001 <= code <= 20011:
            return error.args[0].message.split("\n")[0]
    print("Database error:", error)              # details stay in the terminal
    return "The database is not available. Please try again."


def rows(table):
    """A pandas table as (column titles, rows) for the HTML tables.
    Empty values are shown as '-': missing is not zero."""
    titles = [name.replace("_", " ").capitalize() for name in table.columns]
    body = []
    for record in table.itertuples(index=False):
        body.append(["-" if pd.isna(value) else value for value in record])
    return titles, body


# ---- Log in -----------------------------------------------------
def login(username, password):
    """(user_id, role), or an Oracle error (wrong password, inactive)."""
    connection = db.connect("web")
    try:
        cursor = connection.cursor()
        user_id = cursor.callfunc(PKG + "pkg_users.login", int, [username, password])
        role = cursor.callfunc(PKG + "pkg_users.role_of", str, [user_id])
        return user_id, role
    finally:
        connection.close()


# ---- Reading ----------------------------------------------------
def summary(username, view, scope):
    """Rows of one summary view (v_ai_...) for one scope."""
    connection = connect(username)
    try:
        return db.query(connection, "SELECT * FROM " + PKG + view
                        + " WHERE scope = :scope", {"scope": scope})
    finally:
        connection.close()


def report(user, procedure, *arguments):
    """Rows from a pkg_reports procedure that returns a REF CURSOR."""
    connection = connect(user["username"])
    try:
        cursor = connection.cursor()
        result = connection.cursor()             # receives the REF CURSOR
        cursor.callproc(PKG + "pkg_reports." + procedure,
                        [user["user_id"], *arguments, result])
        return db.to_table(result)
    finally:
        connection.close()


def choices(username, table, id_column, name_column):
    """Drop-down choices [(id, name), ...] from a reference table."""
    connection = connect(username)
    try:
        cursor = connection.cursor()
        cursor.execute("SELECT " + id_column + ", " + name_column + " FROM "
                       + PKG + table + " ORDER BY 2")
        return cursor.fetchall()
    finally:
        connection.close()


# ---- Changing data (Oracle checks the rules) ----------------------
def run(user, procedure, arguments, out_id=False):
    """Run a procedure as the logged-in user and commit.
    If out_id, the last parameter is an OUT id, which is returned."""
    connection = connect(user["username"])
    try:
        cursor = connection.cursor()
        values = [user["user_id"], *arguments]
        new_id = cursor.var(int)
        if out_id:
            values.append(new_id)
        cursor.callproc(PKG + procedure, values)
        connection.commit()
        return new_id.getvalue() if out_id else None
    finally:
        connection.close()


def add_harvest(user, district_id, crop_id, plot_no, area, harvest, loss):
    """Save a harvest. Returns (record id, estimate kg, method)."""
    model_kg, model_name = model_estimate(crop_id, district_id, area, harvest)
    connection = connect(user["username"])
    try:
        cursor = connection.cursor()
        record_id = cursor.var(int)              # OUT values
        estimate = cursor.var(float)
        cursor.callproc(PKG + "pkg_records.add_harvest",
                        [user["user_id"], district_id, crop_id, plot_no, area,
                         harvest, loss, record_id, estimate, model_kg, model_name])
        connection.commit()
        method = (model_name or "crop rate").replace("_", " ").lower()
        return record_id.getvalue(), estimate.getvalue(), method
    finally:
        connection.close()


# ---- The prediction model and the chatbot --------------------------
def model_estimate(crop_id, district_id, area, harvest):
    """The best model's estimate (kg) and its name, or (None, None)
    when the notebook was not run (then Oracle uses the crop rate)."""
    global _model
    if area is None or harvest is None or not MODEL_FILE.exists():
        return None, None
    if _model is None:
        _model = joblib.load(MODEL_FILE)
    record = pd.DataFrame([{"crop_id": crop_id, "district_id": district_id,
                            "plot_area_sqm": area, "harvest_kg": harvest}])
    guess = float(_model["model"].predict(record)[0])
    return round(min(max(guess, 0), harvest), 2), _model["name"]


def ask(question):
    """The chatbot's answer, read as the read-only AI user."""
    connection = db.connect("ai")
    try:
        return chatbot.answer(connection, question)
    except Exception as error:
        return message(error)
    finally:
        connection.close()
