
import os
from functools import wraps

import oracledb
from argon2 import PasswordHasher
from argon2.exceptions import (
    VerifyMismatchError,
    VerificationError,
    InvalidHashError,
)
from dotenv import load_dotenv
from flask import (
    Flask,
    flash,
    redirect,
    render_template,
    request,
    session,
    url_for,
    jsonify,
)
from flask_wtf.csrf import CSRFProtect

from chart_generator import generate_analytics_charts
from chatbot_service import answer_question


# ---------------------------------------------------------
# 1. APPLICATION CONFIGURATION
# ---------------------------------------------------------

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
load_dotenv(os.path.join(BASE_DIR, ".env"))

app = Flask(__name__)

app.config["SECRET_KEY"] = os.getenv("SECRET_KEY")

if (
    not app.config["SECRET_KEY"]
    or app.config["SECRET_KEY"] == "CHANGE_THIS_TO_A_RANDOM_SECRET"
):
    raise RuntimeError(
        "Set a secure SECRET_KEY in your .env file before starting NTAIMS."
    )

app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"

csrf = CSRFProtect(app)
password_hasher = PasswordHasher()

DB_USER = os.getenv("DB_USER")
DB_PASSWORD = os.getenv("DB_PASSWORD")
DB_DSN = os.getenv("DB_DSN")

if not DB_USER or not DB_PASSWORD or not DB_DSN:
    raise RuntimeError(
        "Database configuration is missing. Check your .env file."
    )


# ---------------------------------------------------------
# 2. DATABASE CONNECTION AND QUERY FUNCTIONS
# ---------------------------------------------------------

def get_connection():
    return oracledb.connect(
        user=DB_USER,
        password=DB_PASSWORD,
        dsn=DB_DSN,
    )


def fetch_all(sql, parameters=None):
    connection = get_connection()

    try:
        cursor = connection.cursor()

        try:
            cursor.execute(sql, parameters or {})

            columns = [
                column[0].lower()
                for column in cursor.description
            ]

            return [
                dict(zip(columns, row))
                for row in cursor.fetchall()
            ]

        finally:
            cursor.close()

    finally:
        connection.close()


def fetch_one(sql, parameters=None):
    connection = get_connection()

    try:
        cursor = connection.cursor()

        try:
            cursor.execute(sql, parameters or {})
            row = cursor.fetchone()

            if row is None:
                return None

            columns = [
                column[0].lower()
                for column in cursor.description
            ]

            return dict(zip(columns, row))

        finally:
            cursor.close()

    finally:
        connection.close()


def execute_procedure(procedure_name, parameters):
    connection = get_connection()

    try:
        cursor = connection.cursor()

        try:
            cursor.callproc(procedure_name, parameters)
            connection.commit()

        finally:
            cursor.close()

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()


# ---------------------------------------------------------
# 3. ROLE-BASED ACCESS
# ---------------------------------------------------------

ROLE_PERMISSIONS = {
    "SYSTEM_ADMINISTRATOR": [
        "dashboard",
        "analytics",
        "traffic",
        "alerts",
        "manage_alerts",
        "incidents",
        "manage_incidents",
        "audit",
        "quality",
        "users",
        "rules",
        "chatbot",
    ],

    "SECURITY_ANALYST": [
        "dashboard",
        "analytics",
        "traffic",
        "alerts",
        "manage_alerts",
        "incidents",
        "manage_incidents",
        "audit",
        "quality",
        "rules",
        "chatbot",
    ],

    "AUDITOR": [
        "dashboard",
        "analytics",
        "traffic",
        "alerts",
        "incidents",
        "audit",
        "quality",
        "chatbot",
    ],
}


def login_required(function):
    @wraps(function)
    def wrapper(*args, **kwargs):

        if "user_id" not in session:

            if request.is_json:
                return jsonify({
                    "answer": (
                        "Your session has expired. "
                        "Please sign in again."
                    )
                }), 401

            flash("Please sign in to continue.", "warning")
            return redirect(url_for("login"))

        return function(*args, **kwargs)

    return wrapper


def permission_required(permission):
    def decorator(function):

        @wraps(function)
        @login_required
        def wrapper(*args, **kwargs):

            role = session.get("role_name")
            allowed = ROLE_PERMISSIONS.get(role, [])

            if permission not in allowed:

                if request.is_json:
                    return jsonify({
                        "answer": (
                            "You do not have permission "
                            "to use this feature."
                        )
                    }), 403

                flash(
                    "You do not have permission to perform this action.",
                    "danger",
                )
                return redirect(url_for("dashboard"))

            return function(*args, **kwargs)

        return wrapper

    return decorator


# ---------------------------------------------------------
# 4. TEMPLATE RENDERING
# ---------------------------------------------------------

def render_page(template_name, **data):
    return render_template(
        template_name,
        permissions=ROLE_PERMISSIONS.get(
            session.get("role_name"), []
        ),
        **data,
    )


# ---------------------------------------------------------
# 5. LOGIN AND LOGOUT
# ---------------------------------------------------------

@app.route("/")
def index():

    if session.get("user_id"):
        return redirect(url_for("dashboard"))

    return redirect(url_for("login"))


@app.route("/login", methods=["GET", "POST"])
def login():

    if request.method == "POST":

        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")

        if not username or not password:
            flash("Enter your username and password.", "warning")
            return redirect(url_for("login"))

        try:
            user = fetch_one(
                """
                SELECT USER_ID,
                       USERNAME,
                       PASSWORD_HASH,
                       ACCOUNT_STATUS
                FROM APP_USERS
                WHERE LOWER(USERNAME) = LOWER(:username)
                """,
                {"username": username},
            )

            if not user:
                flash("Invalid username or password.", "danger")
                return redirect(url_for("login"))

            if user["account_status"] != "ACTIVE":
                flash("This account is not active.", "danger")
                return redirect(url_for("login"))

            try:
                password_hasher.verify(
                    user["password_hash"],
                    password,
                )

            except (
                VerifyMismatchError,
                VerificationError,
                InvalidHashError,
            ):
                flash("Invalid username or password.", "danger")
                return redirect(url_for("login"))

            role = fetch_one(
                """
                SELECT R.ROLE_NAME
                FROM USER_ROLES UR
                JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
                WHERE UR.USER_ID = :user_id
                """,
                {"user_id": user["user_id"]},
            )

            if not role:
                flash(
                    "No role is assigned to this account.",
                    "danger",
                )
                return redirect(url_for("login"))

            if role["role_name"] not in ROLE_PERMISSIONS:
                flash(
                    "The assigned role is not supported.",
                    "danger",
                )
                return redirect(url_for("login"))

            session.clear()

            session["user_id"] = user["user_id"]
            session["username"] = user["username"]
            session["role_name"] = role["role_name"]

            flash("Welcome to NTAIMS.", "success")
            return redirect(url_for("dashboard"))

        except oracledb.Error:
            app.logger.exception("Database error during login.")
            flash(
                "Could not connect to the database.",
                "danger",
            )

        except Exception:
            app.logger.exception("Unexpected login error.")
            flash(
                "Login could not be completed.",
                "danger",
            )

    return render_page("login.html")


@app.route("/logout")
@login_required
def logout():

    session.clear()
    flash("You have signed out.", "success")

    return redirect(url_for("login"))


# ---------------------------------------------------------
# 6. DASHBOARD
# ---------------------------------------------------------

@app.route("/dashboard")
@permission_required("dashboard")
def dashboard():

    statistics = fetch_one(
        """
        SELECT
            (SELECT COUNT(*) FROM TRAFFIC_RECORDS)
                AS TRAFFIC_COUNT,
            (SELECT COUNT(*) FROM ALERTS)
                AS ALERT_COUNT,
            (SELECT COUNT(*) FROM ALERTS
             WHERE ALERT_STATUS = 'NEW')
                AS NEW_ALERT_COUNT,
            (SELECT COUNT(*) FROM INCIDENTS
             WHERE INCIDENT_STATUS <> 'CLOSED')
                AS OPEN_INCIDENT_COUNT,
            (SELECT COUNT(*) FROM IMPORT_BATCHES)
                AS BATCH_COUNT,
            (SELECT NVL(SUM(ACCEPTED_ROWS), 0)
             FROM IMPORT_BATCHES)
                AS ACCEPTED_COUNT,
            (SELECT NVL(SUM(REJECTED_ROWS), 0)
             FROM IMPORT_BATCHES)
                AS REJECTED_COUNT
        FROM DUAL
        """
    )

    recent_alerts = fetch_all(
        """
        SELECT ALERT_ID,
               TRAFFIC_ID,
               SEVERITY,
               ALERT_STATUS,
               GENERATED_AT
        FROM ALERTS
        ORDER BY GENERATED_AT DESC
        FETCH FIRST 10 ROWS ONLY
        """
    )

    return render_page(
        "dashboard.html",
        s=statistics,
        alerts=recent_alerts,
    )


# ---------------------------------------------------------
# 7. NETWORK TRAFFIC
# ---------------------------------------------------------

@app.route("/traffic")
@permission_required("traffic")
def traffic():

    records = fetch_all(
        """
        SELECT TRAFFIC_ID,
               BATCH_ID,
               DESTINATION_PORT,
               FLOW_DURATION,
               FLOW_BYTES_PER_S,
               FLOW_PACKETS_PER_S,
               ACTUAL_LABEL,
               CREATED_AT
        FROM TRAFFIC_RECORDS
        ORDER BY TRAFFIC_ID DESC
        FETCH FIRST 100 ROWS ONLY
        """
    )

    return render_page("traffic.html", records=records)


# ---------------------------------------------------------
# 8. ALERT MANAGEMENT
# ---------------------------------------------------------

@app.route("/alerts")
@permission_required("alerts")
def alerts():

    records = fetch_all(
        """
        SELECT ALERT_ID,
               TRAFFIC_ID,
               PREDICTION_ID,
               RULE_ID,
               SEVERITY,
               ALERT_STATUS,
               GENERATED_AT
        FROM ALERTS
        ORDER BY GENERATED_AT DESC
        FETCH FIRST 200 ROWS ONLY
        """
    )

    can_manage = (
        "manage_alerts"
        in ROLE_PERMISSIONS.get(session.get("role_name"), [])
    )

    return render_page(
        "alerts.html",
        records=records,
        can_manage=can_manage,
    )


@app.route("/alerts/action", methods=["POST"])
@permission_required("manage_alerts")
def alert_action():

    alert_id = request.form.get("alert_id", type=int)
    action = request.form.get("action")

    if not alert_id or action not in [
        "false_positive",
        "escalate",
    ]:
        flash("Invalid alert action.", "warning")
        return redirect(url_for("alerts"))

    procedure = {
        "false_positive": (
            "NTAIMS_ALERT_MGMT_PKG.MARK_FALSE_POSITIVE"
        ),
        "escalate": (
            "NTAIMS_ALERT_MGMT_PKG.ESCALATE_ALERT"
        ),
    }[action]

    try:
        execute_procedure(
            procedure,
            [alert_id, session["user_id"]],
        )
        flash("Alert action completed successfully.", "success")

    except oracledb.Error:
        app.logger.exception("Alert action failed.")
        flash(
            "The alert action could not be completed.",
            "danger",
        )

    return redirect(url_for("alerts"))


# ---------------------------------------------------------
# 9. INCIDENT MANAGEMENT
# ---------------------------------------------------------

@app.route("/incidents")
@permission_required("incidents")
def incidents():

    records = fetch_all(
        """
        SELECT INCIDENT_ID,
               ALERT_ID,
               ASSIGNED_USER_ID,
               INCIDENT_TITLE,
               INCIDENT_DESCRIPTION,
               INCIDENT_STATUS,
               CREATED_AT,
               CLOSED_AT
        FROM INCIDENTS
        ORDER BY CREATED_AT DESC
        FETCH FIRST 200 ROWS ONLY
        """
    )

    can_manage = (
        "manage_incidents"
        in ROLE_PERMISSIONS.get(session.get("role_name"), [])
    )

    return render_page(
        "incidents.html",
        records=records,
        can_manage=can_manage,
    )


@app.route("/incidents/close", methods=["POST"])
@permission_required("manage_incidents")
def close_incident():

    incident_id = request.form.get("incident_id", type=int)

    if not incident_id:
        flash("Invalid incident ID.", "warning")
        return redirect(url_for("incidents"))

    try:
        execute_procedure(
            "NTAIMS_INCIDENT_MGMT_PKG.CLOSE_INCIDENT",
            [incident_id, session["user_id"]],
        )
        flash("Incident closed successfully.", "success")

    except oracledb.Error:
        app.logger.exception("Incident closing failed.")
        flash(
            "The incident could not be closed.",
            "danger",
        )

    return redirect(url_for("incidents"))


# ---------------------------------------------------------
# 10. AUDIT RECORDS
# ---------------------------------------------------------

@app.route("/audit")
@permission_required("audit")
def audit():

    records = fetch_all(
        """
        SELECT AUDIT_ID,
               USER_ID,
               ACTION_TYPE,
               TABLE_NAME,
               RECORD_ID,
               OLD_VALUES,
               NEW_VALUES,
               ACTION_DATE AS CREATED_AT
        FROM AUDIT_LOGS
        ORDER BY ACTION_DATE DESC
        FETCH FIRST 200 ROWS ONLY
        """
    )

    return render_page("audit.html", records=records)


# ---------------------------------------------------------
# 11. DATA QUALITY AND IMPORTS
# ---------------------------------------------------------

@app.route("/quality")
@permission_required("quality")
def quality():

    batches = fetch_all(
        """
        SELECT BATCH_ID,
               DATASET_ID,
               BATCH_STATUS AS STATUS,
               ACCEPTED_ROWS,
               REJECTED_ROWS,
               IMPORT_DATE AS STARTED_AT,
               CAST(NULL AS DATE) AS COMPLETED_AT
        FROM IMPORT_BATCHES
        ORDER BY BATCH_ID DESC
        """
    )

    rejected = fetch_all(
        """
        SELECT STAGING_ID,
               BATCH_ID,
               ACTUAL_LABEL AS LABEL,
               REJECTION_REASON,
               STAGED_AT AS PROCESSED_AT
        FROM STAGING_TRAFFIC
        WHERE REJECTION_REASON IS NOT NULL
        ORDER BY STAGING_ID DESC
        FETCH FIRST 200 ROWS ONLY
        """
    )

    return render_page(
        "data_quality.html",
        batches=batches,
        rejected=rejected,
    )


# ---------------------------------------------------------
# 12. USER MANAGEMENT AND ACCOUNT CREATION
# ---------------------------------------------------------

@app.route("/users")
@permission_required("users")
def users():

    records = fetch_all(
        """
        SELECT U.USER_ID,
               U.USERNAME,
               U.EMAIL,
               U.ACCOUNT_STATUS,
               U.CREATED_AT,
               R.ROLE_NAME
        FROM APP_USERS U
        LEFT JOIN USER_ROLES UR ON UR.USER_ID = U.USER_ID
        LEFT JOIN ROLES R ON R.ROLE_ID = UR.ROLE_ID
        ORDER BY U.USER_ID
        """
    )

    # Only the administrator needs the list of assignable roles.
    available_roles = []

    if session.get("role_name") == "SYSTEM_ADMINISTRATOR":
        available_roles = fetch_all(
            """
            SELECT ROLE_NAME
            FROM ROLES
            ORDER BY ROLE_NAME
            """
        )

    return render_page(
        "users.html",
        records=records,
        available_roles=available_roles,
        is_administrator=(
            session.get("role_name") == "SYSTEM_ADMINISTRATOR"
        ),
    )


@app.route("/users/create", methods=["POST"])
@permission_required("users")
def create_user():

    # Additional website-side administrator check.
    if session.get("role_name") != "SYSTEM_ADMINISTRATOR":
        flash(
            "Only a system administrator can create accounts.",
            "danger",
        )
        return redirect(url_for("users"))

    username = request.form.get("username", "").strip()
    email = request.form.get("email", "").strip()
    password = request.form.get("password", "")
    confirm_password = request.form.get("confirm_password", "")
    role_name = request.form.get("role_name", "").strip().upper()

    if not username or not email or not password or not role_name:
        flash("Complete all account fields.", "warning")
        return redirect(url_for("users"))

    if password != confirm_password:
        flash("The passwords do not match.", "warning")
        return redirect(url_for("users"))

    if len(password) < 8:
        flash(
            "The password must contain at least 8 characters.",
            "warning",
        )
        return redirect(url_for("users"))

    if len(username) > 100 or len(email) > 255:
        flash("The username or email is too long.", "warning")
        return redirect(url_for("users"))

    supported_roles = {
        "SYSTEM_ADMINISTRATOR",
        "SECURITY_ANALYST",
        "AUDITOR",
    }

    if role_name not in supported_roles:
        flash("Select a valid system role.", "warning")
        return redirect(url_for("users"))

    try:
        # Hash the password before passing it to PL/SQL.
        password_hash = password_hasher.hash(password)

        connection = get_connection()

        try:
            cursor = connection.cursor()

            try:
                new_user_id = cursor.var(oracledb.NUMBER)

                cursor.callproc(
                    "NTAIMS_ACCOUNT_MGMT_PKG.CREATE_USER",
                    [
                        session["user_id"],
                        username,
                        email,
                        password_hash,
                        role_name,
                        new_user_id,
                    ],
                )

                created_user_id = new_user_id.getvalue()

                connection.commit()

            finally:
                cursor.close()

        except Exception:
            connection.rollback()
            raise

        finally:
            connection.close()

        flash(
            f"Account created successfully. New User ID: {created_user_id}",
            "success",
        )

    except oracledb.Error as error:
        app.logger.exception("Account creation failed.")

        # Show the database's application error where available.
        error_message = str(error)

        if "ORA-20034" in error_message:
            flash(
                "That username or email is already registered.",
                "danger",
            )
        else:
            flash(
                "Account creation failed. Database message: "
                + error_message[:500],
                "danger",
            )

    except Exception:
        app.logger.exception("Unexpected account creation error.")
        flash(
            "The account could not be created. Check the application log.",
            "danger",
        )

    return redirect(url_for("users"))


# ---------------------------------------------------------
# 13. DETECTION RULES
# ---------------------------------------------------------

@app.route("/rules")
@permission_required("rules")
def rules():

    records = fetch_all(
        """
        SELECT RULE_ID,
               RULE_NAME,
               DESCRIPTION,
               CONDITION_TYPE,
               THRESHOLD_VALUE,
               SEVERITY,
               IS_ACTIVE AS STATUS,
               CREATED_BY,
               CREATED_AT
        FROM DETECTION_RULES
        ORDER BY RULE_ID
        """
    )

    return render_page("rules.html", records=records)


# ---------------------------------------------------------
# 14. NETWORK ANALYTICS
# ---------------------------------------------------------

@app.route("/analytics")
@permission_required("analytics")
def analytics():

    summary = fetch_one(
        """
        SELECT
            (SELECT COUNT(*) FROM TRAFFIC_RECORDS)
                AS TOTAL_RECORDS,
            (SELECT COUNT(*) FROM TRAFFIC_RECORDS
             WHERE UPPER(TRIM(ACTUAL_LABEL)) = 'BENIGN')
                AS BENIGN_RECORDS,
            (SELECT COUNT(*) FROM TRAFFIC_RECORDS
             WHERE UPPER(TRIM(ACTUAL_LABEL)) <> 'BENIGN')
                AS MALICIOUS_RECORDS,
            (SELECT COUNT(*) FROM PREDICTIONS)
                AS TOTAL_PREDICTIONS
        FROM DUAL
        """
    )

    attack_distribution = fetch_all(
        """
        SELECT ACTUAL_LABEL,
               COUNT(*) AS RECORD_COUNT
        FROM TRAFFIC_RECORDS
        WHERE UPPER(TRIM(ACTUAL_LABEL)) <> 'BENIGN'
        GROUP BY ACTUAL_LABEL
        ORDER BY RECORD_COUNT DESC
        """
    )

    destination_ports = fetch_all(
        """
        SELECT DESTINATION_PORT,
               COUNT(*) AS RECORD_COUNT
        FROM TRAFFIC_RECORDS
        WHERE UPPER(TRIM(ACTUAL_LABEL)) <> 'BENIGN'
          AND DESTINATION_PORT IS NOT NULL
        GROUP BY DESTINATION_PORT
        ORDER BY RECORD_COUNT DESC
        FETCH FIRST 10 ROWS ONLY
        """
    )

    attack_port_distribution = fetch_all(
        """
        SELECT ACTUAL_LABEL,
               DESTINATION_PORT,
               COUNT(*) AS RECORD_COUNT
        FROM TRAFFIC_RECORDS
        WHERE UPPER(TRIM(ACTUAL_LABEL)) <> 'BENIGN'
          AND ACTUAL_LABEL IS NOT NULL
          AND DESTINATION_PORT IS NOT NULL
        GROUP BY ACTUAL_LABEL, DESTINATION_PORT
        ORDER BY RECORD_COUNT DESC
        FETCH FIRST 20 ROWS ONLY
        """
    )

    flow_characteristics = fetch_all(
        """
        SELECT ACTUAL_LABEL,
               AVG(FLOW_DURATION) AS AVG_FLOW_DURATION,
               AVG(FLOW_BYTES_PER_S) AS AVG_FLOW_BYTES_PER_S,
               AVG(FLOW_PACKETS_PER_S) AS AVG_FLOW_PACKETS_PER_S
        FROM TRAFFIC_RECORDS
        WHERE UPPER(TRIM(ACTUAL_LABEL)) <> 'BENIGN'
        GROUP BY ACTUAL_LABEL
        ORDER BY COUNT(*) DESC
        """
    )

    prediction_comparison = fetch_all(
        """
        SELECT
            CASE
                WHEN T.ACTUAL_LABEL = P.PREDICTED_LABEL
                    THEN 'Correct'
                ELSE 'Incorrect'
            END AS COMPARISON_RESULT,
            COUNT(*) AS RECORD_COUNT
        FROM TRAFFIC_RECORDS T
        JOIN PREDICTIONS P
          ON P.TRAFFIC_ID = T.TRAFFIC_ID
        GROUP BY
            CASE
                WHEN T.ACTUAL_LABEL = P.PREDICTED_LABEL
                    THEN 'Correct'
                ELSE 'Incorrect'
            END
        """
    )

    chart_directory = os.path.join(
        BASE_DIR,
        "static",
        "charts",
    )

    generate_analytics_charts(
        summary=summary,
        attack_distribution=attack_distribution,
        destination_ports=destination_ports,
        attack_port_distribution=attack_port_distribution,
        flow_characteristics=flow_characteristics,
        prediction_comparison=prediction_comparison,
        output_directory=chart_directory,
    )

    return render_page(
        "analytics.html",
        summary=summary,
    )


# ---------------------------------------------------------
# 15. NTAIMS AI ASSISTANT
# ---------------------------------------------------------

def update_chat_history(history, question, answer):

    history = history if isinstance(history, list) else []

    history.extend([
        {
            "role": "user",
            "content": question[:600],
        },
        {
            "role": "assistant",
            "content": answer[:600],
        },
    ])

    session["chat_history"] = history[-4:]
    session.modified = True


@app.route("/chatbot", methods=["GET", "POST"])
@permission_required("chatbot")
def chatbot():

    question = ""
    answer = ""

    if request.method == "POST":

        question = request.form.get("question", "").strip()

        if not question:
            answer = "Please enter a question."

        elif len(question) > 1000:
            answer = "Please keep your question under 1,000 characters."

        else:
            try:
                history = session.get("chat_history", [])

                answer = answer_question(
                    question,
                    fetch_all,
                    history,
                )

                update_chat_history(history, question, answer)

            except Exception:
                app.logger.exception(
                    "NTAIMS AI Assistant request failed."
                )
                answer = (
                    "The assistant could not complete your request. "
                    "Please try again."
                )

    return render_page(
        "chatbot.html",
        question=question,
        answer=answer,
    )


@app.route("/chatbot/message", methods=["POST"])
@permission_required("chatbot")
def chatbot_message():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify({
            "answer": "Invalid request. Please send a valid question."
        }), 400

    question = str(data.get("question", "")).strip()

    if not question:
        return jsonify({"answer": "Please enter a question."}), 400

    if len(question) > 1000:
        return jsonify({
            "answer": "Please keep your question under 1,000 characters."
        }), 400

    try:
        history = session.get("chat_history", [])

        answer = answer_question(
            question,
            fetch_all,
            history,
        )

        update_chat_history(history, question, answer)

        return jsonify({"answer": answer})

    except Exception:
        app.logger.exception("NTAIMS chatbot message failed.")

        return jsonify({
            "answer": (
                "I could not complete your request. "
                "Please try again."
            )
        }), 500


@app.route("/chatbot/clear", methods=["POST"])
@permission_required("chatbot")
def chatbot_clear():

    session.pop("chat_history", None)
    session.modified = True

    return jsonify({"message": "Conversation cleared."})


# ---------------------------------------------------------
# 16. ERROR HANDLING
# ---------------------------------------------------------

@app.errorhandler(403)
def forbidden(error):
    return "Access denied.", 403


@app.errorhandler(404)
def page_not_found(error):
    return "The requested page was not found.", 404


@app.errorhandler(500)
def internal_error(error):
    app.logger.exception("Internal application error.")
    return "An unexpected application error occurred.", 500


# ---------------------------------------------------------
# 17. START APPLICATION
# ---------------------------------------------------------

if __name__ == "__main__":
    app.run(
        host="127.0.0.1",
        port=5000,
        debug=False,
    )
