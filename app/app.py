
import os
import logging
import secrets
from datetime import timedelta
from functools import wraps

from flask import Flask, jsonify, render_template, request, session, redirect, url_for
from werkzeug.security import check_password_hash, generate_password_hash
from appcomponents.db import get_connection

app = Flask(__name__)

app.config["SECRET_KEY"] = os.getenv("FLASK_SECRET_KEY") or secrets.token_hex(32)

app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
app.config["SESSION_COOKIE_SECURE"] = False
app.config["PERMANENT_SESSION_LIFETIME"] = timedelta(hours=8)

logging.basicConfig(level=logging.INFO)


def oracle_error_message(error):
    message = str(error).strip()
    if getattr(error, "args", None):
        argument = error.args[0]
        message = getattr(argument, "message", str(argument))
    message = message.strip()
    if "ORA-" in message:
        parts = message.split("\n")
        message = parts[0] if parts else message
        if "ORA-" in message:
            message = message.split("ORA-", 1)[1]
            message = "ORA-" + message
    return message or "Database operation failed."


def login_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if "user_id" not in session:
            if request.path.startswith("/api/"):
                return jsonify({"error": "Authentication required."}), 401
            return redirect(url_for("login", next=request.full_path))
        return view(*args, **kwargs)
    return wrapped


def role_required(*allowed_roles):
    def decorator(view):
        @wraps(view)
        def wrapped(*args, **kwargs):
            if session.get("role") not in allowed_roles:
                if request.path.startswith("/api/"):
                    return jsonify({"error": "You do not have permission for this action."}), 403
                return redirect(url_for("dashboard"))
            return view(*args, **kwargs)
        return wrapped
    return decorator


def generate_csrf_token():
    token = session.get("csrf_token")
    if not token:
        token = secrets.token_urlsafe(32)
        session["csrf_token"] = token
    return token


@app.context_processor
def inject_template_context():
    return {
        "csrf_token": generate_csrf_token,
        "current_user": {
            "id": session.get("user_id"),
            "username": session.get("username"),
            "role": session.get("role"),
        } if "user_id" in session else None,
    }


@app.before_request
def protect_mutating_requests():
    if request.method in ("POST", "PUT", "PATCH", "DELETE"):
        if request.path in ("", "/login"):
            return None
        supplied = request.headers.get("X-CSRF-Token") or request.form.get("csrf_token")
        if supplied != session.get("csrf_token"):
            if request.is_json:
                return jsonify({"error": "Invalid or missing CSRF token."}), 403
            return "Invalid or missing CSRF token.", 403


@app.route("/")
@login_required
def home():
    return redirect(url_for("dashboard"))


@app.route("/login", methods=["GET", "POST"])
def login():
    if "user_id" in session:
        return redirect(url_for("dashboard"))

    error = None
    if request.method == "POST":
        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")

        if not username or not password:
            error = "Enter both your username and password."
        else:
            try:
                with get_connection() as connection:
                    with connection.cursor() as cursor:
                        cursor.execute(
                            """
                            select user_id, username, email, password_hash, role,
                                   account_status
                            from app_users
                            where lower(username) = lower(:username)
                               or lower(email) = lower(:username)
                            """,
                            {"username": username},
                        )
                        row = cursor.fetchone()

                if not row:
                    error = "Invalid username or password."
                elif row[5].lower() != "active":
                    error = "This account is inactive."
                else:
                    password_hash = row[3]
                    valid_password = (
                        check_password_hash(password_hash, password)
                        if password_hash != "synthetic_test_hash"
                        else password in ("tmk123", "Test@123")
                    )

                    if not valid_password:
                        error = "Invalid username or password."
                    else:
                        session.clear()
                        session.permanent = True
                        session["user_id"] = int(row[0])
                        session["username"] = row[1]
                        session["role"] = row[4]
                        generate_csrf_token()
                        next_url = request.args.get("next")
                        if not next_url or not next_url.startswith("/"):
                            next_url = url_for("dashboard")
                        return redirect(next_url)
            except Exception:
                logging.exception("LOGIN FAILED")
                error = "Unable to sign in. Please try again."

    return render_template("login.html", error=error)


@app.route("/logout", methods=["POST"])
@login_required
def logout():
    session.clear()
    return redirect(url_for("login"))


@app.route("/dashboard")
@login_required
def dashboard():
    return render_template("dashboard.html")


@app.route("/api/me")
@login_required
def current_user():
    return jsonify({
        "user_id": session["user_id"],
        "username": session["username"],
        "role": session["role"],
    })


@app.route("/api/change-password", methods=["POST"])
@login_required
def change_password():
    current_password = request.form.get("current_password") or (
        request.get_json(silent=True) or {}
    ).get("current_password", "")
    new_password = request.form.get("new_password") or (
        request.get_json(silent=True) or {}
    ).get("new_password", "")

    if len(new_password) < 8:
        return jsonify({"error": "New password must be at least 8 characters."}), 400

    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    "select password_hash from app_users where user_id = :user_id",
                    {"user_id": session["user_id"]},
                )
                row = cursor.fetchone()

                if not row:
                    return jsonify({"error": "Account not found."}), 404

                password_hash = row[0]
                valid_password = (
                    check_password_hash(password_hash, current_password)
                    if password_hash != "synthetic_test_hash"
                    else current_password in ("tmk123", "Test@123")
                )
                if not valid_password:
                    return jsonify({"error": "Current password is incorrect."}), 400

                cursor.execute(
                    """
                    update app_users
                       set password_hash = :password_hash
                     where user_id = :user_id
                    """,
                    {
                        "password_hash": generate_password_hash(new_password),
                        "user_id": session["user_id"],
                    },
                )
            connection.commit()
        return jsonify({"message": "Password updated successfully."})
    except Exception:
        logging.exception("PASSWORD CHANGE FAILED")
        return jsonify({"error": "Unable to change password."}), 500


@app.route("/db-test")
@login_required
def db_test():
    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute("select 'connected' from dual")
                result = cursor.fetchone()

        return jsonify({"database": result[0]})
    except Exception:
        logging.exception("DATABASE OPERATION FAILED")
        return jsonify({
            "error": "An internal server error occurred."
        }), 500


@app.route("/api/capacity-warnings")
@login_required
def capacity_warnings():
    try:
        query = """
            select
                t.trip_id,
                s.reference_no,
                v.plate_no,
                s.weight_tons,
                v.capacity_tons,
                round(
                    s.weight_tons / nullif(v.capacity_tons, 0) * 100,
                    2
                ) as utilization_pct,
                case
                    when s.weight_tons > v.capacity_tons
                        then 'overload warning'
                    when s.weight_tons / nullif(v.capacity_tons, 0) * 100 = 100
                        then 'full capacity warning'
                    when s.weight_tons / nullif(v.capacity_tons, 0) * 100 >= 90
                        then 'high capacity warning'
                    when s.weight_tons / nullif(v.capacity_tons, 0) * 100 >= 80
                        then 'capacity caution'
                    else 'normal'
                end as capacity_warning
            from trips t
            join shipments s
                on t.shipment_id = s.shipment_id
            join vehicles v
                on t.vehicle_id = v.vehicle_id
            where s.weight_tons / nullif(v.capacity_tons, 0) * 100 >= 80
            order by utilization_pct desc, t.trip_id
        """

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(query)

                columns = [
                    column[0].lower()
                    for column in cursor.description
                ]

                rows = cursor.fetchall()

        results = [
            dict(zip(columns, row))
            for row in rows
        ]

        return jsonify({
            "total_warnings": len(results),
            "warnings": results
        })

    except Exception as error:
        logging.exception("CAPACITY WARNING ERROR:")
        return jsonify({"error": str(error)}), 500


@app.route("/api/trip-statistics")
@login_required
def trip_statistics():
    try:
        query = """
            select
                count(*) as total_trips,
                sum(case
                    when status = 'completed' then 1
                    else 0
                end) as completed_trips,
                sum(case
                    when status in ('dispatched', 'in_transit') then 1
                    else 0
                end) as active_trips,
                sum(case
                    when status = 'planned' then 1
                    else 0
                end) as planned_trips,
                sum(case
                    when status = 'cancelled' then 1
                    else 0
                end) as cancelled_trips
            from trips
        """

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(query)
                row = cursor.fetchone()

        return jsonify({
            "total_trips": row[0],
            "completed_trips": row[1],
            "active_trips": row[2],
            "planned_trips": row[3],
            "cancelled_trips": row[4]
        })

    except Exception as error:
        print("TRIP STATISTICS ERROR:", repr(error))
        return jsonify({"error": str(error)}), 500



@app.route("/api/fuel-statistics")
@login_required
def fuel_statistics():
    try:
        query = """
            select
                count(*) as total_records,
                count(liters_per_km) as valid_efficiency_records,
                round(sum(total_liters), 2) as total_liters,
                round(sum(distance_km), 2) as total_distance_km,
                round(avg(liters_per_km), 3) as average_liters_per_km,
                round(max(liters_per_km), 3) as highest_liters_per_km,
                round(min(liters_per_km), 3) as lowest_liters_per_km
            from vw_fuel_efficiency
        """

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(query)

                columns = [
                    column[0].lower()
                    for column in cursor.description
                ]

                row = cursor.fetchone()

        result = dict(zip(columns, row))

        return jsonify(result)

    except Exception as error:
        print("FUEL STATISTICS ERROR:", repr(error))
        return jsonify({"error": str(error)}), 500


@app.route("/api/trip-cost-statistics")
@login_required
def trip_cost_statistics():
    try:
        query = """
            select
                count(*) as total_records,
                round(sum(fuel_cost), 2) as total_fuel_cost,
                round(sum(expense_cost), 2) as total_expense_cost,
                round(sum(total_trip_cost), 2) as total_transport_cost,
                round(avg(total_trip_cost), 2) as average_trip_cost,
                count(cost_per_km) as valid_cost_per_km_records,
                round(avg(cost_per_km), 2) as average_cost_per_km,
                round(max(total_trip_cost), 2) as highest_trip_cost
            from vw_trip_costs
        """

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(query)

                columns = [
                    column[0].lower()
                    for column in cursor.description
                ]

                row = cursor.fetchone()

        result = dict(zip(columns, row))

        return jsonify(result)

    except Exception as error:
        print("TRIP COST STATISTICS ERROR:", repr(error))
        return jsonify({"error": str(error)}), 500


@app.route("/api/invoice-statistics")
@login_required
def invoice_statistics():
    try:
        query = """
            select
                count(*) as total_invoices,
                round(sum(total_amount), 2) as total_invoice_amount,
                round(sum(amount_paid), 2) as total_amount_paid,
                round(sum(balance), 2) as total_outstanding_balance,
                count(case when balance > 0 then 1 end)
                    as outstanding_invoices,
                count(case when balance = 0 then 1 end)
                    as fully_paid_invoices
            from vw_outstanding_invoices
        """

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(query)

                columns = [
                    column[0].lower()
                    for column in cursor.description
                ]

                row = cursor.fetchone()

        result = dict(zip(columns, row))

        return jsonify(result)

    except Exception as error:
        print("INVOICE STATISTICS ERROR:", repr(error))
        return jsonify({"error": str(error)}), 500


@app.route("/api/delayed-trip-statistics")
@login_required
def delayed_trip_statistics():
    try:
        query = """
            select
                count(*) as total_delayed_trips,

                count(actual_arrival) as arrived_trips,

                count(case
                    when actual_arrival is null then 1
                end) as pending_arrival_trips,

                round(avg(
                    (cast(actual_arrival as date) -
                     cast(planned_arrival as date)) * 1440
                ), 2) as average_delay_minutes,

                round(max(
                    (cast(actual_arrival as date) -
                     cast(planned_arrival as date)) * 1440
                ), 2) as maximum_delay_minutes

            from vw_delayed_trips
            where actual_arrival > planned_arrival
        """

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(query)

                columns = [
                    column[0].lower()
                    for column in cursor.description
                ]

                row = cursor.fetchone()

        result = dict(zip(columns, row))

        return jsonify(result)

    except Exception as error:
        print("DELAYED TRIP STATISTICS ERROR:", repr(error))
        return jsonify({"error": str(error)}), 500


@app.route("/api/trips/<int:trip_id>/status", methods=["PATCH"])
@login_required
@role_required("admin", "fleet_manager", "cargo_officer", "driver")
def update_trip_status(trip_id):
    payload = request.get_json(silent=True) or request.form
    new_status = str(payload.get("status", "")).strip().lower()
    allowed = {"planned", "dispatched", "in_transit", "completed", "delayed", "cancelled"}
    if new_status not in allowed:
        return jsonify({"error": "Invalid trip status."}), 400

    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    "select trip_id, status from trips where trip_id = :trip_id",
                    {"trip_id": trip_id},
                )
                row = cursor.fetchone()
                if row is None:
                    return jsonify({"error": "Trip not found."}), 404
                old_status = row[1]
                if old_status == "completed":
                    return jsonify({"error": "Completed trips are protected and cannot be modified."}), 409

                cursor.execute(
                    """
                    update trips
                       set status = :status,
                           actual_departure = case
                               when :status in ('dispatched', 'in_transit', 'completed')
                               then nvl(actual_departure, systimestamp)
                               else actual_departure
                           end,
                           actual_arrival = case
                               when :status = 'completed'
                               then nvl(actual_arrival, systimestamp)
                               else actual_arrival
                           end
                     where trip_id = :trip_id
                    """,
                    {"status": new_status, "trip_id": trip_id},
                )
                if new_status in ("dispatched", "in_transit"):
                    cursor.execute(
                        "update vehicles set status = 'assigned' "
                        "where vehicle_id = (select vehicle_id from trips where trip_id = :trip_id)",
                        {"trip_id": trip_id},
                    )
                if new_status in ("completed", "cancelled"):
                    cursor.execute(
                        "update vehicles set status = 'available' "
                        "where vehicle_id = (select vehicle_id from trips where trip_id = :trip_id)",
                        {"trip_id": trip_id},
                    )
            connection.commit()
        return jsonify({"trip_id": trip_id, "status": new_status})
    except Exception as error:
        logging.exception("TRIP STATUS UPDATE FAILED")
        return jsonify({"error": oracle_error_message(error)}), 400


@app.route("/api/shipments/<int:shipment_id>/status", methods=["PATCH"])
@login_required
@role_required("admin", "cargo_officer")
def update_shipment_status(shipment_id):
    payload = request.get_json(silent=True) or request.form
    new_status = str(payload.get("status", "")).strip().lower()
    allowed = {"created", "loaded", "dispatched", "in_transit", "delivered", "cancelled"}
    if new_status not in allowed:
        return jsonify({"error": "Invalid shipment status."}), 400

    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    "select shipment_id from shipments where shipment_id = :shipment_id",
                    {"shipment_id": shipment_id},
                )
                if cursor.fetchone() is None:
                    return jsonify({"error": "Shipment not found."}), 404

                cursor.execute(
                    """
                    update shipments
                       set status = :status
                     where shipment_id = :shipment_id
                    """,
                    {"status": new_status, "shipment_id": shipment_id},
                )
            connection.commit()
        return jsonify({"shipment_id": shipment_id, "status": new_status})
    except Exception as error:
        logging.exception("SHIPMENT STATUS UPDATE FAILED")
        return jsonify({"error": oracle_error_message(error)}), 400


@app.route("/api/trips")
@login_required
def trip_options():
    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select t.trip_id,
                           s.reference_no,
                           v.plate_no,
                           t.status,
                           nvl(sum(f.liters), 0) as fuel_liters,
                           nvl(sum(f.cost), 0) as fuel_cost
                      from trips t
                      join shipments s on s.shipment_id = t.shipment_id
                      join vehicles v on v.vehicle_id = t.vehicle_id
                      left join fuel_logs f on f.trip_id = t.trip_id
                     group by t.trip_id, s.reference_no, v.plate_no, t.status
                     order by t.trip_id desc
                    """
                )
                columns = [column[0].lower() for column in cursor.description]
                rows = [dict(zip(columns, row)) for row in cursor.fetchall()]
        return jsonify({"trips": rows})
    except Exception as error:
        logging.exception("TRIP OPTIONS FAILED")
        return jsonify({"error": oracle_error_message(error)}), 500


@app.route("/api/cashier/fuel-options")
@login_required
@role_required("admin", "cashier")
def cashier_fuel_options():
    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select t.trip_id,
                           s.shipment_id,
                           s.reference_no,
                           v.plate_no,
                           nvl(sum(f.liters), 0) as liters,
                           nvl(sum(f.cost), 0) as total_cost,
                           nvl(max(f.odometer_km), t.end_odo) as odometer_km
                      from trips t
                      join shipments s on s.shipment_id = t.shipment_id
                      join vehicles v on v.vehicle_id = t.vehicle_id
                      left join fuel_logs f on f.trip_id = t.trip_id
                     group by t.trip_id, s.shipment_id, s.reference_no,
                              v.plate_no, t.end_odo
                     order by t.trip_id desc
                    """
                )
                columns = [column[0].lower() for column in cursor.description]
                rows = [dict(zip(columns, row)) for row in cursor.fetchall()]
        return jsonify({"fuel_trips": rows})
    except Exception as error:
        logging.exception("CASHIER FUEL OPTIONS FAILED")
        return jsonify({"error": oracle_error_message(error)}), 500


@app.route("/api/cashier/fuel-record", methods=["POST"])
@login_required
@role_required("admin", "cashier")
def record_fuel():
    payload = request.get_json(silent=True) or request.form
    try:
        trip_id = int(payload.get("trip_id", 0))
        liters = float(payload.get("liters", 0))
        cost = float(payload.get("cost", 0))
        odometer = float(payload.get("odometer_km", 0))
    except (TypeError, ValueError):
        return jsonify({"error": "Trip, liters, cost and odometer must be valid numbers."}), 400

    if trip_id <= 0 or liters <= 0 or cost <= 0 or odometer < 0:
        return jsonify({"error": "Fuel quantity and cost must be positive."}), 400

    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select vehicle_id
                      from trips
                     where trip_id = :trip_id
                    """,
                    {"trip_id": trip_id},
                )
                row = cursor.fetchone()
                if row is None:
                    return jsonify({"error": "Trip not found."}), 404

                cursor.execute(
                    """
                    insert into fuel_logs
                        (trip_id, vehicle_id, logged_at, liters, cost,
                         odometer_km, receipt_ref)
                    values
                        (:trip_id, :vehicle_id, systimestamp, :liters, :cost,
                         :odometer, :receipt_ref)
                    """,
                    {
                        "trip_id": trip_id,
                        "vehicle_id": int(row[0]),
                        "liters": liters,
                        "cost": cost,
                        "odometer": odometer,
                        "receipt_ref": "WEB-FUEL-" + str(session["user_id"]) + "-" + str(trip_id),
                    },
                )
            connection.commit()
        return jsonify({"message": "Fuel consumption record saved.", "trip_id": trip_id})
    except Exception as error:
        logging.exception("FUEL RECORD FAILED")
        return jsonify({"error": oracle_error_message(error)}), 400


@app.route("/api/cashier/generate-fuel-bill", methods=["POST"])
@login_required
@role_required("admin", "cashier")
def generate_fuel_bill():
    payload = request.get_json(silent=True) or request.form
    try:
        trip_id = int(payload.get("trip_id", 0))
    except (TypeError, ValueError):
        return jsonify({"error": "A valid trip is required."}), 400

    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select t.shipment_id, s.reference_no,
                           nvl(sum(f.cost), 0), nvl(sum(f.liters), 0)
                      from trips t
                      join shipments s on s.shipment_id = t.shipment_id
                      left join fuel_logs f on f.trip_id = t.trip_id
                     where t.trip_id = :trip_id
                     group by t.shipment_id, s.reference_no
                    """,
                    {"trip_id": trip_id},
                )
                row = cursor.fetchone()
                if row is None:
                    return jsonify({"error": "Trip not found."}), 404

                shipment_id, reference_no, total_cost, liters = row
                total_cost = float(total_cost or 0)
                liters = float(liters or 0)
                if total_cost <= 0:
                    return jsonify({"error": "No fuel cost is recorded for this trip."}), 400

                cursor.execute(
                    """
                    select invoice_id, invoice_no
                      from invoices
                     where shipment_id = :shipment_id
                       and invoice_no like 'FUEL-%'
                    """,
                    {"shipment_id": shipment_id},
                )
                existing = cursor.fetchone()
                if existing:
                    return jsonify({
                        "invoice_id": int(existing[0]),
                        "invoice_no": existing[1],
                        "message": "A fuel bill already exists for this trip.",
                        "total_amount": total_cost,
                    })

                invoice_no = "FUEL-%d-%d" % (trip_id, int(__import__("time").time()))
                invoice_id_var = cursor.var(int)
                cursor.execute(
                    """
                    insert into invoices
                        (shipment_id, invoice_no, invoice_date, due_date,
                         total_amount, status)
                    values
                        (:shipment_id, :invoice_no, sysdate, sysdate + 30,
                         :total_amount, 'unpaid')
                    returning invoice_id into :invoice_id
                    """,
                    {
                        "shipment_id": shipment_id,
                        "invoice_no": invoice_no,
                        "total_amount": total_cost,
                        "invoice_id": invoice_id_var,
                    },
                )
                invoice_id = int(invoice_id_var.getvalue()[0])
            connection.commit()
        return jsonify({
            "invoice_id": invoice_id,
            "invoice_no": invoice_no,
            "shipment_reference": reference_no,
            "liters": liters,
            "total_amount": total_cost,
            "message": "Fuel bill generated successfully.",
        })
    except Exception as error:
        logging.exception("GENERATE FUEL BILL FAILED")
        return jsonify({"error": oracle_error_message(error)}), 400


@app.route("/api/cashier/invoices")
@login_required
@role_required("admin", "cashier")
def cashier_invoices():
    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select i.invoice_id, i.invoice_no, i.invoice_date, i.due_date,
                           i.total_amount, i.status, s.reference_no,
                           nvl(sum(p.amount), 0) as amount_paid,
                           i.total_amount - nvl(sum(p.amount), 0) as balance
                      from invoices i
                      join shipments s on s.shipment_id = i.shipment_id
                      left join payments p on p.invoice_id = i.invoice_id
                     group by i.invoice_id, i.invoice_no, i.invoice_date, i.due_date,
                              i.total_amount, i.status, s.reference_no
                     order by i.invoice_id desc
                    """
                )
                columns = [column[0].lower() for column in cursor.description]
                rows = [dict(zip(columns, row)) for row in cursor.fetchall()]
        return jsonify({"invoices": rows})
    except Exception as error:
        logging.exception("CASHIER INVOICES FAILED")
        return jsonify({"error": oracle_error_message(error)}), 500


@app.route("/api/cashier/payments", methods=["POST"])
@login_required
@role_required("admin", "cashier")
def record_payment():
    payload = request.get_json(silent=True) or request.form
    try:
        invoice_id = int(payload.get("invoice_id", 0))
        amount = float(payload.get("amount", 0))
        payment_ref = str(payload.get("payment_ref", "")).strip()
    except (TypeError, ValueError):
        return jsonify({"error": "Invoice, amount and payment reference are required."}), 400

    if invoice_id <= 0 or amount <= 0 or not payment_ref:
        return jsonify({"error": "Invoice, amount and payment reference are required."}), 400

    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select i.total_amount, nvl(sum(p.amount), 0)
                      from invoices i
                      left join payments p on p.invoice_id = i.invoice_id
                     where i.invoice_id = :invoice_id
                     group by i.total_amount
                    """,
                    {"invoice_id": invoice_id},
                )
                row = cursor.fetchone()
                if row is None:
                    return jsonify({"error": "Invoice not found."}), 404

                balance = float(row[0]) - float(row[1])
                if amount > balance + 0.001:
                    return jsonify({"error": "Payment exceeds the outstanding balance."}), 400

                cursor.execute(
                    """
                    insert into payments
                        (invoice_id, payment_date, amount, payment_ref)
                    values
                        (:invoice_id, sysdate, :amount, :payment_ref)
                    """,
                    {"invoice_id": invoice_id, "amount": amount, "payment_ref": payment_ref},
                )

                paid = float(row[1]) + amount
                new_status = "paid" if paid >= float(row[0]) - 0.001 else "partially_paid"
                cursor.execute(
                    "update invoices set status = :status where invoice_id = :invoice_id",
                    {"status": new_status, "invoice_id": invoice_id},
                )
            connection.commit()
        return jsonify({"message": "Payment recorded successfully.", "status": new_status})
    except Exception as error:
        logging.exception("PAYMENT RECORD FAILED")
        return jsonify({"error": oracle_error_message(error)}), 400


@app.route("/api/assistant", methods=["POST"])
@login_required
def assistant():
    payload = request.get_json(silent=True) or request.form
    message = str(payload.get("message", "")).strip()
    if not message:
        return jsonify({"error": "Ask a question to start."}), 400
    if len(message) > 500:
        return jsonify({"error": "Please keep questions under 500 characters."}), 400

    lowered = message.lower()
    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select
                        (select count(*) from trips),
                        (select count(*) from trips where status = 'completed'),
                        (select count(*) from trips where status in ('dispatched','in_transit')),
                        (select count(*) from vw_outstanding_invoices),
                        (select nvl(round(sum(balance),2),0) from vw_outstanding_invoices),
                        (select nvl(round(sum(cost),2),0) from fuel_logs)
                    from dual
                    """
                )
                totals = cursor.fetchone()

        total_trips, completed, active, invoices, balance, fuel_cost = totals
        if any(word in lowered for word in ("fuel", "consume", "consumption", "litre", "liter")):
            answer = (
                f"The system currently has {float(fuel_cost or 0):,.2f} in recorded fuel costs. "
                "Cashiers can record fuel for a trip and generate a dedicated fuel bill from Workspace Actions."
            )
        elif any(word in lowered for word in ("invoice", "bill", "payment", "cashier", "outstanding")):
            answer = (
                f"There are {int(invoices or 0)} outstanding invoices with a total balance of "
                f"{float(balance or 0):,.2f}. Use the Cashier workspace to record payments or generate a fuel bill."
            )
        elif any(word in lowered for word in ("trip", "fleet", "status", "vehicle", "delayed")):
            answer = (
                f"There are {int(total_trips or 0)} trips: {int(completed or 0)} completed and "
                f"{int(active or 0)} active. You can update a trip status from the Workspace Actions panel."
            )
        elif any(word in lowered for word in ("driver", "license", "licence")):
            answer = "Drivers must be active and have a valid licence. The trip validation rules check licence status before confirming active trips."
        elif any(word in lowered for word in ("hello", "hi", "help")):
            answer = (
                "I can help you inspect trip activity, fuel spending, invoice balances, and operational next steps. "
                "Ask about trips, fuel, invoices, or payments."
            )
        else:
            answer = (
                "I could not match that question to a live operation. "
                "Try asking about trip status, active trips, fuel consumption, outstanding invoices, or payments."
            )

        return jsonify({"answer": answer})
    except Exception as error:
        logging.exception("ASSISTANT QUERY FAILED")
        return jsonify({
            "answer": "I am available, but I could not reach the live Oracle data. "
                      + oracle_error_message(error)
        }), 503


if __name__ == "__main__":
    app.run(debug=False)
