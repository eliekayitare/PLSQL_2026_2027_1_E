
import oracledb
import requests
from getpass import getpass

OLLAMA_URL = "http://localhost:11434/api/generate"
MODEL = "qwen2.5:0.5b"


# Ask Ollama a question
def ask_ollama(prompt):
    try:
        response = requests.post(
            OLLAMA_URL,
            json={
                "model": MODEL,
                "prompt": prompt,
                "stream": False,
                "options": {"temperature": 0}
            },
            timeout=120
        )

        response.raise_for_status()
        return response.json()["response"].strip()

    except (requests.exceptions.RequestException,
            ValueError, KeyError) as error:
        print("Ollama error:", error)
        return "Sorry, the AI service is unavailable."


# Save database questions and verified answers
def save_ai_log(connection, question, answer):
    try:
        with connection.cursor() as cursor:
            cursor.execute("""
                INSERT INTO ai_query_log (question, answer)
                VALUES (:question, :answer)
            """, {
                "question": question,
                "answer": answer
            })

        connection.commit()
        print("AI question saved successfully!")

    except oracledb.Error as error:
        connection.rollback()
        print("Could not save AI question:", error)


# Recognize supported questions
def identify_question(question):
    text = question.lower().strip()

    # Only support questions about 2015 for now
    if any(year in text for year in
           ["2013", "2014", "2016", "2017", "2018"]):
        return "unsupported_year"

    if "busiest airport" in text:
        return "ambiguous"

    if ("airport" in text or "jfk" in text) and any(
        word in text for word in
        ["most", "highest", "top", "maximum"]
    ):
        return "airport"

    if any(word in text for word in
           ["total", "how many", "number of"]) and any(
        word in text for word in ["claim", "luggage"]
    ):
        return "total"

    if any(word in text for word in [
        "prediction", "method", "regression",
        "moving average", "accurate", "accuracy"
    ]):
        return "prediction"

    if any(word in text for word in [
        "hello", "hi", "hey", "how are you",
        "thank you", "thanks", "who are you"
    ]):
        return "general"

    return "unknown"


# Approved read-only Oracle queries
queries = {
    "airport": """
        SELECT airport_code,
               SUM(claim_count) AS total_claims
        FROM monthly_claim_stats
        WHERE month_start >= DATE '2015-01-01'
          AND month_start < DATE '2016-01-01'
        GROUP BY airport_code
        ORDER BY total_claims DESC
        FETCH FIRST 1 ROW ONLY
    """,

    "total": """
        SELECT SUM(claim_count) AS total_claims
        FROM monthly_claim_stats
        WHERE month_start >= DATE '2015-01-01'
          AND month_start < DATE '2016-01-01'
    """,

    "prediction": """
        SELECT method,
               ROUND(AVG(mae), 2) AS avg_mae
        FROM prediction_eval
        GROUP BY method
        ORDER BY avg_mae
    """
}


# Connect to Oracle
password = getpass("Enter your Oracle password: ")

try:
    connection = oracledb.connect(
        user="sllpas",
        password=password,
        dsn="localhost:1521/XEPDB1"
    )
except oracledb.Error as error:
    print("Oracle connection failed:", error)
    raise SystemExit(1)

print("\nConnected to SLLPAS Oracle database!")
print("Welcome to the Smart Lost Luggage AI Assistant!")
print("Ask me a question in English.")
print("Type 'exit' to stop.")


try:
    while True:
        question = input("\nYou: ").strip()

        if question.lower() in ["exit", "quit", "bye"]:
            print("Assistant: Goodbye!")
            break

        if not question:
            print("Assistant: Please enter a question.")
            continue

        question_type = identify_question(question)

        # General conversation using Ollama
        if question_type == "general":
            prompt = f"""
You are a friendly assistant for a
Smart Lost Luggage Analysis System.

User: {question}

Reply naturally in one or two short sentences.
Do not invent database statistics.
"""
            answer = ask_ollama(prompt)
            print("\nAssistant:", answer)
            continue

        # Ambiguous airport question
        if question_type == "ambiguous":
            print(
                "\nAssistant: Do you mean the airport "
                "with the most luggage claims? "
                "My database does not measure "
                "overall passenger traffic."
            )
            continue

        # Unsupported years
        if question_type == "unsupported_year":
            print(
                "\nAssistant: I currently support "
                "luggage claims questions for 2015 only."
            )
            continue

        # Other unsupported questions
        if question_type == "unknown":
            print(
                "\nAssistant: I can help with luggage "
                "claims in 2015, airport comparisons, "
                "and prediction accuracy. "
                "Please ask a question about these topics."
            )
            continue

        # Retrieve verified information from Oracle
        sql = queries[question_type]

        with connection.cursor() as cursor:
            cursor.execute(sql)
            rows = cursor.fetchall()
            columns = [col[0] for col in cursor.description]

        results = [
            dict(zip(columns, row))
            for row in rows
        ]

        if not results:
            verified_answer = "No data was found."

        elif question_type == "airport":
            airport = results[0]["AIRPORT_CODE"]
            total = results[0]["TOTAL_CLAIMS"]

            verified_answer = (
                f"{airport} had the most luggage claims "
                f"in 2015, with {total:,} claims."
            )

        elif question_type == "total":
            total = results[0]["TOTAL_CLAIMS"]

            if total is None:
                verified_answer = "No claims data was found."
            else:
                verified_answer = (
                    f"A total of {total:,} luggage claims "
                    f"were recorded in 2015."
                )

        else:
            if results:
                best = results[0]
                verified_answer = (
                    f"{best['METHOD']} performed better "
                    f"overall, with an average MAE "
                    f"of {best['AVG_MAE']}."
                )

        print("\nVerified Answer:", verified_answer)

        # Save only verified database answers
        save_ai_log(connection, question, verified_answer)

        # Ollama explains the database result
        prompt = f"""
You are a Smart Lost Luggage AI Assistant.

Question: {question}
Verified answer: {verified_answer}

Explain briefly why this information is useful.
Use one short sentence.
Do not invent facts or statistics.
"""

        explanation = ask_ollama(prompt)
        print("\nAI Explanation (unverified):", explanation)

except oracledb.Error as error:
    print("\nDatabase error:", error)

except KeyboardInterrupt:
    print("\nProgram stopped.")

finally:
    connection.close()
    print("\nDatabase connection closed.")
