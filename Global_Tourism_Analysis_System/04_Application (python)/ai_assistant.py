
import requests
import re
from database import get_data


def get_tourism_context(question, password):

    q = question.lower()

    if "how many countries" in q:
        columns, rows = get_data(
            "SELECT COUNT(*) FROM countries", password
        )
        return f"Total countries: {rows[0][0]}"

    if "observations" in q or "how many records" in q:
        columns, rows = get_data(
            "SELECT COUNT(*) FROM tourism_observations",
            password
        )
        return f"Total tourism observations: {rows[0][0]}"

    year = re.search(r"\b(19|20)\d{2}\b", q)

    if not year:
        return "No specific year provided."

    year = int(year.group())

    if "revenue" in q or "receipts" in q:
        indicator = "ST.INT.RCPT.CD"
    elif "expenditure" in q or "spending" in q:
        indicator = "ST.INT.XPND.CD"
    elif "departures" in q:
        indicator = "ST.INT.DPRT"
    else:
        indicator = "ST.INT.ARVL"

    columns, countries = get_data(
        "SELECT country_name FROM countries",
        password
    )

    country = None

    for row in sorted(countries,
                      key=lambda r: len(r[0]),
                      reverse=True):
        if re.search(r"\b" + re.escape(row[0].lower())
                     + r"\b", q):
            country = row[0]
            break

    query = """
        SELECT c.country_name,
               i.indicator_name,
               o.report_year,
               o.observation_value
        FROM tourism_observations o
        JOIN countries c
            ON o.country_id = c.country_id
        JOIN tourism_indicators i
            ON o.indicator_id = i.indicator_id
        WHERE o.report_year = :year
        AND i.indicator_code = :indicator
        AND o.observation_value IS NOT NULL
    """

    params = {
        "year": year,
        "indicator": indicator
    }

    if country:
        query += " AND c.country_name = :country"
        params["country"] = country
    elif "top" in q or "most" in q or "highest" in q:
        query += """
            ORDER BY o.observation_value DESC
            FETCH FIRST 10 ROWS ONLY
        """
    else:
        return "Please specify a country."

    columns, rows = get_data(query, password, params)

    if not rows:
        return "No matching tourism records found."

    return "\n".join(
    f"{index}. {row[0]} | {row[1]} | "
    f"Year: {row[2]} | Value: {row[3]:,}"
    for index, row in enumerate(rows, start=1)
)


def ask_ai(question, password):

    context = get_tourism_context(question, password)

    if context.startswith("1. "):
       return "Oracle Database results:\n\n" + context.replace(
        "\n", "\n\n"
    )


    prompt = f"""
    You are the GTAS AI Assistant.

    Oracle Database results:
    {context}

    User question:
    {question}

    Answer using the database results.
    Never invent statistics.
    If data is unavailable, say so.
    Keep the answer clear and concise.
    """

    response = requests.post(
        "http://localhost:11434/api/generate",
        json={
            "model": "llama3.2:1b",
            "prompt": prompt,
            "stream": False,
            "options": {
                "temperature": 0.1,
                "num_predict": 250
            }
        },
        timeout=120
    )

    response.raise_for_status()

    answer = response.json()["response"]

    return answer + "\n\nOracle Database results:\n" + context
