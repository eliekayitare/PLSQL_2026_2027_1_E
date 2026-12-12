"""Lost and found report submission route and form data."""

from datetime import datetime
from hmac import compare_digest
import re
import secrets

import oracledb
from flask import Blueprint, abort, current_app, flash, redirect, render_template, request, session, url_for

from backend.common.database import get_db_connection, login_required

bp = Blueprint("reports", __name__)


def get_report_form_options():
    connection = get_db_connection()

    try:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                SELECT CATEGORY_ID, CATEGORY_NAME
                FROM CATEGORIES
                WHERE ACTIVE_FLAG = 'Y'
                ORDER BY CATEGORY_NAME
                """
            )
            categories = [
                {"id": row[0], "name": row[1]}
                for row in cursor.fetchall()
            ]

            cursor.execute(
                """
                SELECT LOCATION_ID, LOCATION_NAME, DISTRICT, SECTOR
                FROM LOCATIONS
                ORDER BY LOCATION_NAME
                """
            )
            locations = [
                {
                    "id": row[0],
                    "name": row[1],
                    "district": row[2],
                    "sector": row[3],
                }
                for row in cursor.fetchall()
            ]

        return categories, locations

    finally:
        connection.close()


@bp.route("/reports/new", methods=["GET", "POST"])
@login_required
def new_report():
    if "logout_csrf_token" not in session:
        session["logout_csrf_token"] = secrets.token_urlsafe(32)

    if "report_csrf_token" not in session:
        session["report_csrf_token"] = secrets.token_urlsafe(32)

    options_available = True
    try:
        categories, locations = get_report_form_options()
    except Exception:
        options_available = False
        current_app.logger.error("Report form options could not be loaded from Oracle.")
        categories, locations = [], []
        if request.method == "POST":
            flash("The report form could not reach Oracle. No report was saved.", "error")

    if request.method == "POST" and not options_available:
        return redirect(url_for("reports.new_report"))

    if request.method == "POST":
        form_token = request.form.get("csrf_token", "")
        session_token = session.get("report_csrf_token", "")

        if not form_token or not session_token or not compare_digest(
            form_token,
            session_token,
        ):
            abort(400)

        report_type = request.form.get("report_type", "").strip().upper()
        item_name = request.form.get("item_name", "").strip()
        brand = request.form.get("brand", "").strip() or None
        color = request.form.get("color", "").strip() or None
        item_description = request.form.get("item_description", "").strip() or None
        identifying_details = request.form.get(
            "identifying_details",
            "",
        ).strip() or None
        additional_details = request.form.get(
            "additional_details",
            "",
        ).strip() or None

        try:
            category_id = int(request.form.get("category_id", ""))
            location_id = int(request.form.get("location_id", ""))
            incident_date = datetime.fromisoformat(
                request.form.get("incident_date", "")
            )
        except (TypeError, ValueError):
            flash("Choose a valid category, location, and incident date.", "error")
            return redirect(url_for("reports.new_report"))

        if report_type not in {"LOST", "FOUND"}:
            flash("Choose whether the item was lost or found.", "error")
            return redirect(url_for("reports.new_report"))

        if not item_name or len(item_name) > 120:
            flash("Enter an item name of at most 120 characters.", "error")
            return redirect(url_for("reports.new_report"))

        field_limits = (
            (brand, 80, "Brand"),
            (color, 40, "Color"),
            (item_description, 500, "Item description"),
            (identifying_details, 500, "Identifying details"),
            (additional_details, 1000, "Additional report details"),
        )
        for value, limit, label in field_limits:
            if value is not None and len(value) > limit:
                flash(f"{label} must be {limit} characters or fewer.", "error")
                return redirect(url_for("reports.new_report"))

        connection = None

        try:
            connection = get_db_connection()

            with connection.cursor() as cursor:
                report_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                item_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                report_status_var = cursor.var(
                    oracledb.DB_TYPE_VARCHAR,
                    size=20,
                )

                cursor.callproc(
                    "FB_REPORT_PKG.PR_SUBMIT_REPORT",
                    [
                        session["user_id"],
                        report_type,
                        category_id,
                        item_name,
                        brand,
                        color,
                        item_description,
                        identifying_details,
                        location_id,
                        incident_date,
                        additional_details,
                        report_id_var,
                        item_id_var,
                        report_status_var,
                    ],
                )

                report_id = report_id_var.getvalue()
                item_id = item_id_var.getvalue()
                report_status = report_status_var.getvalue()

                if report_id is None or item_id is None or report_status is None:
                    connection.rollback()
                    flash("Oracle did not confirm the report. No report was saved.", "error")
                    return redirect(url_for("reports.new_report"))

            connection.commit()
            flash(
                f"Report saved (ID {report_id}). Status: {report_status}.",
                "success",
            )
            return redirect(url_for("reports.new_report"))

        except oracledb.DatabaseError as error:
            if connection is not None:
                connection.rollback()

            details = error.args[0] if error.args else None
            error_code = abs(getattr(details, "code", 0) or 0)
            error_message = getattr(details, "message", "") or ""
            current_app.logger.warning(
                "Report submission failed with Oracle code %s.",
                error_code or "unknown",
            )

            if 20000 <= error_code <= 20999:
                first_line = error_message.splitlines()[0] if error_message else ""
                rule_message = re.sub(r"^ORA-\d+:\s*", "", first_line).strip()
                flash(
                    f"Oracle rule error ORA-{error_code}: {rule_message or 'The report was rejected.'}",
                    "error",
                )
            elif error_code == 6550:
                flash("The report submission package is not installed. No report was saved.", "error")
            else:
                flash("The report could not be saved. No report was saved.", "error")

            return redirect(url_for("reports.new_report"))

        except Exception:
            if connection is not None:
                connection.rollback()
            current_app.logger.error("Report submission failed unexpectedly.")
            flash("The report could not be saved. No report was saved.", "error")
            return redirect(url_for("reports.new_report"))

        finally:
            if connection is not None:
                connection.close()

    return render_template(
        "analysis/report_form.html",
        categories=categories,
        locations=locations,
        csrf_token=session["report_csrf_token"],
        logout_csrf_token=session["logout_csrf_token"],
    )
