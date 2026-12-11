import hashlib
import os
from datetime import date, datetime

import django
import oracledb
from django.contrib.auth.hashers import make_password
from dotenv import load_dotenv


load_dotenv(".env")
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "agrifin_web.settings")
django.setup()

from portal import auth


DEMO_PASSWORD = "AgriFinDemo!2026"


def season_exists(cursor, code):
    cursor.execute(
        "SELECT COUNT(*) FROM harvest_seasons WHERE season_code = :code",
        {"code": code},
    )
    return cursor.fetchone()[0] == 1


def profile(cursor, name):
    cursor.execute(
        "SELECT farmer_id FROM farmers WHERE name = :name",
        {"name": name},
    )
    row = cursor.fetchone()
    return row[0] if row else None


def seed():
    connection = oracledb.connect(
        user=os.environ["ORACLE_USER"],
        password=os.environ["ORACLE_PASSWORD"],
        dsn=os.environ["ORACLE_DSN"],
    )
    try:
        admin_token = auth.authenticate_and_create_session(
            "demo_admin", DEMO_PASSWORD
        )
        if not admin_token:
            raise RuntimeError("The demo_admin login is not available.")

        token_hash = hashlib.sha256(bytes.fromhex(admin_token)).digest()
        with connection.cursor() as cursor:
            cursor.callproc(
                "AGRIFIN_AUTH_PKG.SET_CURRENT_SESSION",
                [token_hash],
            )
            for code, start_date, end_date in (
                ("PROFILE-2024-A", date(2024, 1, 1), date(2024, 6, 30)),
                ("PROFILE-2024-B", date(2024, 7, 1), date(2024, 12, 31)),
            ):
                if not season_exists(cursor, code):
                    cursor.callproc(
                        "AGRIFIN_ADMIN_PKG.CREATE_HARVEST_SEASON",
                        [code, start_date, end_date],
                    )
            connection.commit()

        with connection.cursor() as cursor:
            cursor.callproc(
                "AGRIFIN_AUTH_PKG.SET_CURRENT_SESSION",
                [token_hash],
            )
            password_hash = make_password(DEMO_PASSWORD)
            profiles = (
                {
                    "name": "DEMO Synthetic - Strong Repayment Profile",
                    "username": "demo_farmer_strong",
                    "district_id": 117,
                    "commodity_id": 50,
                    "target_commodity_id": 50,
                    "harvest_qty": 1500,
                    "listing_price": 520,
                    "loan_amount": 400000,
                    "loan_status": "DISBURSED",
                },
                {
                    "name": "DEMO Synthetic - Reliable Repayment Profile",
                    "username": "demo_farmer_good",
                    "district_id": 118,
                    "commodity_id": 51,
                    "target_commodity_id": 51,
                    "harvest_qty": 1200,
                    "listing_price": 480,
                    "loan_amount": 300000,
                    "loan_status": "APPROVED",
                },
                {
                    "name": "DEMO Synthetic - Reduced Capacity Profile",
                    "username": "demo_farmer_watch",
                    "district_id": 119,
                    "commodity_id": 262,
                    "target_commodity_id": 262,
                    "harvest_qty": 800,
                    "listing_price": 470,
                    "loan_amount": 180000,
                    "loan_status": "PENDING",
                },
            )

            for item in profiles:
                farmer_id = profile(cursor, item["name"])
                if farmer_id is None:
                    farmer_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                    app_user_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
                    cursor.callproc(
                        "AGRIFIN_ADMIN_PKG.CREATE_FARMER_ACCOUNT",
                        [
                            item["name"],
                            item["district_id"],
                            item["username"],
                            password_hash,
                            farmer_id_var,
                            app_user_id_var,
                        ],
                    )
                    farmer_id = farmer_id_var.getvalue()
                    connection.commit()

                    cursor.callproc(
                        "AGRIFIN_AUTH_PKG.SET_CURRENT_SESSION",
                        [token_hash],
                    )
                else:
                    cursor.execute(
                        """
                        SELECT app_user_id
                        FROM app_users
                        WHERE UPPER(username) = UPPER(:username)
                        """,
                        {"username": item["username"]},
                    )
                    if cursor.fetchone() is None:
                        cursor.execute(
                            """
                            INSERT INTO app_users (
                                username, password_hash, farmer_id, status
                            )
                            VALUES (:username, :password_hash, :farmer_id, 'ACTIVE')
                            """,
                            {
                                "username": item["username"],
                                "password_hash": password_hash,
                                "farmer_id": farmer_id,
                            },
                        )
                        cursor.execute(
                            """
                            SELECT app_user_id
                            FROM app_users
                            WHERE UPPER(username) = UPPER(:username)
                            """,
                            {"username": item["username"]},
                        )
                        app_user_id = cursor.fetchone()[0]
                        cursor.execute(
                            """
                            INSERT INTO app_user_roles (app_user_id, role_id, is_active)
                            SELECT :app_user_id, role_id, 'Y'
                            FROM app_roles
                            WHERE role_name = 'FARMER'
                            """,
                            {"app_user_id": app_user_id},
                        )
                        connection.commit()

                cursor.execute(
                    """
                    SELECT COUNT(*)
                    FROM harvests
                    WHERE farmer_id = :farmer_id
                      AND season_code LIKE 'PROFILE-%'
                    """,
                    {"farmer_id": farmer_id},
                )
                if cursor.fetchone()[0] == 0:
                    commodity_id = item["commodity_id"]
                    quantity = item["harvest_qty"]
                    listing = item["listing_price"]
                    for season_code, harvest_date, quantity_factor in (
                        ("PROFILE-2024-A", date(2024, 3, 15), 0.80),
                        ("PROFILE-2024-B", date(2024, 10, 15), 0.90),
                        ("DEMO-01", date(2025, 2, 15), 0.95),
                        ("DEMO-05", date(2026, 2, 15), 1.0),
                        ("DEMO-2026-CURRENT", date(2026, 12, 5), 1.10),
                    ):
                        season_quantity = round(quantity * quantity_factor, 2)
                        cursor.execute(
                            """
                            INSERT INTO harvests (
                                farmer_id, commodity_id, season_code, harvest_date,
                                quantity_kg, listing_price, wfp_benchmark_price,
                                deviation_flag, verification_status,
                                verified_by, verified_at, review_notes
                            )
                            VALUES (
                                :farmer_id, :commodity_id, :season_code, :harvest_date,
                                :quantity_kg, :listing_price, :benchmark,
                                'N', 'VERIFIED',
                                'demo_officer', SYSTIMESTAMP,
                                'Synthetic demonstration record'
                            )
                            RETURNING harvest_id INTO :harvest_id
                            """,
                            {
                                "farmer_id": farmer_id,
                                "commodity_id": commodity_id,
                                "season_code": season_code,
                                "harvest_date": harvest_date,
                                "quantity_kg": season_quantity,
                                "listing_price": listing,
                                "benchmark": listing,
                                "harvest_id": cursor.var(oracledb.DB_TYPE_NUMBER),
                            },
                        )
                    connection.commit()

                cursor.execute(
                    """
                    SELECT COUNT(*)
                    FROM loans
                    WHERE farmer_id = :farmer_id
                      AND loan_purpose LIKE 'Synthetic demo:%'
                    """,
                    {"farmer_id": farmer_id},
                )
                if cursor.fetchone()[0] == 0:
                    cursor.execute(
                        """
                        INSERT INTO loans (
                            farmer_id, amount, interest_rate, status,
                            applied_at, approved_at, reviewed_by, reviewed_at,
                            review_notes, disbursed_at,
                            loan_purpose, target_commodity_id
                        )
                        VALUES (
                            :farmer_id, :amount, :interest_rate, :status,
                            SYSTIMESTAMP - 240,
                            CASE WHEN :status IN ('APPROVED','DISBURSED')
                                 THEN SYSTIMESTAMP - 235 ELSE NULL END,
                            'demo_officer',
                            CASE WHEN :status IN ('APPROVED','DISBURSED','REJECTED')
                                 THEN SYSTIMESTAMP - 235 ELSE NULL END,
                            'Synthetic profile for class demonstration',
                            CASE WHEN :status = 'DISBURSED'
                                 THEN SYSTIMESTAMP - 230 ELSE NULL END,
                            'Synthetic demo: inputs and next-season planting preparation',
                            :commodity_id
                        )
                        RETURNING loan_id INTO :loan_id
                        """,
                        {
                            "farmer_id": farmer_id,
                            "amount": item["loan_amount"],
                            "interest_rate": 12,
                            "status": item["loan_status"],
                            "commodity_id": item["target_commodity_id"],
                            "loan_id": cursor.var(oracledb.DB_TYPE_NUMBER),
                        },
                    )
                    loan_id = cursor.fetchone()[0] if False else None
                    connection.commit()

                    cursor.execute(
                        """
                        SELECT loan_id
                        FROM loans
                        WHERE farmer_id = :farmer_id
                          AND loan_purpose LIKE 'Synthetic demo:%'
                          AND ROWNUM = 1
                        """,
                        {"farmer_id": farmer_id},
                    )
                    loan_id = cursor.fetchone()[0]

                    if item["loan_status"] == "DISBURSED":
                        for payment_date, amount in (
                            (date(2026, 8, 1), 90000),
                            (date(2026, 9, 1), 90000),
                            (date(2026, 10, 1), 90000),
                        ):
                            cursor.execute(
                                """
                                INSERT INTO repayments (
                                    loan_id, amount_paid, payment_date
                                )
                                VALUES (:loan_id, :amount_paid, :payment_date)
                                """,
                                {
                                    "loan_id": loan_id,
                                    "amount_paid": amount,
                                    "payment_date": payment_date,
                                },
                            )

                    cursor.execute(
                        """
                        SELECT harvest_id
                        FROM harvests
                        WHERE farmer_id = :farmer_id
                          AND season_code = 'DEMO-2026-CURRENT'
                          AND ROWNUM = 1
                        """,
                        {"farmer_id": farmer_id},
                    )
                    harvest_row = cursor.fetchone()
                    if harvest_row:
                        cursor.execute(
                            """
                            INSERT INTO harvest_sales (
                                harvest_id, quantity_kg, price_per_kg, gross_amount_rwf
                            )
                            VALUES (
                                :harvest_id, :quantity_kg, :price_per_kg,
                                ROUND(:quantity_kg * :price_per_kg, 2)
                            )
                            """,
                            {
                                "harvest_id": harvest_row[0],
                                "quantity_kg": round(item["harvest_qty"] * 0.35, 2),
                                "price_per_kg": item["listing_price"] + 20,
                            },
                        )
                        cursor.execute(
                            """
                            INSERT INTO harvest_sales (
                                harvest_id, quantity_kg, price_per_kg, gross_amount_rwf
                            )
                            VALUES (
                                :harvest_id, :quantity_kg, :price_per_kg,
                                ROUND(:quantity_kg * :price_per_kg, 2)
                            )
                            """,
                            {
                                "harvest_id": harvest_row[0],
                                "quantity_kg": round(item["harvest_qty"] * 0.20, 2),
                                "price_per_kg": item["listing_price"] - 10,
                            },
                        )
                    connection.commit()

            cursor.callproc("AGRIFIN_AUTH_PKG.CLEAR_CURRENT_SESSION")
        connection.commit()
        print("Seeded three synthetic farmer profiles and application logins.")
    finally:
        connection.close()


if __name__ == "__main__":
    seed()
