
"""
VisitRwanda Intelligence
Ollama AI Intent Processor

Uses Qwen to understand tourism questions.
Returns structured intent only — never executable SQL.
"""

import json
import urllib.request
import urllib.error


OLLAMA_URL = "http://localhost:11434/api/generate"
MODEL_NAME = "qwen2.5:3b"


SUPPORTED_INTENTS = [
    "highest_visitors",
    "lowest_visitors",
    "visitors_in_year",
    "visitor_trend",
    "establishments_by_province",
    "park_visits",
    "accommodation_capacity",
    "gorilla_statistics",
    "tourism_investment",
    "unsupported"
]


def understand_question(question):

    if not question or not question.strip():
        return {
            "success": False,
            "intent": "unsupported",
            "year": None,
            "message": "Please enter a question."
        }

    prompt = f"""
You are the question understanding assistant for
VisitRwanda Intelligence, a Rwanda tourism database system.

Your task is to classify the user's question.

Supported intents:

1. highest_visitors
   Questions about the year with the most visitors.

2. lowest_visitors
   Questions about the year with the fewest visitors.

3. visitors_in_year
   Questions about visitor numbers in a specific year.

4. visitor_trend
   Questions about annual visitor trends over time.

5. establishments_by_province
   Questions about tourism establishments grouped by province.

6. park_visits
   Questions about visits to Rwanda's national parks.

7. accommodation_capacity
   Questions about accommodation capacity, rooms or beds.

8. gorilla_statistics
   Questions about mountain gorilla statistics.

9. tourism_investment
   Questions about tourism investment or planned jobs.

10. unsupported
    Questions outside these supported topics.

Rules:
- Return JSON only.
- Do not generate SQL.
- Do not invent facts.
- Extract a year only when the user explicitly mentions one.
- If no year is mentioned, use null.
- Use only the supported intent names.

Required JSON format:
{{
    "intent": "supported_intent",
    "year": null
}}

User question:
{question}
"""

    payload = {
        "model": MODEL_NAME,
        "prompt": prompt,
        "stream": False,
        "format": "json",
        "options": {
            "temperature": 0
        }
    }

    try:

        request = urllib.request.Request(
            OLLAMA_URL,
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST"
        )

        with urllib.request.urlopen(request, timeout=120) as response:

            result = json.loads(
                response.read().decode("utf-8")
            )

        ai_response = json.loads(result["response"])

        intent = ai_response.get("intent")
        year = ai_response.get("year")

        if intent not in SUPPORTED_INTENTS:
            intent = "unsupported"

        if year is not None:

            if (
                isinstance(year, bool)
                or not isinstance(year, int)
                or year < 1900
                or year > 2100
            ):
                year = None

        if intent == "visitors_in_year" and year is None:
            intent = "unsupported"

        return {
            "success": True,
            "intent": intent,
            "year": year,
            "message": "Question interpreted successfully."
        }

    except (urllib.error.URLError, TimeoutError) as error:

        return {
            "success": False,
            "intent": "unsupported",
            "year": None,
            "message": f"Could not connect to Ollama: {error}"
        }

    except (json.JSONDecodeError, KeyError, TypeError) as error:

        return {
            "success": False,
            "intent": "unsupported",
            "year": None,
            "message": f"Invalid AI response: {error}"
        }

    except Exception as error:

        return {
            "success": False,
            "intent": "unsupported",
            "year": None,
            "message": f"Unexpected error: {error}"
        }


if __name__ == "__main__":

    print("VISITRWANDA INTELLIGENCE")
    print("OLLAMA INTENT RECOGNITION TEST")
    print("=" * 55)

    question = input("\nEnter a tourism question: ")

    response = understand_question(question)

    print("\nAI INTERPRETATION")
    print("-" * 55)
    print(json.dumps(response, indent=4))
