
# ============================================================
# RWANDA ELDERLY CARE AND BENEFITS MANAGEMENT SYSTEM
# AI DATA RETRIEVAL MODULE
# ============================================================
# Purpose:
# 1. Connect to Oracle using the RECBMS_AI_USER account.
# 2. Read database configuration from .streamlit/secrets.toml.
# 3. Retrieve information ONLY from approved AI views.
# 4. Prevent the AI from accessing or modifying base tables.
# ============================================================


# ============================================================
# 1. IMPORT REQUIRED LIBRARIES
# ============================================================

import oracledb
import tomllib

from pathlib import Path


# ============================================================
# 2. DATABASE CONFIGURATION
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parents[2]

SECRETS_FILE = PROJECT_ROOT / ".streamlit" / "secrets.toml"


# ============================================================
# 3. APPROVED AI DATABASE VIEWS
# ============================================================
# The AI is allowed to retrieve information only from
# these predefined database views.
#
# No user-provided SQL is executed.
# ============================================================

AI_VIEW_MAPPING = {
    "beneficiaries": "RECBMS_USER.VW_AI_BENEFICIARY_SUMMARY",
    "applications": "RECBMS_USER.VW_AI_APPLICATION_SUMMARY",
    "financial": "RECBMS_USER.VW_AI_FINANCIAL_SUMMARY",
    "food": "RECBMS_USER.VW_AI_FOOD_USAGE_SUMMARY",
    "food_usage": "RECBMS_USER.VW_AI_FOOD_USAGE_SUMMARY",
    "healthcare": "RECBMS_USER.VW_AI_HEALTHCARE_SUMMARY",
    "followups": "RECBMS_USER.VW_AI_FOLLOWUP_SUMMARY",
    "providers": "RECBMS_USER.VW_AI_PROVIDER_SUMMARY",
    "forecast": "RECBMS_USER.VW_AI_DEMAND_FORECAST",
    "demand_forecast": "RECBMS_USER.VW_AI_DEMAND_FORECAST"
}


# ============================================================
# 4. LOAD DATABASE CONFIGURATION
# ============================================================

def load_database_config():

    if not SECRETS_FILE.exists():

        raise FileNotFoundError(
            "The .streamlit/secrets.toml file was not found."
        )

    with open(SECRETS_FILE, "rb") as file:

        secrets = tomllib.load(file)

    if "oracle" not in secrets:

        raise KeyError(
            "The [oracle] configuration is missing "
            "from secrets.toml."
        )

    config = secrets["oracle"]

    required_fields = [
        "user",
        "password",
        "host",
        "port",
        "service_name"
    ]

    missing_fields = [
        field
        for field in required_fields
        if field not in config
    ]

    if missing_fields:

        raise KeyError(
            "Missing Oracle configuration fields: "
            + ", ".join(missing_fields)
        )

    if config["user"].upper() != "RECBMS_AI_USER":

        raise ValueError(
            "The AI retrieval module must connect "
            "using RECBMS_AI_USER."
        )

    return config


# ============================================================
# 5. CONNECT TO ORACLE
# ============================================================

def get_ai_connection():

    config = load_database_config()

    # Build the Oracle connection string using
    # host, port and service_name from secrets.toml.

    dsn = oracledb.makedsn(
        config["host"],
        int(config["port"]),
        service_name=config["service_name"]
    )

    connection = oracledb.connect(
        user=config["user"],
        password=config["password"],
        dsn=dsn
    )

    return connection


# ============================================================
# 6. RETRIEVE DATA FROM ONE APPROVED VIEW
# ============================================================

def retrieve_view_data(category):

    category = category.lower().strip()

    if category not in AI_VIEW_MAPPING:

        raise ValueError(
            f"Unsupported AI data category: {category}"
        )

    view_name = AI_VIEW_MAPPING[category]

    connection = None
    cursor = None

    try:

        connection = get_ai_connection()

        cursor = connection.cursor()

        # Only predefined view names are allowed here.

        cursor.execute(
            f"SELECT * FROM {view_name}"
        )

        column_names = [
            column[0]
            for column in cursor.description
        ]

        rows = cursor.fetchall()

        results = []

        for row in rows:

            results.append(
                dict(zip(column_names, row))
            )

        return results

    finally:

        if cursor is not None:

            cursor.close()

        if connection is not None:

            connection.close()


# ============================================================
# 7. RETRIEVE ALL APPROVED AI DATA
# ============================================================

def retrieve_all_ai_data():

    all_data = {}

    for category in AI_VIEW_MAPPING:

        all_data[category] = retrieve_view_data(
            category
        )

    return all_data


# ============================================================
# 8. TEST AI DATABASE CONNECTION
# ============================================================

def test_ai_connection():

    connection = None
    cursor = None

    try:

        connection = get_ai_connection()

        cursor = connection.cursor()

        cursor.execute(
            """
            SELECT
                USER AS CONNECTED_USER,
                SYS_CONTEXT(
                    'USERENV',
                    'CURRENT_SCHEMA'
                ) AS CURRENT_SCHEMA,
                SYS_CONTEXT(
                    'USERENV',
                    'SERVICE_NAME'
                ) AS SERVICE_NAME
            FROM DUAL
            """
        )

        result = cursor.fetchone()

        return {
            "status": "SUCCESS",
            "connected_user": result[0],
            "current_schema": result[1],
            "service_name": result[2]
        }

    except Exception as error:

        return {
            "status": "ERROR",
            "message": str(error)
        }

    finally:

        if cursor is not None:

            cursor.close()

        if connection is not None:

            connection.close()


# ============================================================
# 9. VERIFY APPROVED AI VIEWS
# ============================================================

def verify_ai_views():

    results = {}

    for category, view_name in AI_VIEW_MAPPING.items():

        try:

            data = retrieve_view_data(category)

            results[category] = {
                "view": view_name,
                "status": "SUCCESS",
                "rows_retrieved": len(data)
            }

        except Exception as error:

            results[category] = {
                "view": view_name,
                "status": "ERROR",
                "message": str(error)
            }

    return results


# ============================================================
# END OF AI DATA RETRIEVAL MODULE
# ============================================================
