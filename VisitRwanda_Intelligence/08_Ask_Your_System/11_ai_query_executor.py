
"""
VisitRwanda Intelligence
Ask Your System - AI Query Executor

Features:
1. Connects using the restricted VR_AI Oracle account.
2. Supports PowerShell and Streamlit password input.
3. Validates SQL before execution.
4. Uses read-only Oracle transactions.
5. Queries only approved AI views.
6. Limits displayed results to 100 rows.
7. Never modifies existing tourism records.
"""

import getpass
import importlib.util
from pathlib import Path

import oracledb


# ------------------------------------------------------------
# 1. LOAD THE SQL SECURITY VALIDATOR
# ------------------------------------------------------------

CURRENT_FOLDER = Path(__file__).resolve().parent

security_path = CURRENT_FOLDER / "10_ai_sql_security.py"

spec = importlib.util.spec_from_file_location(
    "ai_sql_security",
    security_path
)

security_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(security_module)

validate_ai_sql = security_module.validate_ai_sql


# ------------------------------------------------------------
# 2. ORACLE CONNECTION SETTINGS
# ------------------------------------------------------------

DB_USERNAME = "VR_AI"
DB_DSN = "localhost:1521/XEPDB1"

MAX_ROWS = 100


def connect_to_oracle(password=None):
    """
    Connect using the restricted VR_AI account.

    If a password is supplied, use it directly.
    Otherwise, request it securely in the terminal.

    This supports both PowerShell and Streamlit.
    """

    if password is None:
        password = getpass.getpass(
            "Enter your VR_AI Oracle password: "
        )

    connection = oracledb.connect(
        user=DB_USERNAME,
        password=password,
        dsn=DB_DSN
    )

    return connection


# ------------------------------------------------------------
# 3. EXECUTE A VALIDATED READ-ONLY QUERY
# ------------------------------------------------------------

def execute_ai_query(connection, sql_query):

    # Validate SQL before sending it to Oracle.
    approved, message = validate_ai_sql(sql_query)

    if not approved:
        raise ValueError(
            f"SQL rejected: {message}"
        )

    cursor = connection.cursor()

    try:

        # Start a read-only Oracle transaction.
        cursor.execute(
            "SET TRANSACTION READ ONLY"
        )

        # Execute the validated query.
        cursor.execute(sql_query)

        # Retrieve column names.
        columns = [
            description[0]
            for description in cursor.description
        ]

        # Fetch at most 100 rows.
        rows = cursor.fetchmany(MAX_ROWS)

        # Check whether more rows exist.
        extra_row = cursor.fetchone()

        result = {
            "columns": columns,
            "rows": rows,
            "truncated": extra_row is not None,
            "message": "Query executed successfully."
        }

        return result

    finally:

        cursor.close()

        # End the read-only transaction.
        connection.rollback()


# ------------------------------------------------------------
# 4. DISPLAY QUERY RESULTS
# ------------------------------------------------------------

def display_results(result):

    print("\nQUERY RESULTS")
    print("=" * 60)

    print(
        "Columns:",
        ", ".join(result["columns"])
    )

    print("-" * 60)

    for row in result["rows"]:
        print(row)

    print("-" * 60)

    print(
        "Rows displayed:",
        len(result["rows"])
    )

    if result["truncated"]:

        print(
            f"Only the first {MAX_ROWS} rows are displayed."
        )

    print(result["message"])


# ------------------------------------------------------------
# 5. TEST QUERY
# ------------------------------------------------------------

def main():

    test_query = """
        SELECT
            VISIT_YEAR,
            TOTAL_VISITORS
        FROM VR_INTELLIGENCE.AI_VISITOR_STATISTICS_V
        ORDER BY VISIT_YEAR DESC
    """

    print("VISITRWANDA INTELLIGENCE")
    print("AI QUERY EXECUTOR")
    print("=" * 60)

    connection = None

    try:

        # Connect using VR_AI.
        connection = connect_to_oracle()

        print(
            "\nSuccessfully connected using VR_AI."
        )

        # Execute the approved query.
        result = execute_ai_query(
            connection,
            test_query
        )

        # Display actual Oracle results.
        display_results(result)

    except ValueError as error:

        print("\nQUERY REJECTED")
        print(error)

    except oracledb.Error as error:

        print("\nORACLE EXECUTION FAILED")
        print(error)

    except Exception as error:

        print("\nEXECUTION FAILED")
        print(error)

    finally:

        if connection is not None:

            connection.close()

            print(
                "\nOracle connection closed."
            )


# ------------------------------------------------------------
# 6. PROGRAM ENTRY POINT
# ------------------------------------------------------------

if __name__ == "__main__":
    main()
