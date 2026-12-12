"""Oracle dashboard analytics, chart data, reports, and findings."""

import oracledb
from flask import current_app

from backend.common.database import get_db_connection
from backend.prediction.forecasting import _build_lost_report_forecast, _read_lost_report_forecast



def _format_dashboard_datetime(value):
    if value is None:
        return "—"

    try:
        return value.strftime("%d %b %Y, %H:%M")
    except AttributeError:
        return str(value)


def _build_dashboard_bars(rows):
    max_count = max((row[1] or 0 for row in rows), default=0)
    return [
        {
            "name": name,
            "count": count or 0,
            "width": round((count or 0) * 100 / max_count) if max_count else 0,
        }
        for name, count in rows
    ]


def _capture_plsql_output(cursor, procedure_name):
    lines = []
    try:
        cursor.callproc("DBMS_OUTPUT.ENABLE", [20000])
        cursor.callproc(procedure_name)

        for _ in range(100):
            line = cursor.var(oracledb.DB_TYPE_VARCHAR, size=32767)
            status = cursor.var(oracledb.DB_TYPE_NUMBER)
            cursor.callproc("DBMS_OUTPUT.GET_LINE", [line, status])
            if int(status.getvalue() or 0) != 0:
                break
            if line.getvalue():
                lines.append(line.getvalue())
    except Exception:
        # Keep optional read-only Oracle reports from taking down the dashboard.
        return []

    return lines


def _read_plsql_lost_report_warning(cursor):
    """Capture the existing read-only PL/SQL weekly warning for the dashboard."""
    lines = _capture_plsql_output(cursor, "PR_CHECK_LOST_REPORT_WARNING")
    if not lines:
        current_app.logger.warning("The Oracle weekly lost-report warning could not be loaded.")
    return {"available": bool(lines), "lines": lines}


def _read_plsql_data_quality_report(cursor):
    """Capture the existing read-only PL/SQL data-quality checks."""
    lines = _capture_plsql_output(cursor, "PR_CLEAN_FINDBACK_DATA")
    if not lines:
        current_app.logger.warning("The Oracle data-quality report could not be loaded.")
    return {"available": bool(lines), "lines": lines}


def get_dashboard_data():
    data = {
        "available": False,
        "stats": {"lost": None, "found": None, "pending_claims": None, "returned": None},
        "categories": [],
        "found_categories": [],
        "locations": [],
        "claim_statuses": [],
        "match_statuses": [],
        "recovery": {"returned_percentage": None, "average_days": None},
        "prediction": _build_lost_report_forecast([], None),
        "plsql_warning": {"available": False, "lines": []},
        "data_quality": {"available": False, "lines": []},
        "findings": [],
        "activity": [],
        "reports": [],
        "matches": [],
        "claims": [],
    }
    connection = None

    try:
        connection = get_db_connection()

        with connection.cursor() as cursor:
            cursor.execute(
                "SELECT COUNT(*) FROM REPORTS "
                "WHERE UPPER(TRIM(REPORT_TYPE)) = 'LOST'"
            )
            data["stats"]["lost"] = cursor.fetchone()[0]

            cursor.execute(
                "SELECT COUNT(*) FROM REPORTS "
                "WHERE UPPER(TRIM(REPORT_TYPE)) = 'FOUND'"
            )
            data["stats"]["found"] = cursor.fetchone()[0]

            cursor.execute(
                "SELECT COUNT(*) FROM CLAIMS "
                "WHERE UPPER(TRIM(CLAIM_STATUS)) = 'PENDING'"
            )
            data["stats"]["pending_claims"] = cursor.fetchone()[0]

            cursor.execute(
                """
                SELECT COUNT(DISTINCT C.FOUND_REPORT_ID)
                FROM CLAIMS C
                JOIN HANDOVERS H ON H.CLAIM_ID = C.CLAIM_ID
                """
            )
            data["stats"]["returned"] = cursor.fetchone()[0]

            cursor.execute(
                """
                SELECT CATEGORY_NAME, LOST_REPORT_COUNT
                FROM VW_AI_LOST_BY_CATEGORY
                ORDER BY LOST_REPORT_COUNT DESC NULLS LAST, CATEGORY_NAME
                """
            )
            category_rows = cursor.fetchmany(10)
            data["categories"] = _build_dashboard_bars(category_rows)

            cursor.execute(
                """
                SELECT LOCATION_NAME, LOST_REPORT_COUNT
                FROM VW_AI_LOST_BY_LOCATION
                ORDER BY LOST_REPORT_COUNT DESC NULLS LAST, LOCATION_NAME
                """
            )
            lost_location_rows = cursor.fetchmany(8)
            data["locations"] = _build_dashboard_bars(lost_location_rows)

            cursor.execute(
                """
                SELECT C.CATEGORY_NAME, COUNT(*) AS FOUND_REPORT_COUNT
                FROM REPORTS R
                JOIN ITEMS I ON I.ITEM_ID = R.ITEM_ID
                JOIN CATEGORIES C ON C.CATEGORY_ID = I.CATEGORY_ID
                WHERE UPPER(TRIM(R.REPORT_TYPE)) = 'FOUND'
                GROUP BY C.CATEGORY_NAME
                ORDER BY FOUND_REPORT_COUNT DESC, C.CATEGORY_NAME
                """
            )
            found_category_rows = cursor.fetchmany(8)
            data["found_categories"] = _build_dashboard_bars(found_category_rows)

            cursor.execute(
                """
                SELECT CLAIM_STATUS, CLAIM_COUNT
                FROM VW_AI_CLAIM_STATUS
                ORDER BY CLAIM_COUNT DESC NULLS LAST, CLAIM_STATUS
                """
            )
            claim_status_rows = cursor.fetchall()
            data["claim_statuses"] = _build_dashboard_bars(claim_status_rows)

            cursor.execute(
                """
                SELECT MATCH_STATUS, MATCH_COUNT
                FROM VW_AI_MATCH_STATUS
                ORDER BY MATCH_COUNT DESC NULLS LAST, MATCH_STATUS
                """
            )
            match_status_rows = cursor.fetchall()
            data["match_statuses"] = _build_dashboard_bars(match_status_rows)

            cursor.execute(
                """
                SELECT RETURNED_PERCENTAGE, AVG_RECOVERY_DAYS
                FROM VW_AI_RECOVERY_STATS
                """
            )
            recovery_row = cursor.fetchone()
            if recovery_row is not None:
                data["recovery"]["returned_percentage"] = (
                    f"{float(recovery_row[0]):.2f}"
                    if recovery_row[0] is not None
                    else None
                )
                data["recovery"]["average_days"] = (
                    f"{float(recovery_row[1]):.1f}"
                    if recovery_row[1] is not None
                    else None
                )

            data["prediction"] = _read_lost_report_forecast(cursor)
            data["plsql_warning"] = _read_plsql_lost_report_warning(cursor)
            data["data_quality"] = _read_plsql_data_quality_report(cursor)

            if data["categories"] or lost_location_rows or found_category_rows:
                findings_parts = []
                if data["categories"]:
                    top_lost_categories = ", ".join(
                        f"{row['name']} ({row['count']})"
                        for row in data["categories"][:3]
                    )
                    findings_parts.append(
                        f"Most frequent lost categories: {top_lost_categories}."
                    )
                if found_category_rows:
                    top_found_categories = ", ".join(
                        f"{row['name']} ({row['count']})"
                        for row in data["found_categories"][:3]
                    )
                    findings_parts.append(
                        f"Most frequent found categories: {top_found_categories}."
                    )
                if lost_location_rows:
                    top_lost_locations = ", ".join(
                        f"{row['name']} ({row['count']})"
                        for row in data["locations"][:3]
                    )
                    findings_parts.append(
                        f"Lost reports by leading location: {top_lost_locations}."
                    )
                data["findings"].append({
                    "title": "Reports cluster by category and location",
                    "text": " ".join(findings_parts),
                })

            if claim_status_rows or match_status_rows:
                status_parts = []
                if claim_status_rows:
                    status_parts.append(
                        "Claim statuses: "
                        + ", ".join(
                            f"{status} {count or 0}"
                            for status, count in claim_status_rows
                        )
                    )
                if match_status_rows:
                    status_parts.append(
                        "Match statuses: "
                        + ", ".join(
                            f"{status} {count or 0}"
                            for status, count in match_status_rows
                        )
                    )
                data["findings"].append({
                    "title": "Claim and match queues need timely review",
                    "text": ". ".join(status_parts) + ".",
                })

            if recovery_row is not None:
                returned_percentage, average_recovery_days = recovery_row
                if returned_percentage is not None or average_recovery_days is not None:
                    recovery_parts = []
                    if returned_percentage is not None:
                        recovery_parts.append(
                            f"{float(returned_percentage):.2f}% of reports have been returned"
                        )
                    if average_recovery_days is not None:
                        recovery_parts.append(
                            f"average recovery time is {float(average_recovery_days):.1f} days"
                        )
                    data["findings"].append({
                        "title": "Recovery outcomes provide a baseline",
                        "text": "; ".join(recovery_parts) + ".",
                    })

            prediction = data["prediction"]
            if prediction["available"]:
                next_forecast = prediction["forecasts"][0]
                warning_text = prediction["warning"] or (
                    f"The selected method, {prediction['selected_method']}, forecasts "
                    f"{next_forecast['count']} lost reports for {next_forecast['month']}."
                )
                data["findings"].append({
                    "title": "Lost-report volume forecast",
                    "text": (
                        f"{warning_text} Test-set MAE over {prediction['test_months']} months: "
                        + "; ".join(
                            f"{method['name']} {method['mae']} reports"
                            for method in prediction["methods"]
                        )
                        + "."
                    ),
                })

            cursor.execute(
                """
                SELECT ACTION_TYPE, TABLE_NAME, RECORD_ID, OLD_STATUS,
                       NEW_STATUS, ACTION_TIMESTAMP
                FROM AUDIT_LOGS
                ORDER BY ACTION_TIMESTAMP DESC
                """
            )
            data["activity"] = [
                {
                    "action": row[0],
                    "table": row[1],
                    "record_id": row[2],
                    "old_status": row[3],
                    "new_status": row[4],
                    "at": _format_dashboard_datetime(row[5]),
                }
                for row in cursor.fetchmany(8)
            ]

            cursor.execute(
                """
                SELECT R.REPORT_ID, R.REPORT_TYPE, R.REPORT_STATUS,
                       R.REPORTED_AT, I.ITEM_NAME, C.CATEGORY_NAME,
                       L.LOCATION_NAME, L.DISTRICT
                FROM REPORTS R
                JOIN ITEMS I ON I.ITEM_ID = R.ITEM_ID
                LEFT JOIN CATEGORIES C ON C.CATEGORY_ID = I.CATEGORY_ID
                LEFT JOIN LOCATIONS L ON L.LOCATION_ID = R.LOCATION_ID
                ORDER BY R.REPORTED_AT DESC
                """
            )
            data["reports"] = [
                {
                    "id": row[0],
                    "type": str(row[1]).title(),
                    "status": str(row[2]).title(),
                    "reported_at": _format_dashboard_datetime(row[3]),
                    "item": row[4],
                    "category": row[5] or "Uncategorized",
                    "location": row[6] or "Unknown location",
                    "district": row[7],
                }
                for row in cursor.fetchmany(10)
            ]

            cursor.execute(
                """
                SELECT M.MATCH_ID, M.MATCH_STATUS, M.MATCH_SCORE, M.CREATED_AT,
                       LOST_ITEM.ITEM_NAME, FOUND_ITEM.ITEM_NAME
                FROM MATCHES M
                JOIN REPORTS LOST_REPORT
                  ON LOST_REPORT.REPORT_ID = M.LOST_REPORT_ID
                JOIN ITEMS LOST_ITEM ON LOST_ITEM.ITEM_ID = LOST_REPORT.ITEM_ID
                JOIN REPORTS FOUND_REPORT
                  ON FOUND_REPORT.REPORT_ID = M.FOUND_REPORT_ID
                JOIN ITEMS FOUND_ITEM ON FOUND_ITEM.ITEM_ID = FOUND_REPORT.ITEM_ID
                ORDER BY M.CREATED_AT DESC
                """
            )
            data["matches"] = [
                {
                    "id": row[0],
                    "status": str(row[1]).title(),
                    "score": row[2],
                    "created_at": _format_dashboard_datetime(row[3]),
                    "lost_item": row[4],
                    "found_item": row[5],
                }
                for row in cursor.fetchmany(8)
            ]

            cursor.execute(
                """
                SELECT C.CLAIM_ID, I.ITEM_NAME, C.CLAIM_STATUS, C.CREATED_AT,
                       H.HANDOVER_DATE
                FROM CLAIMS C
                JOIN REPORTS R ON R.REPORT_ID = C.FOUND_REPORT_ID
                JOIN ITEMS I ON I.ITEM_ID = R.ITEM_ID
                LEFT JOIN (
                    SELECT CLAIM_ID, MAX(HANDOVER_DATE) AS HANDOVER_DATE
                    FROM HANDOVERS
                    GROUP BY CLAIM_ID
                ) H ON H.CLAIM_ID = C.CLAIM_ID
                ORDER BY C.CREATED_AT DESC
                """
            )
            data["claims"] = [
                {
                    "id": row[0],
                    "item": row[1],
                    "status": str(row[2]).title(),
                    "created_at": _format_dashboard_datetime(row[3]),
                    "handover_at": _format_dashboard_datetime(row[4])
                    if row[4] is not None
                    else None,
                }
                for row in cursor.fetchmany(8)
            ]

        data["available"] = True

    except Exception:
        # Keep database errors and connection details out of the dashboard.
        current_app.logger.error("Dashboard data could not be loaded from Oracle.")

    finally:
        if connection is not None:
            connection.close()

    return data
