
import oracledb

from Backend.db import db_cursor, rows_to_dicts


# ==========================================
# ROLE VALIDATION
# ==========================================

def require_officer(user):
    if user["role_code"] != "BLOOD_BANK_OFFICER":
        raise PermissionError("Blood Bank Officer required.")

    if user["facility_id"] is None:
        raise PermissionError("Assigned facility required.")


def require_clinician(user):
    if user["role_code"] != "HOSPITAL_CLINICIAN":
        raise PermissionError("Hospital Clinician required.")

    if user["facility_id"] is None:
        raise PermissionError("Assigned facility required.")


# ==========================================
# BLOOD REQUEST MANAGEMENT
# ==========================================

def list_blood_requests(user):

    role = user["role_code"]

    with db_cursor() as (_, cur):

        if role == "HOSPITAL_CLINICIAN":

            require_clinician(user)

            cur.execute("""
                SELECT R.*,
                       F.FACILITY_NAME
                FROM BLOOD_REQUESTS R
                JOIN FACILITIES F
                    ON R.FACILITY_ID = F.FACILITY_ID
                WHERE R.FACILITY_ID = :facility_id
                  AND R.DATA_SOURCE = 'SIMULATED'
                ORDER BY R.REQUEST_ID DESC
            """, {
                "facility_id": user["facility_id"]
            })

        elif role in (
            "SYSTEM_ADMIN",
            "BLOOD_BANK_OFFICER"
        ):

            cur.execute("""
                SELECT R.*,
                       F.FACILITY_NAME
                FROM BLOOD_REQUESTS R
                JOIN FACILITIES F
                    ON R.FACILITY_ID = F.FACILITY_ID
                WHERE R.DATA_SOURCE = 'SIMULATED'
                ORDER BY R.REQUEST_ID DESC
            """)

        else:
            raise PermissionError(
                "Request management access denied."
            )

        return rows_to_dicts(cur)


def create_blood_request(
    user,
    blood_group,
    requested_units,
    priority_level="NORMAL"
):

    require_clinician(user)

    with db_cursor(autocommit=True) as (_, cur):

        request_id = cur.var(oracledb.NUMBER)

        cur.callproc(
            "BLOOD_REQUEST_PKG.CREATE_REQUEST",
            [
                user["user_id"],
                user["facility_id"],
                blood_group,
                requested_units,
                priority_level,
                request_id
            ]
        )

        return {
            "request_id": int(request_id.getvalue()),
            "message": "Simulated blood request created.",
            "data_source": "SIMULATED"
        }


# ==========================================
# REQUEST APPROVAL AND REJECTION
# ==========================================

def review_blood_request(
    user,
    request_id,
    decision,
    approved_units=0
):

    require_officer(user)

    with db_cursor(autocommit=True) as (_, cur):

        cur.callproc(
            "PR_REVIEW_BLOOD_REQUEST",
            [
                user["user_id"],
                request_id,
                decision.upper(),
                approved_units
            ]
        )

        return {
            "request_id": request_id,
            "decision": decision.upper(),
            "message": "Simulated request reviewed."
        }


# ==========================================
# REPLENISHMENT MANAGEMENT
# ==========================================

def list_replenishment_orders(user):

    if user["role_code"] not in (
        "SYSTEM_ADMIN",
        "BLOOD_BANK_OFFICER"
    ):
        raise PermissionError("Access denied.")

    with db_cursor() as (_, cur):

        cur.execute("""
            SELECT O.*,
                   S.FACILITY_NAME AS SOURCE_FACILITY,
                   F.FACILITY_NAME AS DESTINATION_FACILITY
            FROM REPLENISHMENT_ORDERS O
            JOIN FACILITIES S
                ON O.SOURCE_FACILITY_ID = S.FACILITY_ID
            JOIN FACILITIES F
                ON O.TARGET_FACILITY_ID = F.FACILITY_ID
            WHERE O.DATA_SOURCE = 'SIMULATED'
            ORDER BY O.ORDER_ID DESC
        """)

        return rows_to_dicts(cur)


def create_replenishment_order(user, request_id):

    require_officer(user)

    with db_cursor(autocommit=True) as (_, cur):

        order_id = cur.var(oracledb.NUMBER)

        cur.callproc(
            "SIM_REPLENISHMENT_PKG.CREATE_ORDER_FROM_REQUEST",
            [
                user["user_id"],
                request_id,
                order_id
            ]
        )

        return {
            "order_id": int(order_id.getvalue()),
            "request_id": request_id,
            "message": "Simulated replenishment order created."
        }


# ==========================================
# DISTRIBUTION MANAGEMENT
# ==========================================

def list_deliveries(user):

    if user["role_code"] not in (
        "SYSTEM_ADMIN",
        "BLOOD_BANK_OFFICER"
    ):
        raise PermissionError("Access denied.")

    with db_cursor() as (_, cur):

        cur.execute("""
            SELECT *
            FROM VW_SIM_DELIVERY_TRACKING
            ORDER BY DELIVERY_ID DESC
        """)

        return rows_to_dicts(cur)


def create_delivery(user, order_id, eta_minutes=180):

    require_officer(user)

    with db_cursor(autocommit=True) as (_, cur):

        delivery_id = cur.var(oracledb.NUMBER)

        cur.callproc(
            "SIM_DISTRIBUTION_PKG.CREATE_DELIVERY",
            [
                user["user_id"],
                order_id,
                eta_minutes,
                delivery_id
            ]
        )

        return {
            "delivery_id": int(delivery_id.getvalue()),
            "order_id": order_id,
            "message": "Simulated delivery created."
        }


def dispatch_delivery(user, delivery_id):

    require_officer(user)

    with db_cursor(autocommit=True) as (_, cur):

        cur.callproc(
            "SIM_DISTRIBUTION_PKG.DISPATCH_DELIVERY",
            [
                user["user_id"],
                delivery_id
            ]
        )

        return {
            "delivery_id": delivery_id,
            "status": "IN_TRANSIT",
            "message": "Simulated delivery dispatched."
        }


def complete_delivery(user, delivery_id):

    require_officer(user)

    with db_cursor(autocommit=True) as (_, cur):

        cur.callproc(
            "SIM_DISTRIBUTION_PKG.COMPLETE_DELIVERY",
            [
                user["user_id"],
                delivery_id
            ]
        )

        return {
            "delivery_id": delivery_id,
            "status": "DELIVERED",
            "message": "Simulated delivery completed."
        }


def cancel_delivery(user, delivery_id):

    require_officer(user)

    with db_cursor(autocommit=True) as (_, cur):

        cur.callproc(
            "SIM_DISTRIBUTION_PKG.CANCEL_DELIVERY",
            [
                user["user_id"],
                delivery_id
            ]
        )

        return {
            "delivery_id": delivery_id,
            "status": "CANCELLED",
            "message": "Simulated delivery cancelled."
        }
