import hashlib
import hmac
import logging
import os
import secrets
import sys
from datetime import timedelta
from functools import wraps
from pathlib import Path

import oracledb
from flask import (
    Flask, abort, flash, g, redirect, render_template, request, send_file,
    session, url_for,
)

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent))

from config import ai_oracle_config, web_oracle_config


ITERATIONS = 310_000
ROLE_LABELS = {
    "LANDHOLDER": "Landholder",
    "OFFICER": "Land Registration Officer",
    "ADMIN": "System Administrator",
}

app = Flask(__name__, template_folder="templates", static_folder="static")
app.secret_key = os.getenv("WEB_SESSION_SECRET") or secrets.token_hex(32)
app.config.update(
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    SESSION_COOKIE_SECURE=os.getenv("WEB_COOKIE_SECURE", "false").lower() == "true",
    PERMANENT_SESSION_LIFETIME=timedelta(minutes=30),
)
logging.basicConfig(level=logging.INFO)


def get_connection():
    if "db" not in g:
        g.db = oracledb.connect(**web_oracle_config())
    return g.db


@app.teardown_appcontext
def close_connection(_error):
    connection = g.pop("db", None)
    if connection is not None:
        connection.close()


def query_rows(sql, binds=None):
    with get_connection().cursor() as cursor:
        cursor.execute(sql, binds or {})
        columns = [column[0].lower() for column in cursor.description]
        return [dict(zip(columns, row)) for row in cursor.fetchall()]


def query_one(sql, binds=None):
    rows = query_rows(sql, binds)
    return rows[0] if rows else None


def require_login(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if not session.get("user_id"):
            return redirect(url_for("login", next=request.path))
        return view(*args, **kwargs)
    return wrapped


def require_role(*roles):
    def decorator(view):
        @wraps(view)
        @require_login
        def wrapped(*args, **kwargs):
            if session.get("role") not in roles:
                abort(403)
            return view(*args, **kwargs)
        return wrapped
    return decorator


def csrf_token():
    token = session.get("csrf_token")
    if token is None:
        token = secrets.token_urlsafe(32)
        session["csrf_token"] = token
    return token


app.jinja_env.globals["csrf_token"] = csrf_token
app.jinja_env.globals["role_label"] = lambda role: ROLE_LABELS.get(role, role)


@app.before_request
def protect_post_requests():
    if session.get("user_id") and request.endpoint not in {"login", "logout", "static"}:
        try:
            active_role = query_one(
                "SELECT web_auth_pkg.fn_role_name(:user_id) role_name FROM dual",
                {"user_id": session["user_id"]},
            )["role_name"]
        except oracledb.Error:
            app.logger.exception("Could not verify the active account")
            session.clear()
            abort(503, "Account verification is temporarily unavailable.")
        if active_role != session.get("role"):
            session.clear()
            return redirect(url_for("login"))
    if request.method == "POST":
        supplied = request.form.get("csrf_token", "")
        expected = session.get("csrf_token", "")
        if not expected or not hmac.compare_digest(supplied, expected):
            abort(400, "The form expired. Reload the page and try again.")


@app.context_processor
def shared_template_context():
    return {"current_user": session.get("display_name"), "current_role": session.get("role")}


@app.get("/")
def home():
    if session.get("user_id"):
        return redirect(url_for("dashboard"))
    return redirect(url_for("login"))


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")
        try:
            with get_connection().cursor() as cursor:
                cursor.execute(
                    "SELECT web_auth_pkg.fn_password_salt(:username) FROM dual",
                    {"username": username},
                )
                result = cursor.fetchone()
                salt = result[0] if result else None
                if salt:
                    digest = hashlib.pbkdf2_hmac(
                        "sha256", password.encode("utf-8"),
                        bytes.fromhex(salt), ITERATIONS
                    ).hex()
                    cursor.execute(
                        "SELECT web_auth_pkg.fn_authenticate(:username,:digest) FROM dual",
                        {"username": username, "digest": digest},
                    )
                    user_id = int(cursor.fetchone()[0] or 0)
                    if user_id:
                        cursor.execute(
                            """
                            SELECT web_auth_pkg.fn_role_name(:user_id),
                                   web_auth_pkg.fn_display_name(:user_id),
                                   web_auth_pkg.fn_district_id(:user_id)
                            FROM dual
                            """,
                            {"user_id": user_id},
                        )
                        role, display_name, district_id = cursor.fetchone()
                        if role in ROLE_LABELS:
                            session.clear()
                            session.permanent = True
                            session["user_id"] = user_id
                            session["role"] = role
                            session["display_name"] = display_name
                            session["district_id"] = int(district_id) if district_id is not None else None
                            session["csrf_token"] = secrets.token_urlsafe(32)
                            destination = request.args.get("next", "")
                            if destination.startswith("/") and not destination.startswith("//"):
                                return redirect(destination)
                            return redirect(url_for("dashboard"))
            flash("Sign-in failed. Check your account and password.", "error")
        except oracledb.Error:
            app.logger.exception("Sign-in failed while contacting Oracle")
            flash("Sign-in is temporarily unavailable. Please try again.", "error")
    return render_template("login.html")


@app.post("/logout")
@require_login
def logout():
    session.clear()
    flash("You have signed out.", "success")
    return redirect(url_for("login"))


@app.get("/dashboard")
@require_login
def dashboard():
    gap = query_rows(
        """SELECT district_name,parcel_count,gap_parcel_count,gap_percent
           FROM vw_ai_registration_gap_by_district
           ORDER BY gap_percent DESC NULLS LAST"""
    )
    right_types = query_rows(
        """SELECT land_right_type,parcel_count,unregistered_count
           FROM vw_ai_right_type_gap ORDER BY unregistered_count DESC"""
    )
    status_counts = query_rows(
        """SELECT current_status,COUNT(*) parcel_count
           FROM vw_web_parcels GROUP BY current_status ORDER BY parcel_count DESC"""
    )
    return render_template(
        "dashboard.html",
        gap=gap,
        right_types=right_types,
        status_counts=status_counts,
        total_parcels=sum(row["parcel_count"] for row in status_counts),
    )


@app.get("/parcels")
@require_role("LANDHOLDER")
def parcels():
    parcel_id = request.args.get("parcel_id", "").strip()
    rows = query_rows(
        """SELECT parcel_id,district_name,sector_name,current_status,land_right_type
           FROM vw_web_parcels
           WHERE (:parcel_id IS NULL OR parcel_id=:parcel_id)
           ORDER BY parcel_id FETCH FIRST 200 ROWS ONLY""",
        {"parcel_id": parcel_id or None},
    )
    applications = query_rows(
        """SELECT application_id,parcel_id,evidence_type,application_status,
                  submitted_at,review_deadline,district_name,sector_name,parcel_status
           FROM vw_web_my_applications
           WHERE applicant_user_id=:user_id
           ORDER BY submitted_at DESC""",
        {"user_id": session["user_id"]},
    )
    return render_template("parcels.html", parcels=rows, applications=applications)


@app.post("/applications")
@require_role("LANDHOLDER")
def submit_application():
    parcel_id = request.form.get("parcel_id", "").strip()
    evidence = request.form.get("evidence_type", "").strip()
    occupation = request.form.get("occupation_years", "").strip()
    try:
        occupation_years = int(occupation) if occupation else None
    except ValueError:
        flash("Occupation years must be a whole number.", "error")
        return redirect(url_for("parcels"))

    try:
        with get_connection().cursor() as cursor:
            cursor.callproc(
                "registration_pkg.sp_submit_application",
                [session["user_id"], parcel_id, evidence, occupation_years],
            )
        get_connection().commit()
        flash("Application submitted for officer review.", "success")
    except oracledb.DatabaseError as exc:
        get_connection().rollback()
        app.logger.info("Application submission rejected by PL/SQL: %s", exc)
        flash(str(exc.args[0].message).splitlines()[0], "error")
    return redirect(url_for("parcels"))


@app.get("/officer")
@require_role("OFFICER")
def officer_queue():
    if not session.get("district_id"):
        abort(403)
    applications = query_rows(
        """SELECT application_id,parcel_id,evidence_type,occupation_years,
                  application_status,submitted_at,review_deadline,district_name,
                  sector_name,parcel_status
           FROM vw_web_officer_queue
           WHERE district_id=:district_id
             AND application_status IN ('PENDING','OVERDUE')
           ORDER BY submitted_at""",
        {"district_id": session["district_id"]},
    )
    return render_template("officer.html", applications=applications)


@app.get("/officer/disputes")
@require_role("OFFICER")
def officer_disputes():
    if not session.get("district_id"):
        abort(403)
    disputes = query_rows(
        """SELECT dispute_id,parcel_id,opened_at,district_name,sector_name,parcel_status
           FROM vw_web_open_disputes
           WHERE district_id=:district_id
           ORDER BY opened_at""",
        {"district_id": session["district_id"]},
    )
    return render_template("disputes.html", disputes=disputes)


@app.post("/officer/disputes/resolve")
@require_role("OFFICER")
def resolve_dispute():
    try:
        dispute_id = int(request.form.get("dispute_id", ""))
    except ValueError:
        abort(400, "Invalid dispute identifier.")
    try:
        with get_connection().cursor() as cursor:
            cursor.callproc(
                "registration_pkg.sp_resolve_dispute",
                [session["user_id"], dispute_id],
            )
        get_connection().commit()
        flash("Dispute marked as resolved.", "success")
    except oracledb.DatabaseError as exc:
        get_connection().rollback()
        app.logger.info("Dispute resolution rejected by PL/SQL: %s", exc)
        flash(str(exc.args[0].message).splitlines()[0], "error")
    return redirect(url_for("officer_disputes"))


@app.post("/officer/review")
@require_role("OFFICER")
def review_application():
    try:
        application_id = int(request.form.get("application_id", ""))
    except ValueError:
        abort(400, "Invalid application identifier.")
    decision = request.form.get("decision", "").upper()
    if decision not in {"APPROVE", "REJECT"}:
        abort(400, "Select approve or reject.")
    reason = request.form.get("reason", "").strip() or None
    try:
        with get_connection().cursor() as cursor:
            cursor.callproc(
                "registration_pkg.sp_review_application",
                [session["user_id"], application_id, decision, reason],
            )
        get_connection().commit()
        flash(f"Application {decision.lower()}d.", "success")
    except oracledb.DatabaseError as exc:
        get_connection().rollback()
        app.logger.info("Application review rejected by PL/SQL: %s", exc)
        flash(str(exc.args[0].message).splitlines()[0], "error")
    return redirect(url_for("officer_queue"))


@app.get("/reports")
@require_role("OFFICER", "ADMIN")
def reports():
    disputes = query_rows(
        """SELECT district_name,registered_parcels,open_disputes,resolved_disputes
           FROM vw_ai_dispute_pressure ORDER BY open_disputes DESC"""
    )
    predictions = query_rows(
        """SELECT district_name,prediction_year,baseline_share,linear_share,
                  baseline_rmse,model_rmse
           FROM vw_ai_prediction ORDER BY district_name,prediction_year"""
    )
    applications = query_rows(
        """SELECT district_name,application_status,application_count
           FROM vw_ai_application_status ORDER BY district_name,application_status"""
    )
    return render_template(
        "reports.html", disputes=disputes, predictions=predictions,
        applications=applications,
    )


@app.get("/analytics")
@require_role("OFFICER", "ADMIN")
def analytics():
    data_quality = query_one("SELECT * FROM lecturer.vw_web_eda_overview")
    status_counts = query_rows(
        """SELECT current_status,COUNT(*) parcel_count
           FROM vw_web_parcels
           GROUP BY current_status ORDER BY parcel_count DESC"""
    )
    total_parcels = sum(row["parcel_count"] for row in status_counts)
    for row in status_counts:
        row["share_percent"] = (
            round(row["parcel_count"] * 100 / total_parcels, 1)
            if total_parcels else 0
        )

    gaps = query_rows(
        """SELECT district_name,parcel_count,gap_parcel_count,gap_percent
           FROM vw_ai_registration_gap_by_district
           ORDER BY gap_percent DESC NULLS LAST"""
    )
    right_types = query_rows(
        """SELECT land_right_type,parcel_count,unregistered_count
           FROM vw_ai_right_type_gap ORDER BY unregistered_count DESC"""
    )
    predictions = query_rows(
        """SELECT district_name,prediction_year,baseline_share,linear_share,
                  baseline_rmse,model_rmse
           FROM vw_ai_prediction ORDER BY district_name,prediction_year"""
    )
    comparable = [
        row for row in predictions
        if row["baseline_rmse"] is not None and row["model_rmse"] is not None
    ]
    model_metrics = {
        "prediction_count": len(predictions),
        "baseline_rmse": (
            sum(float(row["baseline_rmse"]) for row in comparable) / len(comparable)
            if comparable else None
        ),
        "model_rmse": (
            sum(float(row["model_rmse"]) for row in comparable) / len(comparable)
            if comparable else None
        ),
        "model_wins": sum(
            float(row["model_rmse"]) < float(row["baseline_rmse"])
            for row in comparable
        ),
        "comparable_count": len(comparable),
    }
    return render_template(
        "analytics.html",
        status_counts=status_counts,
        data_quality=data_quality,
        total_parcels=total_parcels,
        gaps=gaps,
        right_types=right_types,
        predictions=predictions,
        model_metrics=model_metrics,
    )


@app.get("/analysis-notebook")
@require_role("OFFICER", "ADMIN")
def analysis_notebook():
    notebook_path = ROOT.parent / "project_analysis.ipynb"
    if not notebook_path.is_file():
        abort(404, "The manual analysis notebook is not available.")
    return send_file(
        notebook_path,
        as_attachment=True,
        download_name="land_registration_analysis.ipynb",
        mimetype="application/x-ipynb+json",
    )


@app.get("/admin/accounts")
@require_role("ADMIN")
def admin_users():
    users = query_rows(
        """SELECT user_id,username,full_name,role_name,account_status,
                  assigned_district_id,district_name
           FROM vw_web_users ORDER BY username"""
    )
    districts = query_rows(
        "SELECT district_id,district_name FROM vw_web_districts ORDER BY district_name"
    )
    return render_template("admin_users.html", users=users, districts=districts)


@app.post("/admin/accounts/update")
@require_role("ADMIN")
def update_user_account():
    try:
        target_user = int(request.form.get("user_id", ""))
        district_value = request.form.get("district_id", "").strip()
        district_id = int(district_value) if district_value else None
    except ValueError:
        abort(400, "Invalid user or district identifier.")
    role = request.form.get("role", "").upper()
    status = request.form.get("account_status", "").upper()
    if role not in {"LANDHOLDER", "OFFICER", "ADMIN", "AI_ANALYST"}:
        abort(400, "Select a valid role.")
    if status not in {"ACTIVE", "INACTIVE"}:
        abort(400, "Select a valid account status.")
    try:
        with get_connection().cursor() as cursor:
            cursor.callproc(
                "land_utils_pkg.sp_set_user_account",
                [session["user_id"], target_user, role, status, district_id],
            )
        get_connection().commit()
        flash("Account updated and recorded in the audit trail.", "success")
    except oracledb.DatabaseError as exc:
        get_connection().rollback()
        app.logger.info("User account update rejected by PL/SQL: %s", exc)
        flash(str(exc.args[0].message).splitlines()[0], "error")
    return redirect(url_for("admin_users"))


@app.get("/admin/settings")
@require_role("ADMIN")
def admin_settings():
    parameters = query_rows(
        """SELECT parameter_name,parameter_value,updated_at
           FROM vw_web_system_parameters ORDER BY parameter_name"""
    )
    return render_template("admin_settings.html", parameters=parameters)


@app.post("/admin/settings")
@require_role("ADMIN")
def update_parameter():
    name = request.form.get("parameter_name", "")
    value = request.form.get("parameter_value", "").strip()
    try:
        with get_connection().cursor() as cursor:
            cursor.callproc(
                "land_utils_pkg.sp_set_parameter",
                [session["user_id"], name, value],
            )
        get_connection().commit()
        flash("System parameter updated and audited.", "success")
    except oracledb.DatabaseError as exc:
        get_connection().rollback()
        app.logger.info("Parameter update rejected by PL/SQL: %s", exc)
        flash(str(exc.args[0].message).splitlines()[0], "error")
    return redirect(url_for("admin_settings"))


@app.route("/assistant", methods=["GET", "POST"])
@require_login
def assistant():
    answer_text = None
    question = ""
    if request.method == "POST":
        question = request.form.get("question", "").strip()
        if not question:
            flash("Enter a question to continue.", "error")
        elif len(question) > 500:
            flash("Keep the question under 500 characters.", "error")
        else:
            from ai_chatbot import OllamaError, answer
            try:
                with oracledb.connect(**ai_oracle_config()) as ai_connection:
                    answer_text = answer(question, ai_connection)
            except OllamaError as exc:
                app.logger.exception("Local AI classification failed")
                flash(str(exc), "error")
            except oracledb.Error:
                app.logger.exception("Read-only AI database query failed")
                flash(
                    "The approved data service is temporarily unavailable.",
                    "error",
                )
    return render_template(
        "assistant.html", answer_text=answer_text, question=question
    )


@app.errorhandler(403)
def forbidden(_error):
    return render_template("error.html", code=403, message="Your account is not permitted to access this page."), 403


@app.errorhandler(400)
def bad_request(error):
    return render_template("error.html", code=400, message=getattr(error, "description", "Invalid request.")), 400


@app.errorhandler(500)
def internal_error(_error):
    app.logger.exception("Unhandled frontend error")
    return render_template("error.html", code=500, message="The request could not be completed. Please try again."), 500


@app.errorhandler(503)
def service_unavailable(error):
    return render_template(
        "error.html", code=503,
        message=getattr(error, "description", "Service is temporarily unavailable."),
    ), 503


if __name__ == "__main__":
    app.run(
        host=os.getenv("WEB_HOST", "127.0.0.1"),
        port=int(os.getenv("WEB_PORT", "5000")),
        debug=False,
    )
