
import os
import oracledb


# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION SYSTEM
# ORACLE READ-ONLY DATA SERVICE
# Author: Manzi Kevin
# ============================================================

DATABASE_OWNER = "COMMODITY_PROJECT"

PRICE_VIEW = (
    f"{DATABASE_OWNER}.VW_AI_MARKET_PRICE_HISTORY"
)

FORECAST_VIEW = (
    f"{DATABASE_OWNER}.VW_AI_FORECAST_RESULTS"
)

ALERT_VIEW = (
    f"{DATABASE_OWNER}.VW_AI_PRICE_ALERTS"
)

SUMMARY_VIEW = (
    f"{DATABASE_OWNER}.VW_AI_SELECTED_MARKET_SUMMARY"
)


# ============================================================
# ORACLE CONNECTION
# ============================================================

def get_connection():
    """Connect using the restricted AI_READONLY account."""

    username = os.getenv("ORACLE_USER")
    password = os.getenv("ORACLE_PASSWORD")
    dsn = os.getenv("ORACLE_DSN")

    if not all([username, password, dsn]):
        raise RuntimeError(
            "Oracle connection environment variables are missing."
        )

    if username.upper() != "AI_READONLY":
        raise RuntimeError(
            "The Oracle service only accepts the AI_READONLY account."
        )

    return oracledb.connect(
        user=username,
        password=password,
        dsn=dsn
    )


# ============================================================
# CONNECTION AND VIEW STATUS
# ============================================================

def get_database_status():
    """Return connection identity and approved view counts."""

    counts = {}

    with get_connection() as connection:
        with connection.cursor() as cursor:

            cursor.execute("SELECT USER FROM DUAL")
            connected_user = cursor.fetchone()[0]

            approved_views = {
                "historical_prices": PRICE_VIEW,
                "forecast_results": FORECAST_VIEW,
                "price_alerts": ALERT_VIEW,
                "selected_market_summary": SUMMARY_VIEW,
            }

            for label, view_name in approved_views.items():
                cursor.execute(
                    f"SELECT COUNT(*) FROM {view_name}"
                )

                counts[label] = cursor.fetchone()[0]

    return {
        "connected": True,
        "connected_user": connected_user,
        "read_only_account": connected_user == "AI_READONLY",
        "view_counts": counts,
    }


# ============================================================
# HISTORICAL PRICE SEARCH
# ============================================================

def search_price_history(
    country=None,
    commodity=None,
    market=None,
    limit=50
):
    """
    Search historical prices using approved filters.

    User-provided values are passed as bind variables.
    The query never accepts arbitrary SQL.
    """

    limit = int(limit)

    if limit < 1 or limit > 100:
        raise ValueError(
            "The result limit must be between 1 and 100."
        )

    conditions = []
    parameters = {}

    if country:
        conditions.append(
            "COUNTRY_ISO3 = :country"
        )
        parameters["country"] = country.strip().upper()

    if commodity:
        conditions.append(
            "UPPER(COMMODITY_NAME) LIKE :commodity"
        )
        parameters["commodity"] = (
            f"%{commodity.strip().upper()}%"
        )

    if market:
        conditions.append(
            "UPPER(MARKET_NAME) LIKE :market"
        )
        parameters["market"] = (
            f"%{market.strip().upper()}%"
        )

    where_clause = ""

    if conditions:
        where_clause = (
            "WHERE " + " AND ".join(conditions)
        )

    sql = f"""
        SELECT
            COUNTRY_ISO3,
            COUNTRY_NAME,
            MARKET_NAME,
            COMMODITY_NAME,
            CATEGORY_NAME,
            OBSERVATION_DATE,
            LOCAL_PRICE,
            USD_PRICE,
            CURRENCY_CODE,
            UNIT_CODE,
            PRICE_TYPE
        FROM {PRICE_VIEW}
        {where_clause}
        ORDER BY OBSERVATION_DATE DESC
        FETCH FIRST {limit} ROWS ONLY
    """

    with get_connection() as connection:
        with connection.cursor() as cursor:

            cursor.execute(sql, parameters)

            column_names = [
                column[0]
                for column in cursor.description
            ]

            results = []

            for record in cursor.fetchall():

                item = dict(zip(column_names, record))

                for key, value in item.items():
                    if hasattr(value, "isoformat"):
                        item[key] = value.isoformat()

                results.append(item)

    return results

# ============================================================
# APPROVED READ-ONLY VIEW SEARCH
# ============================================================

def _read_approved_view(view_name, limit=100):
    """Read rows from one of the approved summary, forecast or alert views.

    The view name is selected only from constants in this module.
    No user-provided SQL or identifiers are accepted.
    """

    allowed_views = {FORECAST_VIEW, ALERT_VIEW, SUMMARY_VIEW}
    if view_name not in allowed_views:
        raise ValueError("The requested Oracle view is not approved.")

    limit = int(limit)
    if limit < 1 or limit > 500:
        raise ValueError("The result limit must be between 1 and 500.")

    sql = f"SELECT * FROM {view_name} FETCH FIRST {limit} ROWS ONLY"

    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(sql)
            column_names = [column[0] for column in cursor.description]
            results = []

            for record in cursor.fetchall():
                item = dict(zip(column_names, record))
                for key, value in item.items():
                    if hasattr(value, "isoformat"):
                        item[key] = value.isoformat()
                results.append(item)

    return results


def search_forecast_results(limit=100):
    """Return stored forecast rows from the approved read-only Oracle view."""
    return _read_approved_view(FORECAST_VIEW, limit=limit)


def search_price_alerts(limit=100):
    """Return stored actionable alert rows from the approved Oracle view."""
    return _read_approved_view(ALERT_VIEW, limit=limit)


def search_selected_market_summary(limit=100):
    """Return selected-market summaries from the approved Oracle read-only view."""
    return _read_approved_view(SUMMARY_VIEW, limit=limit)
