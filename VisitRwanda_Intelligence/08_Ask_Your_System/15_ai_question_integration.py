
"""
VisitRwanda Intelligence
AI Question Integration

Flow:
User question -> Ollama -> Intent -> Approved SQL template
-> SQL validation -> Read-only Oracle execution -> Results

Qwen never generates or executes SQL.
Supports both PowerShell and Streamlit.
"""

import importlib.util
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

    if spec is None or spec.loader is None:
        raise ImportError(f"Cannot load {filename}")

    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)

    return module


ollama_module = load_module(
    "ollama_intent_processor",
    "14_ollama_intent_processor.py"
)

security_module = load_module(
    "ai_sql_security",
    "10_ai_sql_security.py"
)

executor_module = load_module(
    "ai_query_executor",
    "11_ai_query_executor.py"
)

understand_question = ollama_module.understand_question
validate_ai_sql = security_module.validate_ai_sql
execute_ai_query = executor_module.execute_ai_query
connect_to_oracle = executor_module.connect_to_oracle


# ------------------------------------------------------------
# 2. APPROVED SQL TEMPLATES
# ------------------------------------------------------------

VIEW_PREFIX = "VR_INTELLIGENCE."


def generate_approved_sql(intent, year=None):

    if intent == "highest_visitors":

        return f"""
            SELECT VISIT_YEAR, TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
            ORDER BY TOTAL_VISITORS DESC
            FETCH FIRST 1 ROW ONLY
        """

    if intent == "lowest_visitors":

        return f"""
            SELECT VISIT_YEAR, TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
            ORDER BY TOTAL_VISITORS ASC
            FETCH FIRST 1 ROW ONLY
        """

    if intent == "visitors_in_year":

        if year is None:
            return None

        return f"""
            SELECT VISIT_YEAR, TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
            WHERE VISIT_YEAR = {int(year)}
        """

    if intent == "visitor_trend":

        return f"""
            SELECT VISIT_YEAR, TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_VISITOR_STATISTICS_V
            ORDER BY VISIT_YEAR
        """

    if intent == "establishments_by_province":

        return f"""
            SELECT
                PROVINCE_NAME,
                SUM(ESTABLISHMENT_COUNT) AS TOTAL_ESTABLISHMENTS
            FROM {VIEW_PREFIX}AI_ESTABLISHMENT_SUMMARY_V
            GROUP BY PROVINCE_NAME
            ORDER BY TOTAL_ESTABLISHMENTS DESC
        """

    if intent == "park_visits":

        return f"""
            SELECT
                VISIT_YEAR,
                VOLCANOES_VISITORS,
                AKAGERA_VISITORS,
                NYUNGWE_VISITORS,
                TOTAL_VISITORS
            FROM {VIEW_PREFIX}AI_PARK_VISITS_V
            ORDER BY VISIT_YEAR DESC
        """

    if intent == "accommodation_capacity":

        return f"""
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

    if intent == "gorilla_statistics":

        return f"""
            SELECT
                STATISTICS_YEAR,
                METRIC_NAME,
                METRIC_VALUE
            FROM {VIEW_PREFIX}AI_GORILLA_STATISTICS_V
            ORDER BY STATISTICS_YEAR DESC, METRIC_NAME
        """

    if intent == "tourism_investment":

        return f"""
            SELECT
                INVESTMENT_YEAR,
                INVESTMENT_REGISTRATION_USD,
                JOBS_TO_CREATE
            FROM {VIEW_PREFIX}AI_TOURISM_INVESTMENT_V
            ORDER BY INVESTMENT_YEAR DESC
        """

    return None


# ------------------------------------------------------------
# 3. PROCESS THE QUESTION
# ------------------------------------------------------------

def process_ai_question(question, oracle_password=None):

    # Ask local Qwen to interpret the question.
    interpretation = understand_question(question)

    if not interpretation["success"]:

        return {
            "success": False,
            "intent": "unsupported",
            "explanation": interpretation["message"],
            "sql": None,
            "result": None
        }

    intent = interpretation["intent"]
    year = interpretation["year"]

    # Reject unsupported questions.
    if intent == "unsupported":

        return {
            "success": False,
            "intent": intent,
            "explanation": (
                "This question is outside the supported "
                "VisitRwanda Intelligence topics."
            ),
            "sql": None,
            "result": None
        }

    # Python selects an approved SQL template.
    sql = generate_approved_sql(intent, year)

    if sql is None:

        return {
            "success": False,
            "intent": intent,
            "explanation": "No approved query matches this request.",
            "sql": None,
            "result": None
        }

    # Validate SQL before execution.
    approved, validation_message = validate_ai_sql(sql)

    if not approved:

        return {
            "success": False,
            "intent": intent,
            "explanation": "The SQL query was rejected.",
            "sql": None,
            "result": validation_message
        }

    connection = None

    try:

        # Use the supplied password from Streamlit,
        # or request it through the terminal in PowerShell.
        connection = connect_to_oracle(oracle_password)

        result = execute_ai_query(
            connection,
            sql
        )

        return {
            "success": True,
            "intent": intent,
            "explanation": interpretation["message"],
            "sql": sql,
            "result": result
        }

    except Exception as error:

        return {
            "success": False,
            "intent": intent,
            "explanation": "Oracle could not complete the request.",
            "sql": None,
            "result": str(error)
        }

    finally:

        if connection is not None:
            connection.close()


# ------------------------------------------------------------
# 4. DISPLAY RESULTS IN POWERSHELL
# ------------------------------------------------------------

def display_ai_answer(response):

    print("\nVISITRWANDA INTELLIGENCE")
    print("AI QUESTION ANSWER")
    print("=" * 60)

    print("Recognized intent:", response["intent"])

    if not response["success"]:

        print("\nUnable to answer.")
        print(response["explanation"])

        if response["result"]:
            print("Details:", response["result"])

        return

    print("\nExplanation:")
    print(response["explanation"])

    print("\nDatabase results:")

    result = response["result"]

    print(" | ".join(result["columns"]))

    for row in result["rows"]:
        print(row)

    if not result["rows"]:
        print("No matching records found.")

    if result["truncated"]:
        print("Only the first 100 rows are displayed.")

    print("\nAnswer retrieved from Oracle.")


# ------------------------------------------------------------
# 5. MAIN PROGRAM
# ------------------------------------------------------------

if __name__ == "__main__":

    print("VISITRWANDA INTELLIGENCE")
    print("ASK YOUR SYSTEM - AI INTEGRATION")
    print("=" * 60)

    question = input("\nAsk a tourism question: ")

    response = process_ai_question(question)

    display_ai_answer(response)
