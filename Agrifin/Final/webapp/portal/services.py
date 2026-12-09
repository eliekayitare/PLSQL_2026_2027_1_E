import oracledb
from django.conf import settings

from .db import oracle_error_code

BUSINESS_RULE_MESSAGES = {
    20001: "Your farmer account is inactive. Contact AgriFin support.",
    20002: "The linked farmer account could not be found.",
    20003: "The listing price must be within 20% of the WFP benchmark.",
    20004: "A trusted WFP benchmark is not available for this commodity.",
    20005: "The requested amount exceeds your current 50% loan cap.",
    20006: (
        "Benchmarked harvests are needed in both of the two latest configured "
        "seasons before you can apply."
    ),
    20007: "The interest rate cannot exceed 15%.",
    20009: "Your session or access could not be verified. Please sign in again.",
}


def business_rule_message(error):
    return BUSINESS_RULE_MESSAGES.get(oracle_error_code(error))


def fetch_dashboard(connection, farmer_id):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT COUNT(CASE WHEN status IN ('PENDING', 'APPROVED', 'DISBURSED')
                              THEN 1 END) AS active_loan_count,
                   NVL(SUM(CASE WHEN status IN ('PENDING', 'APPROVED', 'DISBURSED')
                                THEN amount ELSE 0 END), 0) AS active_loan_amount
            FROM loans
            WHERE farmer_id = :farmer_id
            """,
            {"farmer_id": farmer_id},
        )
        active_loan_count, active_loan_amount = cursor.fetchone()

        cursor.execute(
            """
            SELECT NVL(SUM(r.amount_paid), 0)
            FROM repayments r
            JOIN loans l ON l.loan_id = r.loan_id
            WHERE l.farmer_id = :farmer_id
            """,
            {"farmer_id": farmer_id},
        )
        total_repaid = cursor.fetchone()[0]

        cursor.execute(
            """
            SELECT h.harvest_id, c.commodity_name, h.harvest_date,
                   h.quantity_kg, h.listing_price, h.wfp_benchmark_price,
                   h.season_code, h.verification_status
            FROM harvests h
            JOIN commodities c ON c.commodity_id = h.commodity_id
            WHERE h.farmer_id = :farmer_id
            ORDER BY h.harvest_date DESC, h.harvest_id DESC
            FETCH FIRST 5 ROWS ONLY
            """,
            {"farmer_id": farmer_id},
        )
        recent_harvests = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT loan_id, amount, interest_rate, status, applied_at,
                   approved_at, reviewed_by, reviewed_at, review_notes,
                   disbursed_at
            FROM loans
            WHERE farmer_id = :farmer_id
            ORDER BY applied_at DESC, loan_id DESC
            FETCH FIRST 5 ROWS ONLY
            """,
            {"farmer_id": farmer_id},
        )
        recent_loans = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT l.loan_id, r.amount_paid, r.payment_date
            FROM repayments r
            JOIN loans l ON l.loan_id = r.loan_id
            WHERE l.farmer_id = :farmer_id
            ORDER BY r.payment_date DESC, r.repayment_id DESC
            FETCH FIRST 5 ROWS ONLY
            """,
            {"farmer_id": farmer_id},
        )
        recent_repayments = _fetch_dicts(cursor)

        try:
            max_loan = cursor.callfunc(
                "AGRIFIN_UTILS_PKG.FN_CALC_MAX_LOAN",
                oracledb.DB_TYPE_NUMBER,
                [farmer_id],
            )
        except oracledb.DatabaseError as error:
            if oracle_error_code(error) in {20001, 20006}:
                max_loan = None
            else:
                raise

    return {
        "active_loan_count": active_loan_count,
        "active_loan_amount": active_loan_amount,
        "total_repaid": total_repaid,
        "max_loan": max_loan,
        "recent_harvests": recent_harvests,
        "recent_loans": recent_loans,
        "recent_repayments": recent_repayments,
    }


def fetch_market_prices(connection, district_id):
    district_filter = "AND m.district_id = :district_id" if district_id else ""
    parameters = {"district_id": district_id} if district_id else {}
    with connection.cursor() as cursor:
        cursor.execute(
            (
                """
            SELECT commodity_name, unit, market_name, price_rwf, price_date
            FROM (
                SELECT c.commodity_name, c.unit, m.market_name, fp.price_rwf,
                       fp.price_date,
                       ROW_NUMBER() OVER (
                           PARTITION BY fp.commodity_id, fp.market_id
                           ORDER BY fp.price_date DESC, fp.price_id DESC
                       ) AS row_num
                FROM food_prices fp
                JOIN markets m ON m.market_id = fp.market_id
                JOIN commodities c ON c.commodity_id = fp.commodity_id
                WHERE fp.price_type = 'Retail'
                  AND c.unit_type = 'WEIGHT'
                  AND c.is_non_comparable = 'N'
                  AND UPPER(c.unit) = 'KG'
            """
                + district_filter
                + """
            )
            WHERE row_num = 1
            ORDER BY commodity_name, market_name
            FETCH FIRST 50 ROWS ONLY
            """
            ),
            parameters,
        )
        return _fetch_dicts(cursor)


def fetch_forecasts(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT forecast_month, commodity_name, unit, model_name,
                   predicted_price_rwf, training_end_month,
                   holdout_mae_rwf, holdout_rmse_rwf, holdout_mape_pct,
                   holdout_observations, generated_at
            FROM v_ai_maize_predictions
            WHERE generated_at = (
                SELECT MAX(generated_at) FROM v_ai_maize_predictions
            )
            ORDER BY forecast_month, model_name
            """
        )
        return _fetch_dicts(cursor)


def fetch_analytics(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT TO_CHAR(price_month, 'YYYY-MM') AS month_label,
                   median_price_rwf, average_price_rwf, observation_count
            FROM (
                SELECT price_month, median_price_rwf, average_price_rwf,
                       observation_count
                FROM (
                    SELECT TRUNC(fp.price_date, 'MM') AS price_month,
                           ROUND(MEDIAN(fp.price_rwf), 2) AS median_price_rwf,
                           ROUND(AVG(fp.price_rwf), 2) AS average_price_rwf,
                           COUNT(*) AS observation_count
                    FROM food_prices fp
                    JOIN commodities c ON c.commodity_id = fp.commodity_id
                    WHERE fp.commodity_id = 51
                      AND fp.price_type = 'Retail'
                      AND c.unit_type = 'WEIGHT'
                      AND c.is_non_comparable = 'N'
                      AND UPPER(c.unit) = 'KG'
                    GROUP BY TRUNC(fp.price_date, 'MM')
                    ORDER BY price_month DESC
                )
                WHERE ROWNUM <= 24
            )
            ORDER BY price_month
            """
        )
        monthly_prices = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT province_name, median_price_rwf, average_price_rwf,
                   observation_count
            FROM v_ai_food_prices
            WHERE commodity_name = (
                      SELECT commodity_name
                      FROM commodities
                      WHERE commodity_id = 51
                  )
              AND price_type = 'Retail'
              AND price_month = (
                  SELECT MAX(price_month)
                  FROM v_ai_food_prices
                  WHERE commodity_name = (
                      SELECT commodity_name
                      FROM commodities
                      WHERE commodity_id = 51
                  )
                    AND price_type = 'Retail'
              )
            ORDER BY median_price_rwf DESC
            """
        )
        province_prices = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT flag_reason, COUNT(*) AS flagged_rows
            FROM price_outliers_log
            GROUP BY flag_reason
            ORDER BY flagged_rows DESC, flag_reason
            FETCH FIRST 8 ROWS ONLY
            """
        )
        outlier_summary = _fetch_dicts(cursor)

    return {
        "monthly_prices": monthly_prices,
        "province_prices": province_prices,
        "outlier_summary": outlier_summary,
    }


def fetch_officer_dashboard(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT COUNT(*) AS pending_loan_count,
                   NVL(SUM(amount), 0) AS pending_loan_amount
            FROM loans
            WHERE status = 'PENDING'
            """
        )
        loan_summary = _fetch_dicts(cursor)[0]

        cursor.execute(
            """
            SELECT l.loan_id, f.farmer_id, f.name AS farmer_name, l.amount,
                   l.interest_rate, l.applied_at
            FROM loans l
            JOIN farmers f ON f.farmer_id = l.farmer_id
            WHERE l.status = 'PENDING'
            ORDER BY l.applied_at, l.loan_id
            FETCH FIRST 20 ROWS ONLY
            """
        )
        pending_loans = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT l.loan_id, f.name AS farmer_name, l.amount,
                   l.interest_rate, l.approved_at
            FROM loans l
            JOIN farmers f ON f.farmer_id = l.farmer_id
            WHERE l.status = 'APPROVED'
            ORDER BY l.approved_at, l.loan_id
            FETCH FIRST 20 ROWS ONLY
            """
        )
        approved_loans = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT h.harvest_id, f.farmer_id, f.name AS farmer_name,
                   c.commodity_name, h.harvest_date, h.quantity_kg,
                   h.listing_price, h.wfp_benchmark_price, h.deviation_flag
            FROM harvests h
            JOIN farmers f ON f.farmer_id = h.farmer_id
            JOIN commodities c ON c.commodity_id = h.commodity_id
            WHERE h.verification_status = 'PENDING'
            ORDER BY h.harvest_date DESC, h.harvest_id DESC
            FETCH FIRST 20 ROWS ONLY
            """
        )
        pending_harvests = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT h.harvest_id, f.farmer_id, f.name AS farmer_name,
                   c.commodity_name, h.harvest_date, h.listing_price,
                   h.wfp_benchmark_price, h.deviation_flag,
                   h.verification_status
            FROM harvests h
            JOIN farmers f ON f.farmer_id = h.farmer_id
            JOIN commodities c ON c.commodity_id = h.commodity_id
            WHERE h.deviation_flag = 'Y'
            ORDER BY h.harvest_date DESC, h.harvest_id DESC
            FETCH FIRST 20 ROWS ONLY
            """
        )
        flagged_harvests = _fetch_dicts(cursor)

    return {
        "loan_summary": loan_summary,
        "pending_loans": pending_loans,
        "approved_loans": approved_loans,
        "pending_harvests": pending_harvests,
        "flagged_harvests": flagged_harvests,
    }


def fetch_admin_overview(connection):
    expected_objects = (
        "AGRIFIN_AUTH_PKG",
        "AGRIFIN_UTILS_PKG",
        "AGRIFIN_WORKFLOW_PKG",
        "AGRIFIN_ADMIN_PKG",
        "AGRIFIN_AUDIT_PKG",
        "AGRIFIN_EXCEPTIONS_PKG",
        "TRG_VALIDATE_HARVEST_PRICE",
        "TRG_VALIDATE_LOAN_CAP",
        "TRG_VALIDATE_LOAN_RATE",
        "TRG_GUARD_HARVEST_VERIFICATION",
        "TRG_GUARD_LOAN_WORKFLOW",
        "TRG_AUDIT_FARMERS",
        "TRG_AUDIT_HARVESTS",
        "TRG_AUDIT_LOANS",
        "TRG_AUDIT_REPAYMENTS",
        "TRG_AUDIT_APP_USERS",
        "TRG_AUDIT_APP_ROLES",
        "TRG_AUDIT_APP_USER_ROLES",
        "TRG_AUDIT_APP_SESSIONS",
        "TRG_PROTECT_TRANSACTION_AUDIT",
    )
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT
                (SELECT COUNT(*) FROM farmers) AS farmer_count,
                (SELECT COUNT(*) FROM loans) AS loan_count,
                (SELECT COUNT(*) FROM harvests) AS harvest_count,
                (SELECT COUNT(*) FROM repayments) AS repayment_count,
                (SELECT COUNT(*) FROM food_prices) AS food_price_count,
                (SELECT COUNT(*) FROM transaction_audit) AS audit_count,
                (SELECT COUNT(*) FROM app_users) AS app_user_count,
                (SELECT COUNT(*) FROM app_users WHERE status = 'ACTIVE')
                    AS active_login_count
            FROM dual
            """
        )
        totals = _fetch_dicts(cursor)[0]

        cursor.execute(
            """
            SELECT r.role_name,
                   COUNT(DISTINCT CASE
                       WHEN u.status = 'ACTIVE' AND ur.is_active = 'Y'
                       THEN u.app_user_id
                   END) AS active_user_count
            FROM app_roles r
            LEFT JOIN app_user_roles ur ON ur.role_id = r.role_id
            LEFT JOIN app_users u ON u.app_user_id = ur.app_user_id
            GROUP BY r.role_name
            ORDER BY r.role_name
            """
        )
        role_counts = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT owner, object_name, object_type, status
            FROM all_objects
            WHERE owner = :schema_owner
              AND object_name IN (
                'AGRIFIN_AUTH_PKG', 'AGRIFIN_UTILS_PKG', 'AGRIFIN_WORKFLOW_PKG',
                'AGRIFIN_ADMIN_PKG', 'AGRIFIN_AUDIT_PKG',
                'AGRIFIN_EXCEPTIONS_PKG', 'TRG_VALIDATE_HARVEST_PRICE',
                'TRG_VALIDATE_LOAN_CAP', 'TRG_VALIDATE_LOAN_RATE',
                'TRG_GUARD_HARVEST_VERIFICATION', 'TRG_GUARD_LOAN_WORKFLOW',
                'TRG_AUDIT_FARMERS', 'TRG_AUDIT_HARVESTS', 'TRG_AUDIT_LOANS',
                'TRG_AUDIT_REPAYMENTS', 'TRG_AUDIT_APP_USERS',
                'TRG_AUDIT_APP_ROLES', 'TRG_AUDIT_APP_USER_ROLES',
                'TRG_AUDIT_APP_SESSIONS', 'TRG_PROTECT_TRANSACTION_AUDIT'
            )
            ORDER BY object_type, object_name
            """,
            {"schema_owner": settings.ORACLE_SCHEMA_OWNER},
        )
        objects = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT owner, name, type, line, position, text
            FROM all_errors
            WHERE owner = :schema_owner
              AND name IN (
                'AGRIFIN_AUTH_PKG', 'AGRIFIN_UTILS_PKG', 'AGRIFIN_WORKFLOW_PKG',
                'AGRIFIN_ADMIN_PKG', 'AGRIFIN_AUDIT_PKG',
                'AGRIFIN_EXCEPTIONS_PKG', 'TRG_VALIDATE_HARVEST_PRICE',
                'TRG_VALIDATE_LOAN_CAP', 'TRG_VALIDATE_LOAN_RATE',
                'TRG_GUARD_HARVEST_VERIFICATION', 'TRG_GUARD_LOAN_WORKFLOW',
                'TRG_AUDIT_FARMERS', 'TRG_AUDIT_HARVESTS', 'TRG_AUDIT_LOANS',
                'TRG_AUDIT_REPAYMENTS', 'TRG_AUDIT_APP_USERS',
                'TRG_AUDIT_APP_ROLES', 'TRG_AUDIT_APP_USER_ROLES',
                'TRG_AUDIT_APP_SESSIONS', 'TRG_PROTECT_TRANSACTION_AUDIT'
            )
            ORDER BY name, sequence
            """,
            {"schema_owner": settings.ORACLE_SCHEMA_OWNER},
        )
        errors = _fetch_dicts(cursor)

        cursor.execute(
            """
            SELECT audit_id, table_name, action, changed_by, changed_at
            FROM transaction_audit
            ORDER BY audit_id DESC
            FETCH FIRST 20 ROWS ONLY
            """
        )
        recent_audit = _fetch_dicts(cursor)

    by_name = {}
    for item in objects:
        by_name.setdefault(item["object_name"], []).append(item)
    missing_objects = [
        name
        for name in expected_objects
        if name not in by_name
        or any(item["status"] != "VALID" for item in by_name[name])
    ]
    return {
        "totals": totals,
        "role_counts": role_counts,
        "objects": objects,
        "errors": errors,
        "recent_audit": recent_audit,
        "missing_or_invalid_objects": missing_objects,
    }


def fetch_report(connection, report_name, farmer_id=None):
    farmer_filter = " AND h.farmer_id = :farmer_id" if farmer_id is not None else ""
    loan_filter = " AND l.farmer_id = :farmer_id" if farmer_id is not None else ""
    repayment_filter = (
        " AND l.farmer_id = :farmer_id" if farmer_id is not None else ""
    )
    parameters = {"farmer_id": farmer_id} if farmer_id is not None else {}

    queries = {
        "harvests": (
            """
            SELECT h.harvest_id, h.farmer_id, f.name AS farmer_name,
                   c.commodity_name, h.season_code, h.harvest_date,
                   h.quantity_kg, h.listing_price, h.wfp_benchmark_price,
                   h.deviation_flag, h.verification_status
            FROM harvests h
            JOIN farmers f ON f.farmer_id = h.farmer_id
            JOIN commodities c ON c.commodity_id = h.commodity_id
            WHERE 1 = 1
            """
            + farmer_filter
            + " ORDER BY h.harvest_date DESC, h.harvest_id DESC "
            "FETCH FIRST 10000 ROWS ONLY"
        ),
        "loans": (
            """
            SELECT l.loan_id, l.farmer_id, f.name AS farmer_name, l.amount,
                   l.interest_rate, l.status, l.applied_at, l.approved_at,
                   l.reviewed_by, l.reviewed_at, l.review_notes, l.disbursed_at
            FROM loans l
            JOIN farmers f ON f.farmer_id = l.farmer_id
            WHERE 1 = 1
            """
            + loan_filter
            + " ORDER BY l.applied_at DESC, l.loan_id DESC "
            "FETCH FIRST 10000 ROWS ONLY"
        ),
        "repayments": (
            """
            SELECT r.repayment_id, l.loan_id, l.farmer_id, f.name AS farmer_name,
                   r.amount_paid, r.payment_date, r.paid_at
            FROM repayments r
            JOIN loans l ON l.loan_id = r.loan_id
            JOIN farmers f ON f.farmer_id = l.farmer_id
            WHERE 1 = 1
            """
            + repayment_filter
            + " ORDER BY r.payment_date DESC, r.repayment_id DESC "
            "FETCH FIRST 10000 ROWS ONLY"
        ),
    }
    if report_name not in queries:
        raise ValueError("Unsupported report type.")
    with connection.cursor() as cursor:
        cursor.execute(queries[report_name], parameters)
        return cursor.description, cursor.fetchall()


def fetch_farmer_assistant_context(connection, principal):
    summary = fetch_dashboard(connection, principal["farmer_id"])
    return {
        "farmer": {
            "name": principal.get("farmer_name"),
            "district": principal.get("district_name"),
            "status": principal.get("farmer_status"),
        },
        "summary": {
            "active_loan_count": summary["active_loan_count"],
            "active_loan_amount_rwf": summary["active_loan_amount"],
            "total_repaid_rwf": summary["total_repaid"],
            "maximum_loan_rwf": summary["max_loan"],
        },
        "recent_harvests": summary["recent_harvests"],
        "recent_loans": summary["recent_loans"],
        "recent_repayments": summary["recent_repayments"],
        "district_market_prices": fetch_market_prices(
            connection,
            principal.get("district_id"),
        ),
        "latest_maize_forecasts": fetch_forecasts(connection),
    }


def fetch_harvest_form_options(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT commodity_id, commodity_name
            FROM commodities
            WHERE unit_type = 'WEIGHT'
              AND is_non_comparable = 'N'
              AND UPPER(unit) = 'KG'
            ORDER BY commodity_name
            """
        )
        commodities = _fetch_dicts(cursor)
        cursor.execute(
            """
            SELECT season_code
            FROM harvest_seasons
            WHERE TRUNC(SYSDATE) BETWEEN season_start_date AND season_end_date
            ORDER BY season_start_date DESC
            """
        )
        seasons = [{"season_code": row[0]} for row in cursor.fetchall()]
    return commodities, seasons


def fetch_harvest_benchmark(connection, district_id, commodity_id):
    if district_id is None:
        return None
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT price_rwf, price_date
            FROM (
                SELECT fp.price_rwf, fp.price_date
                FROM food_prices fp
                JOIN markets m ON m.market_id = fp.market_id
                JOIN commodities c ON c.commodity_id = fp.commodity_id
                WHERE m.district_id = :district_id
                  AND fp.commodity_id = :commodity_id
                  AND fp.price_type = 'Retail'
                  AND c.unit_type = 'WEIGHT'
                  AND c.is_non_comparable = 'N'
                  AND UPPER(c.unit) = 'KG'
                ORDER BY fp.price_date DESC, fp.price_id DESC
            )
            WHERE ROWNUM = 1
            """,
            {"district_id": district_id, "commodity_id": commodity_id},
        )
        row = cursor.fetchone()
    if row is None:
        return None
    return {"price_rwf": row[0], "price_date": row[1]}


def harvest_season_contains_date(connection, season_code, harvest_date):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT COUNT(*)
            FROM harvest_seasons
            WHERE season_code = :season_code
              AND :harvest_date BETWEEN season_start_date AND season_end_date
              AND TRUNC(SYSDATE) BETWEEN season_start_date AND season_end_date
            """,
            {"season_code": season_code, "harvest_date": harvest_date},
        )
        return cursor.fetchone()[0] == 1


def create_harvest(connection, principal, data):
    benchmark = fetch_harvest_benchmark(
        connection,
        principal["district_id"],
        int(data["commodity_id"]),
    )
    if benchmark is None:
        raise LookupError(
            "No comparable per-kg WFP retail price is available in your district."
        )
    if not harvest_season_contains_date(
        connection, data["season_code"], data["harvest_date"]
    ):
        raise LookupError("Choose a harvest date within the current season.")

    try:
        with connection.cursor() as cursor:
            harvest_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
            cursor.callproc(
                "AGRIFIN_UTILS_PKG.CREATE_HARVEST",
                [
                    principal["farmer_id"],
                    int(data["commodity_id"]),
                    data["season_code"],
                    data["harvest_date"],
                    data["quantity_kg"],
                    data["listing_price"],
                    benchmark["price_rwf"],
                    harvest_id_var,
                ],
            )
            harvest_id = harvest_id_var.getvalue()
        connection.commit()
    except oracledb.DatabaseError:
        connection.rollback()
        raise
    return harvest_id, benchmark


def apply_for_loan(connection, principal, data):
    with connection.cursor() as cursor:
        loan_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
        try:
            cursor.callproc(
                "AGRIFIN_UTILS_PKG.APPLY_FOR_LOAN",
                [
                    principal["farmer_id"],
                    data["amount"],
                    data["interest_rate"],
                    loan_id_var,
                ],
            )
            connection.commit()
        except oracledb.DatabaseError:
            connection.rollback()
            raise
        return loan_id_var.getvalue()


def review_loan(connection, loan_id, decision, notes):
    _call_workflow(connection, "REVIEW_LOAN", [loan_id, decision, notes])


def disburse_loan(connection, loan_id):
    _call_workflow(connection, "DISBURSE_LOAN", [loan_id])


def verify_harvest(connection, harvest_id, decision, notes):
    _call_workflow(connection, "VERIFY_HARVEST", [harvest_id, decision, notes])


def record_repayment(connection, loan_id, amount_paid, payment_date):
    with connection.cursor() as cursor:
        repayment_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
        try:
            cursor.callproc(
                "AGRIFIN_WORKFLOW_PKG.RECORD_REPAYMENT",
                [loan_id, amount_paid, payment_date, repayment_id_var],
            )
            connection.commit()
        except oracledb.DatabaseError:
            connection.rollback()
            raise
        return repayment_id_var.getvalue()


def fetch_admin_users(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT u.app_user_id, u.username, u.farmer_id, u.status,
                   LISTAGG(
                       r.role_name || CASE WHEN ur.is_active = 'Y'
                                           THEN '' ELSE ' (inactive)' END,
                       ', '
                   ) WITHIN GROUP (ORDER BY r.role_name) AS roles,
                   u.created_at
            FROM app_users u
            LEFT JOIN app_user_roles ur ON ur.app_user_id = u.app_user_id
            LEFT JOIN app_roles r ON r.role_id = ur.role_id
            GROUP BY u.app_user_id, u.username, u.farmer_id, u.status,
                     u.created_at
            ORDER BY u.created_at DESC, u.app_user_id DESC
            FETCH FIRST 200 ROWS ONLY
            """
        )
        return _fetch_dicts(cursor)


def fetch_admin_options(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT f.farmer_id, f.name, f.district_id, d.district_name
            FROM farmers f
            LEFT JOIN districts d ON d.district_id = f.district_id
            WHERE f.status = 'ACTIVE'
              AND NOT EXISTS (
                  SELECT 1 FROM app_users u WHERE u.farmer_id = f.farmer_id
              )
            ORDER BY f.name, f.farmer_id
            FETCH FIRST 500 ROWS ONLY
            """
        )
        farmers_without_login = _fetch_dicts(cursor)
        cursor.execute(
            "SELECT district_id, district_name FROM districts ORDER BY district_name"
        )
        districts = _fetch_dicts(cursor)
    return {"farmers_without_login": farmers_without_login, "districts": districts}


def fetch_disbursed_loans(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT l.loan_id, f.name AS farmer_name, l.amount, l.interest_rate,
                   l.disbursed_at
            FROM loans l
            JOIN farmers f ON f.farmer_id = l.farmer_id
            WHERE l.status = 'DISBURSED'
            ORDER BY l.disbursed_at DESC, l.loan_id DESC
            FETCH FIRST 200 ROWS ONLY
            """
        )
        return _fetch_dicts(cursor)


def fetch_approved_loans(connection):
    with connection.cursor() as cursor:
        cursor.execute(
            """
            SELECT l.loan_id, f.name AS farmer_name, l.amount,
                   l.interest_rate, l.approved_at
            FROM loans l
            JOIN farmers f ON f.farmer_id = l.farmer_id
            WHERE l.status = 'APPROVED'
            ORDER BY l.approved_at, l.loan_id
            FETCH FIRST 200 ROWS ONLY
            """
        )
        return _fetch_dicts(cursor)


def create_app_user(connection, username, password_hash, farmer_id, role_name):
    with connection.cursor() as cursor:
        app_user_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
        try:
            cursor.callproc(
                "AGRIFIN_ADMIN_PKG.CREATE_APP_USER",
                [username, password_hash, farmer_id, role_name, app_user_id_var],
            )
            connection.commit()
        except oracledb.DatabaseError:
            connection.rollback()
            raise
        return app_user_id_var.getvalue()


def create_farmer_account(
    connection, name, district_id, username, password_hash
):
    with connection.cursor() as cursor:
        farmer_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
        app_user_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)
        try:
            cursor.callproc(
                "AGRIFIN_ADMIN_PKG.CREATE_FARMER_ACCOUNT",
                [
                    name,
                    district_id,
                    username,
                    password_hash,
                    farmer_id_var,
                    app_user_id_var,
                ],
            )
            connection.commit()
        except oracledb.DatabaseError:
            connection.rollback()
            raise
        return farmer_id_var.getvalue(), app_user_id_var.getvalue()


def set_user_status(connection, app_user_id, status):
    _call_admin(connection, "SET_USER_STATUS", [app_user_id, status])


def set_user_role(connection, app_user_id, role_name, is_active):
    _call_admin(connection, "SET_USER_ROLE", [app_user_id, role_name, is_active])


def _call_workflow(connection, procedure, parameters):
    with connection.cursor() as cursor:
        try:
            cursor.callproc(f"AGRIFIN_WORKFLOW_PKG.{procedure}", parameters)
            connection.commit()
        except oracledb.DatabaseError:
            connection.rollback()
            raise


def _call_admin(connection, procedure, parameters):
    with connection.cursor() as cursor:
        try:
            cursor.callproc(f"AGRIFIN_ADMIN_PKG.{procedure}", parameters)
            connection.commit()
        except oracledb.DatabaseError:
            connection.rollback()
            raise


def _fetch_dicts(cursor):
    columns = [column[0].lower() for column in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]
