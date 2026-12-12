
"""
VisitRwanda Intelligence
Ask Your System - Enhanced SQL Security

Allows read-only SELECT queries using only the six
approved AI views in the VR_INTELLIGENCE schema.
"""

import importlib.util
from pathlib import Path

import sqlglot
from sqlglot import exp


# ------------------------------------------------------------
# 1. LOAD APPROVED AI VIEWS
# ------------------------------------------------------------

CURRENT_FOLDER = Path(__file__).resolve().parent

catalog_path = CURRENT_FOLDER / "09_ai_view_catalog.py"

spec = importlib.util.spec_from_file_location(
    "ai_view_catalog",
    catalog_path
)

catalog_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(catalog_module)

ALLOWED_AI_VIEWS = catalog_module.ALLOWED_AI_VIEWS

ALLOWED_SCHEMA = "VR_INTELLIGENCE"


# ------------------------------------------------------------
# 2. APPROVED SQL FUNCTIONS
# ------------------------------------------------------------

ALLOWED_FUNCTIONS = {
    "COUNT",
    "SUM",
    "AVG",
    "MIN",
    "MAX",
    "ROUND",
    "NVL",
    "COALESCE",
    "TO_CHAR",
    "TO_NUMBER",
    "TRUNC",
    "CAST",
}


# ------------------------------------------------------------
# 3. FORBIDDEN SQL STRUCTURES
# ------------------------------------------------------------

FORBIDDEN_NODES = [
    getattr(exp, name)
    for name in ("Lock", "Into", "Command", "Procedure")
    if hasattr(exp, name)
]


# ------------------------------------------------------------
# 4. SQL VALIDATION FUNCTION
# ------------------------------------------------------------

def validate_ai_sql(sql_query: str) -> tuple[bool, str]:

    if not sql_query or not sql_query.strip():
        return False, "The SQL query is empty."

    try:

        statements = sqlglot.parse(
            sql_query,
            read="oracle"
        )

        if len(statements) != 1 or statements[0] is None:
            return False, "Only one SQL statement is permitted."

        parsed_query = statements[0]

        # Only SELECT queries are permitted.
        if not isinstance(parsed_query, exp.Select):
            return False, "Only SELECT queries are permitted."

        # Reject nested queries.
        if parsed_query.find(exp.Subquery):
            return False, "Nested queries are not permitted."

        # Reject Common Table Expressions.
        if parsed_query.find(exp.With):
            return False, "Common table expressions are not permitted."

        # Reject locking, INTO and procedural structures.
        for node_type in FORBIDDEN_NODES:

            if parsed_query.find(node_type):
                return False, "Unsafe SQL operation detected."

        # Check referenced tables and views.
        referenced_objects = list(
            parsed_query.find_all(exp.Table)
        )

        if not referenced_objects:
            return False, "The query must use an approved AI view."

        for table in referenced_objects:

            object_name = table.name.upper()

            # Reject database-qualified objects.
            if table.catalog:
                return False, (
                    "Database-qualified objects are not permitted."
                )

            # Allow only the approved schema.
            if table.db and table.db.upper() != ALLOWED_SCHEMA:
                return False, "Access denied: unapproved schema."

            # Allow only the six approved views.
            if object_name not in ALLOWED_AI_VIEWS:
                return False, (
                    f"Access denied: {object_name} "
                    "is not an approved AI view."
                )

        # Check SQL function calls.
        for function in parsed_query.find_all(exp.Func):

            function_name = function.sql_name().upper()

            if function_name not in ALLOWED_FUNCTIONS:
                return False, (
                    f"Function {function_name} "
                    "is not approved for AI queries."
                )

        return True, (
            "Query approved. It uses permitted read-only SQL."
        )

    except Exception as error:

        return False, f"SQL validation failed: {error}"


# ------------------------------------------------------------
# 5. SECURITY TESTS
# ------------------------------------------------------------

if __name__ == "__main__":

    test_queries = [

        (
            "Approved visitor query",
            """
            SELECT VISIT_YEAR, TOTAL_VISITORS
            FROM VR_INTELLIGENCE.AI_VISITOR_STATISTICS_V
            """
        ),

        (
            "Approved aggregation",
            """
            SELECT PROVINCE_NAME,
                   SUM(ESTABLISHMENT_COUNT)
            FROM VR_INTELLIGENCE.AI_ESTABLISHMENT_SUMMARY_V
            GROUP BY PROVINCE_NAME
            """
        ),

        (
            "Rejected direct table access",
            """
            SELECT *
            FROM VR_INTELLIGENCE.ESTABLISHMENT
            """
        ),

        (
            "Rejected UPDATE",
            """
            UPDATE VR_INTELLIGENCE.VISITOR_STATISTICS
            SET TOTAL_VISITORS = 0
            """
        ),

        (
            "Rejected DELETE",
            """
            DELETE FROM VR_INTELLIGENCE.PARK_VISITS
            """
        ),

        (
            "Rejected SELECT FOR UPDATE",
            """
            SELECT *
            FROM VR_INTELLIGENCE.AI_VISITOR_STATISTICS_V
            FOR UPDATE
            """
        ),

        (
            "Rejected unapproved function",
            """
            SELECT DBMS_LOCK.SLEEP(10)
            FROM VR_INTELLIGENCE.AI_VISITOR_STATISTICS_V
            """
        ),

        (
            "Rejected multiple statements",
            """
            SELECT *
            FROM VR_INTELLIGENCE.AI_VISITOR_STATISTICS_V;

            DELETE FROM VR_INTELLIGENCE.PARK_VISITS
            """
        ),

    ]

    print("VISITRWANDA INTELLIGENCE")
    print("ENHANCED AI SQL SECURITY TESTS")
    print("=" * 60)

    for test_name, query in test_queries:

        approved, message = validate_ai_sql(query)

        status = "APPROVED" if approved else "REJECTED"

        print(f"\nTest: {test_name}")
        print(f"Result: {status}")
        print(f"Reason: {message}")

    print("\n" + "=" * 60)
    print("SECURITY TESTS COMPLETED")
