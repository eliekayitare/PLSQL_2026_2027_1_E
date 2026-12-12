
"""
VisitRwanda Intelligence
Ask Your System - Natural Language Question Processor

Converts supported tourism questions into approved SQL.
Uses the existing SQL validator and Oracle query executor.
"""

import importlib.util
import re
from pathlib import Path


# ------------------------------------------------------------
# 1. LOAD EXISTING PROJECT MODULES
# ------------------------------------------------------------

CURRENT_FOLDER = Path(__file__).resolve().parent


def load_module(module_name, filename):

    file_path = CURRENT_FOLDER / filename

    spec = importlib.util.spec_from_file_location(
        module_name,
        file_path
    )

    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)

    return module


security_module = load_module(
    "ai_sql_security",
    "10_ai_sql_security.py"
)

executor_module = load_module(
    "ai_query_executor",
    "11_ai_query_executor.py"
)

validate_ai_sql = security_module.validate_ai_sql
execute_ai_query = executor_module.execute_ai_query
connect_to_oracle = executor_module.connect_to_oracle


# ------------------------------------------------------------
# 2. APPROVED SQL QUERY TEMPLATES
# ------------------------------------------------------------

VIEW_PREFIX = "VR_INTELLIGENCE."


def generate_sql(question):

    question = question.lower().strip()

    if not question:
        return None, "Please enter a question."

    # --------------------------------------------------------
    # QUESTION 1: Highest visitor year
    # --------------------------------------------------------

    if (
        ("visitor" in question or "tourist" in question)
        and any(word in question for word in
                ["highest", "most", "maximum", "greatest"])
    ):

        sql = f"""
            SELECT
                VISIT_YEAR,
                TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
            ORDER BY TOTAL_VISITORS DESC
            FETCH FIRST 1 ROW ONLY
        """

        return sql, "Finding the year with the highest visitor count."

    # --------------------------------------------------------
    # QUESTION 2: Lowest visitor year
    # --------------------------------------------------------

    if (
        ("visitor" in question or "tourist" in question)
        and any(word in question for word in
                ["lowest", "least", "minimum", "fewest"])
    ):

        sql = f"""
            SELECT
                VISIT_YEAR,
                TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
            ORDER BY TOTAL_VISITORS ASC
            FETCH FIRST 1 ROW ONLY
        """

        return sql, "Finding the year with the lowest visitor count."

    # --------------------------------------------------------
    # QUESTION 3: Visitors in a particular year
    # --------------------------------------------------------

    if "visitor" in question or "tourist" in question:

        year_match = re.search(r"\b(20\d{2})\b", question)

        if year_match:

            year = int(year_match.group(1))

            sql = f"""
                SELECT
                    VISIT_YEAR,
                    TOTAL_VISITORS
                FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
                WHERE VISIT_YEAR = {year}
            """

            return sql, f"Finding visitor statistics for {year}."

    # --------------------------------------------------------
    # QUESTION 4: Annual visitor trend
    # --------------------------------------------------------

    if (
        ("visitor" in question or "tourist" in question)
        and any(word in question for word in
                ["trend", "over time", "annually", "each year"])
    ):

        sql = f"""
            SELECT
                VISIT_YEAR,
                TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
            ORDER BY VISIT_YEAR
        """

        return sql, "Retrieving the annual visitor trend."

    # --------------------------------------------------------
    # QUESTION 5: Establishments by province
    # --------------------------------------------------------

    if "establishment" in question and "province" in question:

        if any(word in question for word in
               ["highest", "most", "top", "largest"]):

            sql = f"""
                SELECT
                    PROVINCE_NAME,
                    SUM(ESTABLISHMENT_COUNT) AS TOTAL_ESTABLISHMENTS
                FROM {VIEW_PREFIX}AI_ESTABLISHMENT_SUMMARY_V
                GROUP BY PROVINCE_NAME
                ORDER BY TOTAL_ESTABLISHMENTS DESC
                FETCH FIRST 1 ROW ONLY
            """

            return sql, "Finding the province with the most establishments."

        sql = f"""
            SELECT
                PROVINCE_NAME,
                SUM(ESTABLISHMENT_COUNT) AS TOTAL_ESTABLISHMENTS
            FROM {VIEW_PREFIX}AI_ESTABLISHMENT_SUMMARY_V
            GROUP BY PROVINCE_NAME
            ORDER BY TOTAL_ESTABLISHMENTS DESC
        """

        return sql, "Retrieving establishment counts by province."

    # --------------------------------------------------------
    # QUESTION 6: National park visits
    # --------------------------------------------------------

    if "park" in question and "visit" in question:

        sql = f"""
            SELECT
                VISIT_YEAR,
                VOLCANOES_VISITORS,
                AKAGERA_VISITORS,
                NYUNGWE_VISITORS,
                TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_PARK_VISITS_V
            ORDER BY VISIT_YEAR DESC
        """

        return sql, "Retrieving annual visits to Rwanda's national parks."

    # --------------------------------------------------------
    # QUESTION 7: Accommodation capacity
    # --------------------------------------------------------

    if "accommodation" in question or "rooms" in question:

        sql = f"""
            SELECT
                CAPACITY_YEAR,
                PROVINCE_NAME,
                CATEGORY,
                SUM(CAPACITY_VALUE) AS TOTAL_CAPACITY
            FROM {VIEW_PREFIX}AI_ACCOMMODATION_CAPACITY_V
            GROUP BY
                CAPACITY_YEAR,
                PROVINCE_NAME,
                CATEGORY
            ORDER BY CAPACITY_YEAR DESC, PROVINCE_NAME
        """

        return sql, "Retrieving accommodation capacity by province and year."

    # --------------------------------------------------------
    # QUESTION 8: Gorilla statistics
    # --------------------------------------------------------

    if "gorilla" in question:

        sql = f"""
            SELECT
                STATISTICS_YEAR,
                METRIC_NAME,
                METRIC_VALUE
            FROM {VIEW_PREFIX}AI_GORILLA_STATISTICS_V
            ORDER BY STATISTICS_YEAR DESC, METRIC_NAME
        """

        return sql, "Retrieving recorded mountain gorilla statistics."

    # --------------------------------------------------------
    # QUESTION 9: Tourism investment
    # --------------------------------------------------------

    if "investment" in question or "jobs" in question:

        sql = f"""
            SELECT
                INVESTMENT_YEAR,
                INVESTMENT_REGISTRATION_USD,
                JOBS_TO_CREATE
            FROM {VIEW_PREFIX}AI_TOURISM_INVESTMENT_V
            ORDER BY INVESTMENT_YEAR DESC
        """

        return sql, "Retrieving tourism investment and planned jobs."

    # --------------------------------------------------------
    # UNSUPPORTED QUESTION
    # --------------------------------------------------------

    return None, (
        "I cannot answer that question using the currently "
        "supported question patterns and approved AI views."
    )


# ------------------------------------------------------------
# 3. PROCESS A USER QUESTION
# ------------------------------------------------------------

def process_question(question):

    sql, explanation = generate_sql(question)

    if sql is None:
        return {
            "success": False,
            "explanation": explanation,
            "sql": None,
            "result": None
        }

    # Validate the generated SQL before execution.
    approved, validation_message = validate_ai_sql(sql)

    if not approved:

        return {
            "success": False,
            "explanation": "The generated query was rejected.",
            "sql": sql,
            "result": validation_message
        }

    connection = None

    try:

        connection = connect_to_oracle()

        result = execute_ai_query(
            connection,
            sql
        )

        return {
            "success": True,
            "explanation": explanation,
            "sql": sql,
            "result": result
        }

    except Exception as error:

        return {
            "success": False,
            "explanation": "The database query could not be completed.",
            "sql": sql,
            "result": str(error)
        }

    finally:

        if connection is not None:
            connection.close()


# ------------------------------------------------------------
# 4. DISPLAY THE ANSWER
# ------------------------------------------------------------

def display_answer(response):

    print("\nASK YOUR SYSTEM")
    print("=" * 60)

    if not response["success"]:

        print("Unable to answer.")
        print(response["explanation"])

        if response["result"]:
            print("Details:", response["result"])

        return

    print(response["explanation"])

    print("\nGenerated SQL:")
    print(response["sql"])

    print("\nDatabase results:")

    result = response["result"]

    print(", ".join(result["columns"]))

    for row in result["rows"]:
        print(row)

    if not result["rows"]:
        print("No matching records were found.")

    if result["truncated"]:
        print("Only the first 100 rows are displayed.")

    print("\nAnswer retrieved from Oracle.")


# ------------------------------------------------------------
# 5. MAIN PROGRAM
# ------------------------------------------------------------

if __name__ == "__main__":

    print("VISITRWANDA INTELLIGENCE")
    print("ASK YOUR SYSTEM - QUESTION PROCESSOR")
    print("=" * 60)

    print("\nExample questions:")
    print("1. Which year had the highest number of visitors?")
    print("2. Which year had the lowest number of visitors?")
    print("3. How many visitors came in 2024?")
    print("4. Show the annual visitor trend.")
    print("5. Which province has the most establishments?")
    print("6. Show national park visits.")
    print("7. Show accommodation capacity.")
    print("8. Show gorilla statistics.")
    print("9. Show tourism investment.")

    user_question = input(
        "\nEnter your tourism question: "
    )

    response = process_question(user_question)

    display_answer(response)
