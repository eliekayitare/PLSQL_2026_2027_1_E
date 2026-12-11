import os
from datetime import date, datetime, timedelta

import django
import oracledb
from dotenv import load_dotenv


load_dotenv(".env")
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "agrifin_web.settings")
django.setup()


PROFILE_PASSWORD = "AgriFinDemo!2026"

PROFILE_DATA = (
    {
        "name": "DEMO Synthetic - Strong Repayment Profile",
        "commodity_id": 50,
        "commodity_name": "Beans",
        "loan_amounts": (180000, 220000, 260000, 300000, 350000, 380000, 400000, 420000, 260000, 250000),
        "harvest_quantities": (950, 1100, 1250, 1400, 1500, 1600, 1750, 1800, 1650, 1550),
        "sale_factor": 1.08,
        "statuses": ("CLOSED", "DISBURSED", "CLOSED", "DISBURSED", "APPROVED", "CLOSED", "DISBURSED", "PENDING", "CLOSED", "APPROVED"),
    },
    {
        "name": "DEMO Synthetic - Reliable Repayment Profile",
        "commodity_id": 51,
        "commodity_name": "Maize",
        "loan_amounts": (140000, 160000, 190000, 210000, 220000, 250000, 270000, 290000, 240000, 220000),
        "harvest_quantities": (800, 900, 1050, 1150, 1200, 1300, 1450, 1500, 1400, 1350),
        "sale_factor": 1.04,
        "statuses": ("CLOSED", "DISBURSED", "CLOSED", "APPROVED", "DISBURSED", "CLOSED", "PENDING", "DISBURSED", "CLOSED", "APPROVED"),
    },
    {
        "name": "DEMO Synthetic - Reduced Capacity Profile",
        "commodity_id": 262,
        "commodity_name": "Beans (dry)",
        "loan_amounts": (80000, 90000, 100000, 110000, 120000, 130000, 140000, 150000, 125000, 115000),
        "harvest_quantities": (600, 650, 700, 720, 760, 800, 820, 850, 780, 740),
        "sale_factor": 0.98,
        "statuses": ("CLOSED", "DISBURSED", "REJECTED", "DISBURSED", "PENDING", "APPROVED", "CLOSED", "PENDING", "DISBURSED", "REJECTED"),
    },
)


DATES = (
    date(2024, 2, 12),
    date(2024, 5, 18),
    date(2024, 9, 10),
    date(2024, 11, 22),
    date(2025, 2, 8),
    date(2025, 5, 20),
    date(2025, 8, 14),
    date(2025, 11, 9),
    date(2026, 2, 17),
    date(2026, 12, 6),
)

SEASON_CODES = (
    "PROFILE-2024-A",
    "PROFILE-2024-A",
    "PROFILE-2024-B",
    "PROFILE-2024-B",
    "DEMO-01",
    "DEMO-02",
    "DEMO-03",
    "DEMO-04",
    "DEMO-05",
    "DEMO-2026-CURRENT",
)


def market_benchmark(cursor, commodity_id, harvest_date):
    start = date(harvest_date.year, harvest_date.month, 1)
    if harvest_date.month == 12:
        end = date(harvest_date.year + 1, 1, 1)
    else:
        end = date(harvest_date.year, harvest_date.month + 1, 1)
    cursor.execute(
        """
        SELECT ROUND(MEDIAN(price_rwf), 2)
        FROM food_prices
        WHERE commodity_id = :commodity_id
          AND price_type = 'Retail'
          AND price_date >= :start_date
          AND price_date < :end_date
        """,
        {
            "commodity_id": commodity_id,
            "start_date": start,
            "end_date": end,
        },
    )
    value = cursor.fetchone()[0]
    if value is not None:
        return float(value)
    cursor.execute(
        """
        SELECT ROUND(MEDIAN(price_rwf), 2)
        FROM food_prices
        WHERE commodity_id = :commodity_id
          AND price_type = 'Retail'
          AND ROWNUM <= 500
        """,
        {"commodity_id": commodity_id},
    )
    value = cursor.fetchone()[0]
    return float(value) if value is not None else 500.00


def seed():
    connection = oracledb.connect(
        user=os.environ["ORACLE_USER"],
        password=os.environ["ORACLE_PASSWORD"],
        dsn=os.environ["ORACLE_DSN"],
    )
    try:
        with connection.cursor() as cursor:
            for profile in PROFILE_DATA:
                cursor.execute(
                    "SELECT farmer_id FROM farmers WHERE name = :name",
                    {"name": profile["name"]},
                )
                row = cursor.fetchone()
                if row is None:
                    print("Missing profile:", profile["name"])
                    continue
                farmer_id = row[0]

                cursor.execute(
                    """
                    SELECT COUNT(*)
                    FROM harvests
                    WHERE farmer_id = :farmer_id
                      AND review_notes = 'Synthetic peak demonstration history'
                    """,
                    {"farmer_id": farmer_id},
                )
                existing_harvest_count = cursor.fetchone()[0]
                harvest_ids = []

                if existing_harvest_count < 10:
                    cursor.execute(
                        """
                        SELECT h.harvest_id
                        FROM harvests h
                        WHERE h.farmer_id = :farmer_id
                          AND h.review_notes = 'Synthetic peak demonstration history'
                        ORDER BY h.harvest_id
                        """,
                        {"farmer_id": farmer_id},
                    )
                    harvest_ids = [item[0] for item in cursor.fetchall()]

                    for index in range(10):
                        if len(harvest_ids) >= 10:
                            break
                        harvest_date = DATES[index]
                        season_code = SEASON_CODES[index]
                        quantity = profile["harvest_quantities"][index]
                        benchmark = market_benchmark(
                            cursor, profile["commodity_id"], harvest_date
                        )
                        listing = round(
                            benchmark * (0.96 + (index % 5) * 0.025),
                            2,
                        )
                        listing = max(listing, benchmark * 0.82)
                        listing = min(listing, benchmark * 1.18)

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
                                'Synthetic peak demonstration history'
                            )
                            RETURNING harvest_id INTO :harvest_id
                            """,
                            {
                                "farmer_id": farmer_id,
                                "commodity_id": profile["commodity_id"],
                                "season_code": season_code,
                                "harvest_date": harvest_date,
                                "quantity_kg": quantity,
                                "listing_price": listing,
                                "benchmark": benchmark,
                                "harvest_id": cursor.var(oracledb.DB_TYPE_NUMBER),
                            },
                        )
                    connection.commit()

                cursor.execute(
                    """
                    SELECT harvest_id
                    FROM harvests
                    WHERE farmer_id = :farmer_id
                      AND review_notes = 'Synthetic peak demonstration history'
                    ORDER BY harvest_date, harvest_id
                    """,
                    {"farmer_id": farmer_id},
                )
                harvest_ids = [item[0] for item in cursor.fetchall()]

                cursor.execute(
                    """
                    SELECT COUNT(*)
                    FROM loans
                    WHERE farmer_id = :farmer_id
                      AND loan_purpose LIKE 'Peak demo loan:%'
                    """,
                    {"farmer_id": farmer_id},
                )
                existing_loan_count = cursor.fetchone()[0]

                loan_ids = []
                if existing_loan_count < 10:
                    for index in range(10):
                        applied_date = DATES[index]
                        status = profile["statuses"][index]
                        purpose = (
                            "Peak demo loan: "
                            + ("inputs and land preparation" if index % 2 == 0
                               else "seed, fertilizer and seasonal labour")
                            + " for "
                            + profile["commodity_name"]
                        )
                        approved_at = (
                            datetime.combine(applied_date, datetime.min.time())
                            + timedelta(days=7)
                            if status in ("APPROVED", "DISBURSED", "CLOSED")
                            else None
                        )
                        disbursed_at = (
                            approved_at + timedelta(days=3)
                            if approved_at is not None
                            and status in ("DISBURSED", "CLOSED")
                            else None
                        )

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
                                :applied_at, :approved_at,
                                'demo_officer', :reviewed_at,
                                'Synthetic 2024-2026 performance demonstration',
                                :disbursed_at, :purpose, :commodity_id
                            )
                            RETURNING loan_id INTO :loan_id
                            """,
                            {
                                "farmer_id": farmer_id,
                                "amount": profile["loan_amounts"][index],
                                "interest_rate": 10 + (index % 4),
                                "status": status,
                                "applied_at": datetime.combine(
                                    applied_date, datetime.min.time()
                                ),
                                "approved_at": (
                                    datetime.combine(
                                        approved_at.date(), datetime.min.time()
                                    )
                                    if approved_at is not None
                                    else None
                                ),
                                "reviewed_at": (
                                    datetime.combine(
                                        approved_at.date(), datetime.min.time()
                                    )
                                    if approved_at is not None
                                    else None
                                ),
                                "disbursed_at": (
                                    datetime.combine(
                                        disbursed_at.date(), datetime.min.time()
                                    )
                                    if disbursed_at is not None
                                    else None
                                ),
                                "purpose": purpose,
                                "commodity_id": profile["commodity_id"],
                                "loan_id": cursor.var(oracledb.DB_TYPE_NUMBER),
                            },
                        )
                    connection.commit()

                cursor.execute(
                    """
                    SELECT loan_id, status, disbursed_at
                    FROM loans
                    WHERE farmer_id = :farmer_id
                      AND loan_purpose LIKE 'Peak demo loan:%'
                    ORDER BY loan_id
                    """,
                    {"farmer_id": farmer_id},
                )
                loan_rows = cursor.fetchall()

                for loan_id, status, disbursed_at in loan_rows:
                    cursor.execute(
                        "SELECT COUNT(*) FROM repayments WHERE loan_id = :loan_id",
                        {"loan_id": loan_id},
                    )
                    if cursor.fetchone()[0] > 0:
                        continue
                    if status not in ("DISBURSED", "CLOSED"):
                        continue

                    cursor.execute(
                        "SELECT amount FROM loans WHERE loan_id = :loan_id",
                        {"loan_id": loan_id},
                    )
                    amount = float(cursor.fetchone()[0])
                    payment_count = 5 if status == "CLOSED" else 3
                    base_date = (
                        disbursed_at
                        if disbursed_at is not None
                        else datetime.now()
                    )
                    if isinstance(base_date, date) and not isinstance(base_date, datetime):
                        base_date = datetime.combine(base_date, datetime.min.time())
                    for payment_index in range(payment_count):
                        payment_amount = round(amount / payment_count, 2)
                        if payment_index == payment_count - 1:
                            payment_amount = round(
                                amount - payment_amount * (payment_count - 1),
                                2,
                            )
                        payment_date = (
                            base_date + timedelta(days=30 * (payment_index + 1))
                        ).date()
                        cursor.execute(
                            """
                            INSERT INTO repayments (
                                loan_id, amount_paid, payment_date
                            )
                            VALUES (:loan_id, :amount, :payment_date)
                            """,
                            {
                                "loan_id": loan_id,
                                "amount": payment_amount,
                                "payment_date": payment_date,
                            },
                        )
                connection.commit()

                cursor.execute(
                    """
                    SELECT COUNT(*)
                    FROM harvest_sales s
                    JOIN harvests h ON h.harvest_id = s.harvest_id
                    WHERE h.farmer_id = :farmer_id
                      AND h.review_notes = 'Synthetic peak demonstration history'
                    """,
                    {"farmer_id": farmer_id},
                )
                existing_sale_count = cursor.fetchone()[0]
                if existing_sale_count < 20:
                    for index, harvest_id in enumerate(harvest_ids):
                        cursor.execute(
                            """
                            SELECT quantity_kg, listing_price
                            FROM harvests
                            WHERE harvest_id = :harvest_id
                            """,
                            {"harvest_id": harvest_id},
                        )
                        harvest_quantity, listing_price = cursor.fetchone()
                        cursor.execute(
                            """
                            SELECT COUNT(*)
                            FROM harvest_sales
                            WHERE harvest_id = :harvest_id
                            """,
                            {"harvest_id": harvest_id},
                        )
                        if cursor.fetchone()[0] >= 2:
                            continue

                        first_quantity = round(float(harvest_quantity) * 0.55, 2)
                        second_quantity = round(float(harvest_quantity) * 0.25, 2)
                        first_price = round(
                            float(listing_price) * profile["sale_factor"], 2
                        )
                        second_price = round(
                            float(listing_price) * (0.95 + (index % 3) * 0.025),
                            2,
                        )
                        sold_at = DATES[index] if index < len(DATES) else DATES[-1]
                        cursor.execute(
                            """
                            INSERT INTO harvest_sales (
                                harvest_id, quantity_kg, price_per_kg, gross_amount_rwf,
                                sold_at
                            )
                            VALUES (
                                :harvest_id, :quantity, :price,
                                ROUND(:quantity * :price, 2),
                                :sold_at
                            )
                            """,
                            {
                                "harvest_id": harvest_id,
                                "quantity": first_quantity,
                                "price": first_price,
                                "sold_at": datetime.combine(
                                    sold_at + timedelta(days=15),
                                    datetime.min.time(),
                                ),
                            },
                        )
                        cursor.execute(
                            """
                            INSERT INTO harvest_sales (
                                harvest_id, quantity_kg, price_per_kg, gross_amount_rwf,
                                sold_at
                            )
                            VALUES (
                                :harvest_id, :quantity, :price,
                                ROUND(:quantity * :price, 2),
                                :sold_at
                            )
                            """,
                            {
                                "harvest_id": harvest_id,
                                "quantity": second_quantity,
                                "price": second_price,
                                "sold_at": datetime.combine(
                                    sold_at + timedelta(days=45),
                                    datetime.min.time(),
                                ),
                            },
                        )
                connection.commit()
                print(profile["name"], "- peak history updated.")
    finally:
        connection.close()


if __name__ == "__main__":
    seed()
