"""Read-only Phase 6 queries and thin PL/SQL procedure callers."""

from flask import request


def _int_arg(value, name):
    if value in (None, ""):
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        raise ValueError(f"{name} must be a whole number.")


def _text_arg(value, name, maximum=100):
    value = (value or "").strip()
    if len(value) > maximum:
        raise ValueError(f"{name} is too long.")
    return value


def list_alerts(user, connection):
    status = _text_arg(request.args.get("status"), "status").upper()
    if status and status not in {"OPEN", "ACKNOWLEDGED", "CLOSED"}:
        raise ValueError("Invalid alert status.")
    search = _text_arg(request.args.get("search"), "search")
    district_id = _int_arg(request.args.get("district_id"), "district_id")
    if user["role"] == "OFFICER":
        district_id = user["district_id"]
    clauses = ["1 = 1"]
    binds = {}
    if status:
        clauses.append("a.status = :status")
        binds["status"] = status
    if district_id is not None:
        clauses.append("a.district_id = :district_id")
        binds["district_id"] = district_id
    if search:
        clauses.append("(LOWER(NVL(d.district_name, 'National forecast')) LIKE :search OR LOWER(a.alert_type) LIKE :search)")
        binds["search"] = f"%{search.lower()}%"
    cursor = connection.cursor()
    cursor.execute(f"""
        SELECT a.alert_id, a.alert_type, a.district_id, d.district_name,
               a.measured_value, a.threshold_at_alert, a.created_at, a.status,
               a.forecast_id, a.survey_id
        FROM alerts a LEFT JOIN districts d ON d.district_id = a.district_id
        WHERE {' AND '.join(clauses)}
        ORDER BY a.created_at DESC, a.alert_id DESC
    """, binds)
    return [{"alert_id": r[0], "alert_type": r[1], "district_id": r[2],
             "district_name": r[3], "measured_value": float(r[4]),
             "threshold_at_alert": float(r[5]), "created_at": r[6].isoformat(),
             "status": r[7], "forecast_id": r[8], "survey_id": r[9]}
            for r in cursor.fetchall()]


def list_warnings(user, connection):
    status = _text_arg(request.args.get("status"), "status").upper()
    if status and status not in {"ACTIVE", "WITHDRAWN"}:
        raise ValueError("Invalid warning status.")
    clauses = ["1 = 1"]
    binds = {}
    if status:
        clauses.append("w.status = :status")
        binds["status"] = status
    if user["role"] == "OFFICER":
        clauses.append("a.district_id = :district_id")
        binds["district_id"] = user["district_id"]
    cursor = connection.cursor()
    cursor.execute(f"""
        SELECT w.warning_id, w.alert_id, w.message, w.status, w.issued_at,
               u.username, a.alert_type, a.district_id, d.district_name
        FROM warnings w JOIN alerts a ON a.alert_id = w.alert_id
        JOIN app_users u ON u.user_id = w.issued_by
        LEFT JOIN districts d ON d.district_id = a.district_id
        WHERE {' AND '.join(clauses)}
        ORDER BY w.issued_at DESC, w.warning_id DESC
    """, binds)
    return [{"warning_id": r[0], "alert_id": r[1], "message": r[2],
             "status": r[3], "issued_at": r[4].isoformat(), "issued_by": r[5],
             "alert_type": r[6], "district_id": r[7], "district_name": r[8]}
            for r in cursor.fetchall()]


def list_thresholds(connection):
    cursor = connection.cursor()
    cursor.execute("""
        SELECT t.threshold_name, t.threshold_value, t.updated_at, u.username
        FROM thresholds t JOIN app_users u ON u.user_id = t.updated_by
        ORDER BY t.threshold_name
    """)
    return [{"name": r[0], "value": float(r[1]), "updated_at": r[2].isoformat(), "updated_by": r[3]}
            for r in cursor.fetchall()]


def list_users(connection):
    cursor = connection.cursor()
    cursor.execute("""
        SELECT u.user_id, u.username, u.full_name, r.role_name,
               u.district_id, d.district_name, u.status, u.created_at
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
        LEFT JOIN districts d ON d.district_id = u.district_id
        ORDER BY u.username
    """)
    return [{"user_id": r[0], "username": r[1], "full_name": r[2], "role": r[3],
             "district_id": r[4], "district_name": r[5], "status": r[6], "created_at": r[7].isoformat()}
            for r in cursor.fetchall()]


def list_audit(connection):
    action = _text_arg(request.args.get("action"), "action")
    table_name = _text_arg(request.args.get("table"), "table")
    date_from = _text_arg(request.args.get("from"), "from", 10)
    date_to = _text_arg(request.args.get("to"), "to", 10)
    clauses = ["1 = 1"]
    binds = {}
    if action:
        clauses.append("LOWER(a.action) = :action")
        binds["action"] = action.lower()
    if table_name:
        clauses.append("LOWER(a.table_name) = :table_name")
        binds["table_name"] = table_name.lower()
    if date_from:
        clauses.append("a.action_date >= TO_TIMESTAMP(:date_from, 'YYYY-MM-DD')")
        binds["date_from"] = date_from
    if date_to:
        clauses.append("a.action_date < TO_TIMESTAMP(:date_to, 'YYYY-MM-DD') + INTERVAL '1' DAY")
        binds["date_to"] = date_to
    cursor = connection.cursor()
    cursor.execute(f"""
        SELECT a.audit_id, u.username, a.action, a.table_name, a.record_id,
               a.old_value, a.new_value, a.action_date
        FROM audit_log a LEFT JOIN app_users u ON u.user_id = a.user_id
        WHERE {' AND '.join(clauses)}
        ORDER BY a.action_date DESC, a.audit_id DESC
        FETCH FIRST 500 ROWS ONLY
    """, binds)
    return [{"audit_id": r[0], "username": r[1] or "SYSTEM", "action": r[2],
             "table_name": r[3], "record_id": r[4], "old_value": r[5],
             "new_value": r[6], "action_date": r[7].isoformat()}
            for r in cursor.fetchall()]


def list_loads(connection):
    cursor = connection.cursor()
    cursor.execute("""
        SELECT l.load_id, l.source_name, l.total_rows, l.loaded_rows,
               l.rejected_rows, l.flagged_rows, l.status, l.load_date,
               u.username
        FROM load_runs l JOIN app_users u ON u.user_id = l.user_id
        ORDER BY l.load_date DESC, l.load_id DESC
    """)
    loads = []
    for r in cursor.fetchall():
        cursor.execute("""
            SELECT rejection_reason, COUNT(*) FROM rejected_rows
            WHERE load_id = :load_id GROUP BY rejection_reason ORDER BY COUNT(*) DESC
        """, load_id=r[0])
        loads.append({"load_id": r[0], "source_name": r[1], "total_rows": r[2],
                      "loaded_rows": r[3], "rejected_rows": r[4], "flagged_rows": r[5],
                      "status": r[6], "load_date": r[7].isoformat(), "username": r[8],
                      "rejection_reasons": [{"reason": x[0], "count": x[1]} for x in cursor.fetchall()]})
    return loads


def call_management(connection, procedure, args):
    connection.cursor().callproc(f"pkg_rw_management.{procedure}", args)


def call_security(connection, procedure, args):
    connection.cursor().callproc(f"pkg_rw_security.{procedure}", args)
