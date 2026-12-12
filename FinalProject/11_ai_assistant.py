
import requests
import oracledb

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
        return True

    except oracledb.Error as error:
        connection.rollback()
        return False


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


def answer_question(question, connection, log_answers=True, query_runner=None):
    question = question.strip()
    if not question:
        return {"answer": "Please enter a question.", "explanation": None}

    question_type = identify_question(question)
    if question_type == "general":
        prompt = f"""
You are a friendly assistant for a
Smart Lost Luggage Analysis System.

User: {question}

Reply naturally in one or two short sentences.
Do not invent database statistics.
"""
        return {"answer": ask_ollama(prompt), "explanation": None}

    fixed_answers = {
        "ambiguous": "Do you mean the airport with the most luggage claims? The database does not measure overall passenger traffic.",
        "unsupported_year": "I currently support luggage claims questions for 2015 only.",
        "unknown": "Ask about 2015 luggage claims, airport comparisons, or prediction accuracy.",
    }
    if question_type in fixed_answers:
        return {"answer": fixed_answers[question_type], "explanation": None}

    if query_runner:
        columns, rows = query_runner(question_type)
    else:
        with connection.cursor() as cursor:
            cursor.execute(queries[question_type])
            rows = cursor.fetchall()
            columns = [column[0] for column in cursor.description]
    results = [dict(zip(columns, row)) for row in rows]

    if not results:
        verified_answer = "No data was found."
    elif question_type == "airport":
        airport = results[0]["AIRPORT_CODE"]
        total = results[0]["TOTAL_CLAIMS"]
        verified_answer = f"{airport} had the most luggage claims in 2015, with {total:,} claims."
    elif question_type == "total":
        total = results[0]["TOTAL_CLAIMS"]
        verified_answer = (
            "No claims data was found."
            if total is None
            else f"A total of {total:,} luggage claims were recorded in 2015."
        )
    else:
        best = results[0]
        verified_answer = (
            f"{best['METHOD']} performed better overall, "
            f"with an average MAE of {best['AVG_MAE']}."
        )

    if log_answers:
        save_ai_log(connection, question, verified_answer)
    prompt = f"""
You are a Smart Lost Luggage AI Assistant.

Question: {question}
Verified answer: {verified_answer}

Explain briefly why this information is useful.
Use one short sentence.
Do not invent facts or statistics.
"""
    return {"answer": verified_answer, "explanation": ask_ollama(prompt)}


def main():
    import oracledb
    from getpass import getpass

    connection = oracledb.connect(
        user="sllpas",
        password=getpass("Enter your Oracle password: "),
        dsn="localhost:1521/XEPDB1",
    )
    try:
        print("Welcome to the Smart Lost Luggage AI Assistant.")
        print("Ask about 2015 claims, airport comparisons, or prediction accuracy.")
        print("Type 'exit' to stop.")
        while True:
            question = input("\nYou: ").strip()
            if question.lower() in {"exit", "quit", "bye"}:
                print("Assistant: Goodbye!")
                break
            result = answer_question(question, connection)
            print("\nVerified answer:", result["answer"])
            if result["explanation"]:
                print("AI explanation:", result["explanation"])
    finally:
        connection.close()


if __name__ == "__main__":
    main()
