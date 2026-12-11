
import os
import logging
from flask import Flask, jsonify, render_template
from appcomponents.db import get_connection

app = Flask(__name__)

app.config["SECRET_KEY"] = os.getenv("FLASK_SECRET_KEY")

app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
app.config["SESSION_COOKIE_SECURE"] = False

logging.basicConfig(level=logging.INFO)


@app.route("/")
def home():
    return render_template("login.html")


@app.route("/db-test")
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


if __name__ == "__main__":
    app.run(debug=False)
