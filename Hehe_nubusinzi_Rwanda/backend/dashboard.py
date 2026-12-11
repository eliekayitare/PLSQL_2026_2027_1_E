"""Read-only, role-scoped dashboard queries backed by Oracle views and tables."""

from contextlib import nullcontext

from flask import request

from database import main_connection


def get_dashboard(user: dict, connection=None) -> dict:
    """Return dashboard data using the authenticated user's database context."""
    is_officer = user["role"] == "OFFICER"
    scope_sql = " AND r.district_id = :district_id" if is_officer else ""
    binds = {"district_id": user["district_id"]} if is_officer else {}
    owns_connection = connection is None
    connection_scope = nullcontext(connection) if not owns_connection else main_connection()
    with connection_scope as connection:
        cursor = connection.cursor()
        if owns_connection:
            cursor.callproc("pkg_rw_security.authenticate_session", [request.cookies.get("hehe_session")])
        if is_officer:
            cursor.callproc("pkg_rw_security.check_district", [user["district_id"]])

        cursor.execute(f"""
            SELECT COUNT(*),
                   SUM(CASE WHEN r.age BETWEEN 15 AND 49 THEN 1 ELSE 0 END),
                   SUM(CASE WHEN r.age BETWEEN 15 AND 49
                             AND a.consumption_status = 'PAST_MONTH' THEN 1 ELSE 0 END)
            FROM respondents r LEFT JOIN alcohol_responses a ON a.respondent_id = r.respondent_id
            WHERE 1 = 1 {scope_sql}
        """, binds)
        total, comparable, drinkers = cursor.fetchone()

        if is_officer:
            coverage = {"districts": 1, "provinces": 1}
        else:
            cursor.execute("SELECT COUNT(*) FROM districts")
            districts = cursor.fetchone()[0]
            cursor.execute("SELECT COUNT(*) FROM provinces")
            coverage = {"districts": districts, "provinces": cursor.fetchone()[0]}

        alert_scope = " AND a.district_id = :district_id" if is_officer else ""
        alert_binds = {"district_id": user["district_id"]} if is_officer else {}
        cursor.execute(f"SELECT COUNT(*) FROM alerts a WHERE a.status = 'OPEN' {alert_scope}", alert_binds)
        open_alerts = cursor.fetchone()[0]

        forecast = None
        if not is_officer:
            cursor.execute("""
                SELECT forecast_year, model_name, predicted_value, mae, rmse
                FROM forecasts WHERE is_selected = 'Y'
                ORDER BY forecast_year DESC FETCH FIRST 1 ROW ONLY
            """)
            row = cursor.fetchone()
            if row:
                forecast = {"year": row[0], "model": row[1], "predicted_value": float(row[2]), "mae": float(row[3]), "rmse": float(row[4])}

        cursor.execute("SELECT observation_year, consumption_value FROM vw_rw_history_stats ORDER BY observation_year")
        historical = [{"year": row[0], "value": float(row[1])} for row in cursor.fetchall()]

        district_filter = "WHERE district_id = :district_id" if is_officer else ""
        cursor.execute(f"""
            SELECT district_id, district_name, sample_size, sample_percent
            FROM vw_rw_district_stats {district_filter}
            ORDER BY sample_percent DESC
        """, alert_binds)
        district_stats = [{"district_id": row[0], "district_name": row[1], "sample_size": row[2], "sample_percent": float(row[3])} for row in cursor.fetchall()]

        cursor.execute(f"""
            SELECT a.alert_id, a.alert_type, a.status, a.measured_value,
                   a.threshold_at_alert, a.created_at, d.district_name
            FROM alerts a LEFT JOIN districts d ON d.district_id = a.district_id
            WHERE 1 = 1 {alert_scope}
            ORDER BY a.created_at DESC FETCH FIRST 8 ROWS ONLY
        """, alert_binds)
        recent_alerts = [{
            "alert_id": row[0], "type": row[1], "status": row[2],
            "measured_value": float(row[3]), "threshold": float(row[4]),
            "created_at": row[5].isoformat(), "district_name": row[6],
        } for row in cursor.fetchall()]

    comparable = comparable or 0
    drinkers = drinkers or 0
    return {
        "scope": {"role": user["role"], "district_id": user["district_id"], "district_name": user["district_name"]},
        "metrics": {"respondents": total, "comparable_sample": comparable, "past_month_drinkers": drinkers,
                     "past_month_percent": round(100 * drinkers / comparable, 2) if comparable else 0, "open_alerts": open_alerts, **coverage},
        "forecast": forecast, "historical": historical, "district_stats": district_stats, "recent_alerts": recent_alerts,
    }
