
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
    render_template_string,
    request,
    session,
    url_for,
)
from flask_wtf.csrf import CSRFProtect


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
    """Create a connection to the NTAIMS Oracle database."""
    return oracledb.connect(
        user=DB_USER,
        password=DB_PASSWORD,
        dsn=DB_DSN,
    )


def fetch_all(sql, parameters=None):
    """Execute a SELECT statement and return dictionary rows."""
    connection = get_connection()

    try:
        cursor = connection.cursor()
        cursor.execute(sql, parameters or {})

        columns = [column[0].lower() for column in cursor.description]
        rows = [
            dict(zip(columns, row))
            for row in cursor.fetchall()
        ]

        cursor.close()
        return rows

    finally:
        connection.close()


def fetch_one(sql, parameters=None):
    """Execute a SELECT statement and return one dictionary row."""
    connection = get_connection()

    try:
        cursor = connection.cursor()
        cursor.execute(sql, parameters or {})

        row = cursor.fetchone()

        if row is None:
            return None

        columns = [column[0].lower() for column in cursor.description]
        return dict(zip(columns, row))

    finally:
        connection.close()


def execute_procedure(procedure_name, parameters):
    """Execute an existing NTAIMS PL/SQL procedure."""
    connection = get_connection()

    try:
        cursor = connection.cursor()
        cursor.callproc(procedure_name, parameters)
        connection.commit()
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
        "traffic",
        "alerts",
        "manage_alerts",
        "incidents",
        "manage_incidents",
        "audit",
        "quality",
        "users",
        "rules",
    ],

    "SECURITY_ANALYST": [
        "dashboard",
        "traffic",
        "alerts",
        "manage_alerts",
        "incidents",
        "manage_incidents",
        "audit",
        "quality",
        "rules",
    ],

    "AUDITOR": [
        "dashboard",
        "traffic",
        "alerts",
        "incidents",
        "audit",
        "quality",
    ],
}


def login_required(function):
    @wraps(function)
    def wrapper(*args, **kwargs):
        if "user_id" not in session:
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
                flash(
                    "You do not have permission to perform this action.",
                    "danger",
                )
                return redirect(url_for("dashboard"))

            return function(*args, **kwargs)

        return wrapper

    return decorator


# ---------------------------------------------------------
# 4. SHARED WEBSITE LAYOUT
# ---------------------------------------------------------

BASE_TEMPLATE = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ title }} | NTAIMS</title>

    <style>
        * {
            box-sizing: border-box;
        }

        body {
            margin: 0;
            font-family: Arial, sans-serif;
            background: #f3f6fa;
            color: #253247;
        }

        header {
            background: #14243a;
            color: white;
            padding: 18px 28px;
            display: flex;
            justify-content: space-between;
            align-items: center;
            flex-wrap: wrap;
            gap: 12px;
        }

        header h2 {
            margin: 0;
            font-size: 21px;
        }

        header small {
            color: #cbd5e1;
        }

        /* Logged-in user information and logout button */
        .header-user {
            display: flex;
            align-items: center;
            gap: 16px;
        }

        .user-details {
            text-align: right;
            line-height: 1.5;
        }

        .logout-button {
            display: inline-block;
            background: #b42318;
            color: white;
            text-decoration: none;
            padding: 9px 14px;
            border-radius: 6px;
            font-size: 14px;
            white-space: nowrap;
        }

        .logout-button:hover {
            background: #8f1d15;
        }

        nav {
            background: #203650;
            padding: 12px 24px;
            display: flex;
            flex-wrap: wrap;
            gap: 15px;
        }

        nav a {
            color: white;
            text-decoration: none;
            font-size: 14px;
        }

        nav a:hover {
            color: #77d4ff;
        }

        main {
            max-width: 1250px;
            margin: 28px auto;
            padding: 0 20px;
        }

        h1 {
            margin-top: 0;
            color: #14243a;
        }

        .subtitle {
            color: #64748b;
            margin-bottom: 24px;
        }

        .cards {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(190px, 1fr));
            gap: 16px;
            margin-bottom: 24px;
        }

        .card {
            background: white;
            padding: 22px;
            border-radius: 10px;
            box-shadow: 0 2px 8px rgba(0,0,0,.05);
        }

        .card h3 {
            color: #64748b;
            font-size: 14px;
            margin: 0 0 12px;
        }

        .metric {
            font-size: 27px;
            font-weight: bold;
            color: #14243a;
        }

        .panel {
            background: white;
            padding: 22px;
            border-radius: 10px;
            margin-bottom: 20px;
            overflow-x: auto;
        }

        table {
            width: 100%;
            border-collapse: collapse;
            font-size: 14px;
        }

        th, td {
            padding: 12px;
            border-bottom: 1px solid #e5eaf0;
            text-align: left;
        }

        th {
            background: #f1f5f9;
            color: #334155;
        }

        input, select, textarea {
            width: 100%;
            padding: 11px;
            margin: 7px 0 15px;
            border: 1px solid #cbd5e1;
            border-radius: 6px;
        }

        button, .button {
            display: inline-block;
            background: #1769aa;
            color: white;
            border: none;
            padding: 10px 15px;
            border-radius: 6px;
            cursor: pointer;
            text-decoration: none;
        }

        button:hover, .button:hover {
            background: #125486;
        }

        .danger-button {
            background: #b42318;
        }

        .alert {
            padding: 13px;
            border-radius: 6px;
            margin-bottom: 15px;
            background: #e8eef7;
        }

        .alert.success {
            background: #dcfce7;
            color: #166534;
        }

        .alert.danger {
            background: #fee2e2;
            color: #991b1b;
        }

        .alert.warning {
            background: #fef3c7;
            color: #92400e;
        }

        .login-box {
            max-width: 430px;
            margin: 70px auto;
        }

        .muted {
            color: #64748b;
        }

        footer {
            text-align: center;
            padding: 25px;
            color: #64748b;
        }

        @media(max-width: 600px) {
            header {
                padding: 16px;
            }

            .header-user {
                width: 100%;
                justify-content: flex-end;
            }

            nav {
                padding: 12px;
            }

            main {
                padding: 0 12px;
            }
        }
    </style>
</head>

<body>

<header>
    <div>
        <h2>NTAIMS</h2>
        <small>Network Threat Analysis and Incident Management System</small>
    </div>

    {% if session.get("username") %}
    <div class="header-user">
        <div class="user-details">
            <strong>{{ session.get("username") }}</strong><br>
            <small>{{ session.get("role_name") }}</small>
        </div>

        <a class="logout-button" href="{{ url_for('logout') }}">
            Logout
        </a>
    </div>
    {% endif %}
</header>

{% if session.get("user_id") %}
<nav>
    {% if "dashboard" in permissions %}
        <a href="{{ url_for('dashboard') }}">Dashboard</a>
    {% endif %}

    {% if "traffic" in permissions %}
        <a href="{{ url_for('traffic') }}">Traffic</a>
    {% endif %}

    {% if "alerts" in permissions %}
        <a href="{{ url_for('alerts') }}">Alerts</a>
    {% endif %}

    {% if "incidents" in permissions %}
        <a href="{{ url_for('incidents') }}">Incidents</a>
    {% endif %}

    {% if "audit" in permissions %}
        <a href="{{ url_for('audit') }}">Audit</a>
    {% endif %}

    {% if "quality" in permissions %}
        <a href="{{ url_for('quality') }}">Data Quality</a>
    {% endif %}

    {% if "users" in permissions %}
        <a href="{{ url_for('users') }}">Users</a>
    {% endif %}

    {% if "rules" in permissions %}
        <a href="{{ url_for('rules') }}">Detection Rules</a>
    {% endif %}
</nav>
{% endif %}

<main>

{% with messages = get_flashed_messages(with_categories=true) %}
    {% for category, message in messages %}
        <div class="alert {{ category }}">{{ message }}</div>
    {% endfor %}
{% endwith %}

{{ content | safe }}

</main>

<footer>
    NTAIMS | Oracle Database and PL/SQL
</footer>

</body>
</html>
"""


def render_page(title, template, **data):
    content = render_template_string(
        template,
        **data,
    )

    return render_template_string(
        BASE_TEMPLATE,
        title=title,
        content=content,
        permissions=ROLE_PERMISSIONS.get(
            session.get("role_name"), []
        ),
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
                flash("No role is assigned to this account.", "danger")
                return redirect(url_for("login"))

            if role["role_name"] not in ROLE_PERMISSIONS:
                flash("The assigned role is not supported.", "danger")
                return redirect(url_for("login"))

            session.clear()
            session["user_id"] = user["user_id"]
            session["username"] = user["username"]
            session["role_name"] = role["role_name"]

            flash("Welcome to NTAIMS.", "success")
            return redirect(url_for("dashboard"))

        except oracledb.Error:
            app.logger.exception("Database error during login.")
            flash("Could not connect to the database.", "danger")

        except Exception:
            app.logger.exception("Unexpected login error.")
            flash("Login could not be completed.", "danger")

    template = """
    <div class="login-box panel">
        <h1>Sign in</h1>
        <p class="subtitle">Access the NTAIMS security dashboard.</p>

        <form method="POST">
            <input type="hidden" name="csrf_token"
                   value="{{ csrf_token() }}">

            <label>Username</label>
            <input type="text" name="username"
                   autocomplete="username" required>

            <label>Password</label>
            <input type="password" name="password"
                   autocomplete="current-password" required>

            <button type="submit">Sign in</button>
        </form>
    </div>
    """

    return render_page("Login", template)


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

            (SELECT COUNT(*)
             FROM ALERTS
             WHERE ALERT_STATUS = 'NEW')
                AS NEW_ALERT_COUNT,

            (SELECT COUNT(*)
             FROM INCIDENTS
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

    template = """
    <h1>Security Dashboard</h1>
    <p class="subtitle">
        Overview of network traffic, threats and security incidents.
    </p>

    <div class="cards">
        <div class="card">
            <h3>Traffic Records</h3>
            <div class="metric">{{ s.traffic_count }}</div>
        </div>

        <div class="card">
            <h3>Total Alerts</h3>
            <div class="metric">{{ s.alert_count }}</div>
        </div>

        <div class="card">
            <h3>New Alerts</h3>
            <div class="metric">{{ s.new_alert_count }}</div>
        </div>

        <div class="card">
            <h3>Open Incidents</h3>
            <div class="metric">{{ s.open_incident_count }}</div>
        </div>

        <div class="card">
            <h3>Import Batches</h3>
            <div class="metric">{{ s.batch_count }}</div>
        </div>

        <div class="card">
            <h3>Accepted Rows</h3>
            <div class="metric">{{ s.accepted_count }}</div>
        </div>

        <div class="card">
            <h3>Rejected Rows</h3>
            <div class="metric">{{ s.rejected_count }}</div>
        </div>
    </div>

    <div class="panel">
        <h2>Recent Alerts</h2>

        <table>
            <tr>
                <th>Alert ID</th>
                <th>Traffic ID</th>
                <th>Severity</th>
                <th>Status</th>
                <th>Generated</th>
            </tr>

            {% for a in alerts %}
            <tr>
                <td>{{ a.alert_id }}</td>
                <td>{{ a.traffic_id }}</td>
                <td>{{ a.severity }}</td>
                <td>{{ a.alert_status }}</td>
                <td>{{ a.generated_at }}</td>
            </tr>
            {% else %}
            <tr><td colspan="5">No alerts found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    return render_page(
        "Dashboard",
        template,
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

    template = """
    <h1>Network Traffic</h1>
    <p class="subtitle">
        Recently stored network traffic records.
    </p>

    <div class="panel">
        <table>
            <tr>
                <th>Traffic ID</th>
                <th>Batch</th>
                <th>Destination Port</th>
                <th>Duration</th>
                <th>Bytes/s</th>
                <th>Packets/s</th>
                <th>Actual Label</th>
                <th>Created</th>
            </tr>

            {% for r in records %}
            <tr>
                <td>{{ r.traffic_id }}</td>
                <td>{{ r.batch_id }}</td>
                <td>{{ r.destination_port }}</td>
                <td>{{ r.flow_duration }}</td>
                <td>{{ r.flow_bytes_per_s }}</td>
                <td>{{ r.flow_packets_per_s }}</td>
                <td>{{ r.actual_label }}</td>
                <td>{{ r.created_at }}</td>
            </tr>
            {% else %}
            <tr><td colspan="8">No traffic records found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    return render_page("Traffic", template, records=records)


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

    template = """
    <h1>Security Alerts</h1>
    <p class="subtitle">Review detected security alerts.</p>

    <div class="panel">
        <table>
            <tr>
                <th>Alert ID</th>
                <th>Traffic ID</th>
                <th>Prediction ID</th>
                <th>Rule ID</th>
                <th>Severity</th>
                <th>Status</th>
                <th>Generated</th>
                {% if can_manage %}
                <th>Actions</th>
                {% endif %}
            </tr>

            {% for a in records %}
            <tr>
                <td>{{ a.alert_id }}</td>
                <td>{{ a.traffic_id }}</td>
                <td>{{ a.prediction_id }}</td>
                <td>{{ a.rule_id }}</td>
                <td>{{ a.severity }}</td>
                <td>{{ a.alert_status }}</td>
                <td>{{ a.generated_at }}</td>

                {% if can_manage %}
                <td>
                    <form method="POST"
                          action="{{ url_for('alert_action') }}">
                        <input type="hidden" name="csrf_token"
                               value="{{ csrf_token() }}">
                        <input type="hidden" name="alert_id"
                               value="{{ a.alert_id }}">

                        <button name="action"
                                value="false_positive">
                            False Positive
                        </button>

                        <button name="action"
                                value="escalate">
                            Escalate
                        </button>
                    </form>
                </td>
                {% endif %}
            </tr>
            {% else %}
            <tr><td colspan="8">No alerts found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    can_manage = (
        "manage_alerts"
        in ROLE_PERMISSIONS.get(session.get("role_name"), [])
    )

    return render_page(
        "Alerts",
        template,
        records=records,
        can_manage=can_manage,
    )


@app.route("/alerts/action", methods=["POST"])
@permission_required("manage_alerts")
def alert_action():

    alert_id = request.form.get("alert_id", type=int)
    action = request.form.get("action")

    if not alert_id or action not in ["false_positive", "escalate"]:
        flash("Invalid alert action.", "warning")
        return redirect(url_for("alerts"))

    procedure = {
        "false_positive": "NTAIMS_ALERT_MGMT_PKG.MARK_FALSE_POSITIVE",
        "escalate": "NTAIMS_ALERT_MGMT_PKG.ESCALATE_ALERT",
    }[action]

    try:
        execute_procedure(
            procedure,
            [alert_id, session["user_id"]],
        )

        flash("Alert action completed successfully.", "success")

    except oracledb.Error:
        app.logger.exception("Alert action failed.")
        flash("The alert action could not be completed.", "danger")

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

    template = """
    <h1>Security Incidents</h1>
    <p class="subtitle">
        Track incidents created from security alerts.
    </p>

    <div class="panel">
        <table>
            <tr>
                <th>Incident ID</th>
                <th>Alert ID</th>
                <th>Assigned User</th>
                <th>Title</th>
                <th>Description</th>
                <th>Status</th>
                <th>Created</th>
                <th>Closed</th>
                {% if can_manage %}<th>Action</th>{% endif %}
            </tr>

            {% for i in records %}
            <tr>
                <td>{{ i.incident_id }}</td>
                <td>{{ i.alert_id }}</td>
                <td>{{ i.assigned_user_id }}</td>
                <td>{{ i.incident_title }}</td>
                <td>{{ i.incident_description }}</td>
                <td>{{ i.incident_status }}</td>
                <td>{{ i.created_at }}</td>
                <td>{{ i.closed_at }}</td>

                {% if can_manage %}
                <td>
                    {% if i.incident_status != 'CLOSED' %}
                    <form method="POST"
                          action="{{ url_for('close_incident') }}">
                        <input type="hidden" name="csrf_token"
                               value="{{ csrf_token() }}">
                        <input type="hidden" name="incident_id"
                               value="{{ i.incident_id }}">
                        <button type="submit">Close</button>
                    </form>
                    {% else %}
                    Closed
                    {% endif %}
                </td>
                {% endif %}
            </tr>
            {% else %}
            <tr><td colspan="9">No incidents found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    can_manage = (
        "manage_incidents"
        in ROLE_PERMISSIONS.get(session.get("role_name"), [])
    )

    return render_page(
        "Incidents",
        template,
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
        flash("The incident could not be closed.", "danger")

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
               ACTION_DATE
        FROM AUDIT_LOGS
        ORDER BY ACTION_DATE DESC
        FETCH FIRST 200 ROWS ONLY
        """
    )

    template = """
    <h1>Audit Records</h1>
    <p class="subtitle">
        Review recorded database actions.
    </p>

    <div class="panel">
        <table>
            <tr>
                <th>Audit ID</th>
                <th>User ID</th>
                <th>Action</th>
                <th>Table</th>
                <th>Record ID</th>
                <th>Old Values</th>
                <th>New Values</th>
                <th>Date</th>
            </tr>

            {% for a in records %}
            <tr>
                <td>{{ a.audit_id }}</td>
                <td>{{ a.user_id }}</td>
                <td>{{ a.action_type }}</td>
                <td>{{ a.table_name }}</td>
                <td>{{ a.record_id }}</td>
                <td>{{ a.old_values }}</td>
                <td>{{ a.new_values }}</td>
                <td>{{ a.action_date }}</td>
            </tr>
            {% else %}
            <tr><td colspan="8">No audit records found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    return render_page("Audit", template, records=records)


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
               FILE_NAME,
               IMPORT_DATE,
               TOTAL_ROWS,
               ACCEPTED_ROWS,
               REJECTED_ROWS,
               BATCH_STATUS
        FROM IMPORT_BATCHES
        ORDER BY BATCH_ID DESC
        """
    )

    rejected = fetch_all(
        """
        SELECT STAGING_ID,
               BATCH_ID,
               SOURCE_ROW_NUMBER,
               ACTUAL_LABEL,
               PROCESSING_STATUS,
               REJECTION_REASON,
               STAGED_AT
        FROM STAGING_TRAFFIC
        WHERE REJECTION_REASON IS NOT NULL
        ORDER BY STAGING_ID DESC
        FETCH FIRST 200 ROWS ONLY
        """
    )

    template = """
    <h1>Data Quality and Imports</h1>
    <p class="subtitle">
        Review import batches and retained rejected records.
    </p>

    <div class="panel">
        <h2>Import Batches</h2>

        <table>
            <tr>
                <th>Batch ID</th>
                <th>Dataset</th>
                <th>File</th>
                <th>Import Date</th>
                <th>Total</th>
                <th>Accepted</th>
                <th>Rejected</th>
                <th>Status</th>
            </tr>

            {% for b in batches %}
            <tr>
                <td>{{ b.batch_id }}</td>
                <td>{{ b.dataset_id }}</td>
                <td>{{ b.file_name }}</td>
                <td>{{ b.import_date }}</td>
                <td>{{ b.total_rows }}</td>
                <td>{{ b.accepted_rows }}</td>
                <td>{{ b.rejected_rows }}</td>
                <td>{{ b.batch_status }}</td>
            </tr>
            {% else %}
            <tr><td colspan="8">No import batches found.</td></tr>
            {% endfor %}
        </table>
    </div>

    <div class="panel">
        <h2>Rejected Staging Records</h2>

        <table>
            <tr>
                <th>Staging ID</th>
                <th>Batch ID</th>
                <th>Source Row</th>
                <th>Actual Label</th>
                <th>Status</th>
                <th>Rejection Reason</th>
                <th>Staged At</th>
            </tr>

            {% for r in rejected %}
            <tr>
                <td>{{ r.staging_id }}</td>
                <td>{{ r.batch_id }}</td>
                <td>{{ r.source_row_number }}</td>
                <td>{{ r.actual_label }}</td>
                <td>{{ r.processing_status }}</td>
                <td>{{ r.rejection_reason }}</td>
                <td>{{ r.staged_at }}</td>
            </tr>
            {% else %}
            <tr><td colspan="7">No rejected records found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    return render_page(
        "Data Quality",
        template,
        batches=batches,
        rejected=rejected,
    )


# ---------------------------------------------------------
# 12. USER MANAGEMENT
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

    template = """
    <h1>User Accounts</h1>
    <p class="subtitle">
        View NTAIMS accounts and their assigned roles.
    </p>

    <div class="panel">
        <table>
            <tr>
                <th>User ID</th>
                <th>Username</th>
                <th>Email</th>
                <th>Status</th>
                <th>Role</th>
                <th>Created</th>
            </tr>

            {% for u in records %}
            <tr>
                <td>{{ u.user_id }}</td>
                <td>{{ u.username }}</td>
                <td>{{ u.email }}</td>
                <td>{{ u.account_status }}</td>
                <td>{{ u.role_name }}</td>
                <td>{{ u.created_at }}</td>
            </tr>
            {% else %}
            <tr><td colspan="6">No user accounts found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    return render_page("Users", template, records=records)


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
               IS_ACTIVE,
               CREATED_BY,
               CREATED_AT
        FROM DETECTION_RULES
        ORDER BY RULE_ID
        """
    )

    template = """
    <h1>Detection Rules</h1>
    <p class="subtitle">
        Review configured network threat detection rules.
    </p>

    <div class="panel">
        <table>
            <tr>
                <th>Rule ID</th>
                <th>Name</th>
                <th>Description</th>
                <th>Condition</th>
                <th>Threshold</th>
                <th>Severity</th>
                <th>Active</th>
                <th>Created By</th>
                <th>Created At</th>
            </tr>

            {% for r in records %}
            <tr>
                <td>{{ r.rule_id }}</td>
                <td>{{ r.rule_name }}</td>
                <td>{{ r.description }}</td>
                <td>{{ r.condition_type }}</td>
                <td>{{ r.threshold_value }}</td>
                <td>{{ r.severity }}</td>
                <td>{{ r.is_active }}</td>
                <td>{{ r.created_by }}</td>
                <td>{{ r.created_at }}</td>
            </tr>
            {% else %}
            <tr><td colspan="9">No detection rules found.</td></tr>
            {% endfor %}
        </table>
    </div>
    """

    return render_page("Detection Rules", template, records=records)


# ---------------------------------------------------------
# 14. ERROR HANDLING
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
# 15. START APPLICATION
# ---------------------------------------------------------

if __name__ == "__main__":
    app.run(
        host="127.0.0.1",
        port=5000,
        debug=False,
    )
