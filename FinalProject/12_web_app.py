import hashlib
import hmac
import importlib.util
import math
import os
import re
from pathlib import Path
import secrets
import sqlite3
import time
import json
from contextlib import contextmanager
from functools import wraps

from flask import Flask, abort, flash, g, redirect, render_template, request, session, url_for
from flask.sessions import SessionInterface
import oracledb

app = Flask(__name__, root_path=str(Path(__file__).resolve().parent))
app.config.update(
    SECRET_KEY=os.environ.get("FLASK_SECRET_KEY"),
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SECURE=os.environ.get("FLASK_COOKIE_SECURE", "1") == "1",
    SESSION_COOKIE_SAMESITE="Lax",
)
if not app.config["SECRET_KEY"]:
    raise RuntimeError("Set FLASK_SECRET_KEY before starting the application.")

ROOT = Path(__file__).resolve().parent
SESSION_DB = Path(os.environ.get("FLASK_SESSION_DB", ROOT / "instance" / "sessions.sqlite3"))
ORACLE_DSN = os.environ.get("ORACLE_DSN", "127.0.0.1:1522/SLLPAS_TEST")
if ":1521/" in ORACLE_DSN or ORACLE_DSN.upper().endswith("/XEPDB1"):
    raise RuntimeError("This test build refuses the production Oracle XE endpoint.")
if ":1522/" not in ORACLE_DSN or not ORACLE_DSN.upper().endswith("/SLLPAS_TEST"):
    raise RuntimeError("Set ORACLE_DSN to the isolated test service on port 1522 ending in /SLLPAS_TEST.")
PROXY_USER = os.environ.get("ORACLE_PROXY_USER", "SLLPAS_FLASK")
PROXY_PASSWORD = os.environ.get("ORACLE_PROXY_PASSWORD")
SESSION_TTL = 3600

_ai_spec = importlib.util.spec_from_file_location(
    "sllpas_ai_assistant", ROOT / "11_ai_assistant.py"
)
_ai_module = importlib.util.module_from_spec(_ai_spec)
_ai_spec.loader.exec_module(_ai_module)


@contextmanager
def _session_db():
    SESSION_DB.parent.mkdir(parents=True, exist_ok=True)
    connection = sqlite3.connect(SESSION_DB, timeout=5)
    try:
        connection.execute("""
            CREATE TABLE IF NOT EXISTS web_sessions (
                token_hash TEXT PRIMARY KEY,
                payload TEXT NOT NULL,
                expires_at INTEGER NOT NULL
            )
        """)
        yield connection
        connection.commit()
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()


class ServerSession(dict):
    def __init__(self, initial=None, token=None, new=False):
        super().__init__(initial or {})
        self.token = token
        self.new = new


class SQLiteSessionInterface(SessionInterface):
    def open_session(self, app, req):
        token = req.cookies.get("sllpas_session")
        if not token or not re.fullmatch(r"[a-f0-9]{64}", token):
            return ServerSession(new=True)
        token_hash = hashlib.sha256(token.encode()).hexdigest()
        try:
            with _session_db() as db:
                row = db.execute(
                    "SELECT payload, expires_at FROM web_sessions WHERE token_hash=?",
                    (token_hash,),
                ).fetchone()
        except sqlite3.Error:
            app.logger.exception("Session store unavailable")
            return ServerSession(new=True)
        if not row or row[1] < int(time.time()):
            return ServerSession(new=True)
        try:
            payload = json.loads(row[0])
            if not isinstance(payload, dict):
                raise ValueError("Invalid session payload")
            return ServerSession(payload, token=token)
        except (TypeError, ValueError):
            app.logger.warning("Discarding malformed server-side session")
            return ServerSession(new=True)

    def save_session(self, app, sess, response):
        if not sess:
            if sess.token:
                with _session_db() as db:
                    db.execute("DELETE FROM web_sessions WHERE token_hash=?",
                               (hashlib.sha256(sess.token.encode()).hexdigest(),))
            response.delete_cookie("sllpas_session", httponly=True, samesite="Lax")
            return
        if sess.new or not sess.token:
            sess.token = secrets.token_hex(32)
        payload = __import__("json").dumps(dict(sess), separators=(",", ":"))
        expires = int(time.time()) + SESSION_TTL
        with _session_db() as db:
            db.execute("DELETE FROM web_sessions WHERE expires_at < ?", (int(time.time()),))
            db.execute("""
                INSERT OR REPLACE INTO web_sessions(token_hash,payload,expires_at)
                VALUES(?,?,?)
            """, (hashlib.sha256(sess.token.encode()).hexdigest(), payload, expires))
        response.set_cookie(
            "sllpas_session", sess.token, max_age=SESSION_TTL, httponly=True,
            secure=app.config["SESSION_COOKIE_SECURE"], samesite="Lax", path="/",
        )


app.session_interface = SQLiteSessionInterface()


def _db_connect(username=None, password=None):
    if username and password is not None:
        # Authenticate the submitted Oracle credentials directly.
        return oracledb.connect(user=username, password=password, dsn=ORACLE_DSN)
    if not PROXY_PASSWORD:
        raise RuntimeError("ORACLE_PROXY_PASSWORD is not configured.")
    if not username:
        raise RuntimeError("Authenticated Oracle username is unavailable.")
    return oracledb.connect(
        user=f"{PROXY_USER}[{username}]",
        password=PROXY_PASSWORD,
        dsn=ORACLE_DSN,
    )


def _identity(connection, require_proxy=True):
    with connection.cursor() as cursor:
        values = [cursor.var(oracledb.DB_TYPE_NUMBER), cursor.var(oracledb.DB_TYPE_VARCHAR),
                  cursor.var(oracledb.DB_TYPE_VARCHAR), cursor.var(oracledb.DB_TYPE_VARCHAR)]
        cursor.callproc("sllpas.pkg_web.get_identity", values)
        row = tuple(value.getvalue() for value in values)
        proxy = cursor.execute("SELECT SYS_CONTEXT('USERENV','PROXY_USER') FROM dual").fetchone()[0]
        if require_proxy and proxy != PROXY_USER.upper():
            raise PermissionError("Unexpected Oracle proxy identity.")
        return {"user_id": int(row[0]), "username": row[1], "full_name": row[2], "role": row[3]}


def _rotate_session():
    old_token = session.token
    if old_token:
        with _session_db() as db:
            db.execute("DELETE FROM web_sessions WHERE token_hash=?",
                       (hashlib.sha256(old_token.encode()).hexdigest(),))
    session.clear()
    session.token = None
    session.new = True


def _has_permission(connection, user_id, action):
    try:
        with connection.cursor() as cursor:
            result = cursor.var(oracledb.DB_TYPE_CHAR, size=1)
            cursor.callproc("sllpas.pkg_web.has_permission", [user_id, action, result])
            return str(result.getvalue()).strip().upper() == "Y"
    except Exception:
        # Database or conversion errors always deny access.
        return False


def _ai_query_runner(connection, user_id):
    def run(query_type):
        with connection.cursor() as cursor:
            rows_var = cursor.var(oracledb.DB_TYPE_CURSOR)
            cursor.callproc("sllpas.pkg_web.ai_query", [user_id, query_type, rows_var])
            result_cursor = rows_var.getvalue()
            return [column[0] for column in result_cursor.description], result_cursor.fetchall()
    return run


def _current_user():
    if not session.get("oracle_username"):
        return None
    if "identity" not in g:
        connection = _db_connect(username=session["oracle_username"])
        try:
            g.identity = _identity(connection)
        except Exception:
            session.clear()
            raise
        finally:
            connection.close()
    return g.identity


def login_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        try:
            if _current_user() is None:
                return redirect(url_for("login", next=request.path))
        except Exception:
            app.logger.exception("Could not validate authenticated Oracle session")
            session.clear()
            flash("Your login is no longer valid. Please sign in again.", "error")
            return redirect(url_for("login"))
        return view(*args, **kwargs)
    return wrapped


def roles_required(*allowed):
    def decorator(view):
        @wraps(view)
        @login_required
        def wrapped(*args, **kwargs):
            if g.identity["role"] not in allowed:
                abort(403)
            return view(*args, **kwargs)
        return wrapped
    return decorator


def csrf_protect(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if request.method == "POST":
            supplied = request.form.get("csrf_token", "")
            expected = session.get("csrf_token", "")
            if not supplied or not expected or not hmac.compare_digest(supplied, expected):
                abort(400, "Invalid CSRF token")
        return view(*args, **kwargs)
    return wrapped


@app.context_processor
def inject_request_identity():
    try:
        user = _current_user()
    except Exception:
        user = None
    if "csrf_token" not in session:
        session["csrf_token"] = secrets.token_urlsafe(32)
    return {"current_user": user, "csrf_token": session.get("csrf_token", "")}


@app.route("/login", methods=["GET", "POST"])
@csrf_protect
def login():
    if request.method == "GET" and session.get("oracle_username"):
        try:
            if _current_user() is not None:
                return redirect(url_for("home"))
        except Exception:
            session.clear()
    if request.method == "POST":
        username = request.form.get("username", "").strip().lower()
        if username.startswith("sllpas_"):
            username = username[len("sllpas_"):]
        password = request.form.get("password", "")
        if (not username or not re.fullmatch(r"[A-Za-z0-9_]{1,50}", username)
                or not password or len(password) > 256):
            flash("Enter your Oracle username and password.", "error")
            return render_template("login.html")
        oracle_user = "SLLPAS_" + username.upper()
        connection = None
        try:
            connection = _db_connect(oracle_user, password)
            identity = _identity(connection, require_proxy=False)
            if identity["username"].lower() != username:
                raise PermissionError("Account mapping mismatch.")
            if not PROXY_PASSWORD:
                raise RuntimeError("ORACLE_PROXY_PASSWORD is not configured.")
            # Ensure proxy authentication is usable before establishing web session.
            probe = _db_connect(oracle_user)
            try:
                proxy_identity = _identity(probe)
                if proxy_identity["user_id"] != identity["user_id"]:
                    raise PermissionError("Proxy account mapping mismatch.")
            finally:
                probe.close()
        except Exception:
            flash("Login failed. Check your credentials or contact the administrator.", "error")
            return render_template("login.html"), 401
        finally:
            if connection:
                connection.close()
        _rotate_session()
        session["oracle_username"] = oracle_user
        session["csrf_token"] = secrets.token_urlsafe(32)
        return redirect(url_for("home"))
    return render_template("login.html")


@app.route("/logout", methods=["POST"])
@login_required
@csrf_protect
def logout():
    session.clear()
    response = redirect(url_for("login"))
    response.delete_cookie("sllpas_session", httponly=True, samesite="Lax")
    return response


@app.route("/")
@login_required
def home():
    connection = None
    try:
        identity = g.identity
        connection = _db_connect(username=session["oracle_username"])
        stats = None
        if identity["role"] != "PASSENGER" and _has_permission(
                connection, identity["user_id"], "VIEW_ANALYTICS"):
            with connection.cursor() as cursor:
                values = [cursor.var(oracledb.DB_TYPE_NUMBER) for _ in range(3)]
                cursor.callproc("sllpas.pkg_web.dashboard_stats", [identity["user_id"], *values])
                row = tuple(value.getvalue() for value in values)
            stats = {"monthly_rows": row[0], "airports": row[1], "snapshot_claims": row[2]}
        with connection.cursor() as cursor:
            result = cursor.var(oracledb.DB_TYPE_CURSOR)
            cursor.callproc("sllpas.pkg_web.list_claims", [identity["user_id"], result])
            claims_rows = result.getvalue().fetchall()
        from collections import Counter
        status_counts = Counter(str(claim[5]) for claim in claims_rows)
        return render_template(
            "index.html", stats=stats, claims=claims_rows,
            role=identity["role"], status_counts=status_counts,
        )
    except Exception:
        app.logger.exception("Dashboard data unavailable")
        return render_template("error.html", message="Dashboard data is temporarily unavailable."), 503
    finally:
        if connection:
            connection.close()


@app.route("/analytics")
@login_required
def analytics():
    connection = None
    try:
        connection = _db_connect(username=session["oracle_username"])
        if not _has_permission(connection, g.identity["user_id"], "VIEW_ANALYTICS"):
            abort(403)
    except oracledb.Error:
        app.logger.exception("Analytics permission check failed")
        return render_template("error.html", message="Analytics are temporarily unavailable."), 503
    finally:
        if connection:
            connection.close()
    charts = [
        ("Top Airports", "q1_top_airports.png"), ("Claim Outcomes", "q2_outcomes.png"),
        ("Top Claimed Items", "q2_top_items.png"), ("Claims by Month", "q3_month_of_year.png"),
        ("Claims by Weekday", "q3_weekday.png"), ("Yearly Claim Trends", "q3_yearly_trend.png"),
        ("Payments by Airline", "q4_paid_by_airline.png"), ("Payments by Item", "q4_paid_by_item.png"),
    ]
    return render_template("analytics.html", charts=charts)


@app.route("/claims", methods=["GET", "POST"])
@login_required
@csrf_protect
def claims():
    user = g.identity
    connection = _db_connect(username=session["oracle_username"])
    try:
        with connection.cursor() as cursor:
            if request.method == "POST":
                if user["role"] != "PASSENGER":
                    abort(403)
                airport = request.form.get("airport_code", "").strip().upper()
                amount = request.form.get("amount", type=float)
                from datetime import date, datetime
                try:
                    incident_date = date.fromisoformat(request.form.get("incident_date", ""))
                except ValueError:
                    incident_date = None
                if (len(airport) not in range(3, 5) or amount is None or not math.isfinite(amount)
                        or amount <= 0 or amount > 50000 or not incident_date):
                    flash("Enter a valid airport, incident date, and positive amount.", "error")
                else:
                    claim_id = cursor.var(oracledb.DB_TYPE_NUMBER)
                    cursor.callproc("sllpas.pkg_claims.submit_claim_with_id", [
                        user["user_id"], airport, datetime.combine(incident_date, datetime.min.time()), amount, claim_id,
                        None, None, None,
                    ])
                    flash(f"Claim submitted. Reference {claim_id.getvalue()}.", "success")
                    return redirect(url_for("claims"))
            result = cursor.var(oracledb.DB_TYPE_CURSOR)
            cursor.callproc("sllpas.pkg_web.list_claims", [user["user_id"], result])
            claims_rows = result.getvalue().fetchall()
        from datetime import date
        return render_template("claims.html", claims=claims_rows, role=user["role"], today=date.today().isoformat())
    except oracledb.Error:
        app.logger.exception("Claim request failed")
        flash("The claim request could not be completed.", "error")
        from datetime import date
        return render_template("claims.html", claims=[], role=user["role"], today=date.today().isoformat()), 503
    finally:
        connection.close()


@app.route("/claims/<int:claim_id>/decision", methods=["POST"])
@roles_required("OFFICER")
@csrf_protect
def decide_claim(claim_id):
    decision = request.form.get("decision", "").upper()
    if decision not in {"APPROVE", "DENY", "SETTLE"}:
        abort(400)
    amount = request.form.get("amount", type=float)
    if decision == "SETTLE" and (amount is None or not math.isfinite(amount) or amount < 0):
        abort(400)
    connection = _db_connect(username=session["oracle_username"])
    try:
        with connection.cursor() as cursor:
            cursor.callproc("sllpas.pkg_claims.decide_claim", [
                g.identity["user_id"], claim_id, decision,
                amount, request.form.get("reason", "")[:400],
            ])
        flash("Claim decision recorded.", "success")
    except oracledb.Error:
        app.logger.exception("Decision rejected")
        flash("The database rejected this claim action.", "error")
    finally:
        connection.close()
    return redirect(url_for("claims"))


@app.route("/claims/<int:claim_id>/approve-large", methods=["POST"])
@roles_required("MANAGER")
@csrf_protect
def approve_large(claim_id):
    amount = request.form.get("amount", type=float)
    if amount is None or not math.isfinite(amount) or amount < 0:
        abort(400)
    connection = _db_connect(username=session["oracle_username"])
    try:
        with connection.cursor() as cursor:
            cursor.callproc("sllpas.pkg_claims.approve_large", [
                g.identity["user_id"], claim_id, amount, request.form.get("reason", "")[:400],
            ])
        flash("Manager approval recorded.", "success")
    except oracledb.Error:
        app.logger.exception("Large claim approval rejected")
        flash("The database rejected this approval.", "error")
    finally:
        connection.close()
    return redirect(url_for("claims"))


@app.route("/claims/<int:claim_id>/assign", methods=["POST"])
@roles_required("ADMIN", "MANAGER")
@csrf_protect
def assign_claim(claim_id):
    officer_id = request.form.get("officer_id", type=int)
    if officer_id is None:
        abort(400)
    connection = _db_connect(username=session["oracle_username"])
    try:
        with connection.cursor() as cursor:
            cursor.callproc("sllpas.pkg_claims.assign_claim", [
                g.identity["user_id"], claim_id, officer_id,
            ])
        flash("Claim assigned.", "success")
    except oracledb.Error:
        app.logger.exception("Claim assignment rejected")
        flash("The database rejected this assignment.", "error")
    finally:
        connection.close()
    return redirect(url_for("claims"))


@app.route("/claims/<int:claim_id>/note", methods=["POST"])
@roles_required("OFFICER")
@csrf_protect
def add_claim_note(claim_id):
    note = request.form.get("note", "").strip()
    if not note or len(note) > 400:
        abort(400)
    connection = _db_connect(username=session["oracle_username"])
    try:
        with connection.cursor() as cursor:
            cursor.callproc("sllpas.pkg_claims.add_note", [g.identity["user_id"], claim_id, note])
        flash("Internal note added.", "success")
    except oracledb.Error:
        app.logger.exception("Claim note rejected")
        flash("The database rejected this note.", "error")
    finally:
        connection.close()
    return redirect(url_for("claims"))


@app.route("/claims/<int:claim_id>/reopen", methods=["POST"])
@roles_required("ADMIN")
@csrf_protect
def reopen_claim(claim_id):
    reason = request.form.get("reason", "").strip()
    if len(reason) < 5 or len(reason) > 400:
        abort(400)
    connection = _db_connect(username=session["oracle_username"])
    try:
        with connection.cursor() as cursor:
            cursor.callproc("sllpas.pkg_claims.reopen_claim", [g.identity["user_id"], claim_id, reason])
        flash("Claim reopened.", "success")
    except oracledb.Error:
        app.logger.exception("Claim reopening rejected")
        flash("The database rejected this request.", "error")
    finally:
        connection.close()
    return redirect(url_for("claims"))


@app.route("/assistant", methods=["GET", "POST"])
@login_required
@csrf_protect
def assistant():
    result = None
    error = None
    question = ""
    try:
        connection = _db_connect(username=session["oracle_username"])
        with connection.cursor() as cursor:
            if not _has_permission(connection, g.identity["user_id"], "ASK_AI"):
                abort(403)
        if request.method == "POST":
            question = request.form.get("question", "").strip()
            if not question or len(question) > 1000:
                error = "Enter a question up to 1,000 characters."
            else:
                result = _ai_module.answer_question(
                    question, connection, log_answers=False,
                    query_runner=_ai_query_runner(connection, g.identity["user_id"]),
                )
        return render_template("assistant.html", result=result, error=error, question=question)
    except oracledb.Error:
        app.logger.exception("Assistant request failed")
        return render_template("assistant.html", result=None, error="AI query unavailable.", question=question), 503
    finally:
        if "connection" in locals():
            connection.close()


@app.route("/predictions")
@login_required
def predictions():
    connection = None
    try:
        connection = _db_connect(username=session["oracle_username"])
        with connection.cursor() as cursor:
            if not _has_permission(connection, g.identity["user_id"], "VIEW_ANALYTICS"):
                abort(403)
            outputs = [cursor.var(oracledb.DB_TYPE_CURSOR) for _ in range(3)]
            cursor.callproc("sllpas.pkg_web.get_predictions", [g.identity["user_id"], *outputs])
            evaluations, forecasts, alerts = [out.getvalue().fetchall() for out in outputs]
        return render_template("predictions.html", evaluations=evaluations, forecasts=forecasts, alerts=alerts)
    except oracledb.Error:
        app.logger.exception("Prediction data unavailable")
        return render_template("error.html", message="Prediction data is temporarily unavailable."), 503
    finally:
        if connection:
            connection.close()


@app.errorhandler(403)
def forbidden(error):
    return render_template("error.html", message="You are not authorized to perform this action."), 403


@app.errorhandler(400)
def bad_request(error):
    return render_template("error.html", message="The request was invalid or its security token expired."), 400


if __name__ == "__main__":
    app.run(debug=False)
