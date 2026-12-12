
import requests
import json

OLLAMA_URL = "http://localhost:11434/api/chat"
MODEL_NAME = "qwen2.5:3b"

ALLOWED_VIEWS = {
    "AI_SYSTEM_OVERVIEW",
    "AI_NANNY_SUMMARY",
    "AI_JOB_SUMMARY",
    "AI_APPLICATION_SUMMARY",
    "AI_EMPLOYMENT_SUMMARY",
    "AI_MONTHLY_RECRUITMENTS",
    "AI_SERVICE_SUMMARY"
}


def select_view_for_question(question):

    question = question.lower().strip()

    # Specific nanny questions must be checked first.
    nanny_status_keywords = [
        "approved",
        "pending",
        "rejected",
        "experience",
        "expected salary",
        "nanny profile",
        "availability",
        "available nanny",
        "available nannies"
    ]

    if "nann" in question and any(
        keyword in question for keyword in nanny_status_keywords
    ):
        return "AI_NANNY_SUMMARY"

    # Questions about the overall number of nannies.
    if (
        "how many nannies are registered" in question
        or "how many nannies in total" in question
        or "total number of nannies" in question
        or "total nannies" in question
    ):
        return "AI_SYSTEM_OVERVIEW"

    categories = {
        "AI_SYSTEM_OVERVIEW": [
            "system overview",
            "total users",
            "registered users",
            "how many users",
            "how many parents",
            "total parents",
            "overall system"
        ],

        "AI_NANNY_SUMMARY": [
            "nanny",
            "nannies"
        ],

        "AI_JOB_SUMMARY": [
            "job",
            "jobs",
            "vacancy",
            "vacancies",
            "open positions",
            "salary offered"
        ],

        "AI_APPLICATION_SUMMARY": [
            "application",
            "applications",
            "accepted applications",
            "rejected applications",
            "shortlisted applications",
            "pending applications"
        ],

        "AI_EMPLOYMENT_SUMMARY": [
            "contract",
            "contracts",
            "employment",
            "monthly salary",
            "active employment"
        ],

        "AI_MONTHLY_RECRUITMENTS": [
            "recruitment history",
            "monthly recruitment",
            "successful recruitments",
            "recruitment per month"
        ],

        "AI_SERVICE_SUMMARY": [
            "childcare service",
            "childcare services",
            "services",
            "service providers"
        ]
    }

    matches = []

    for view_name, keywords in categories.items():
        if any(keyword in question for keyword in keywords):
            matches.append(view_name)

    if len(matches) != 1:
        return None

    selected_view = matches[0]

    if selected_view not in ALLOWED_VIEWS:
        return None

    return selected_view


def generate_answer(question, database_records):

    payload = {
        "model": MODEL_NAME,
        "stream": False,
        "messages": [
            {
                "role": "system",
                "content": (
                    "You are the NannyConnect Rwanda database assistant. "
                    "Answer using only the actual database records supplied "
                    "with the question. Do not invent figures, names, dates, "
                    "or facts. If the records do not contain the requested "
                    "information, clearly say that the information is "
                    "unavailable. Do not claim to have performed database "
                    "operations. Give concise and clear answers."
                )
            },
            {
                "role": "user",
                "content": (
                    "Question: " + question +
                    "\n\nActual database records:\n" +
                    json.dumps(database_records, default=str)
                )
            }
        ]
    }

    response = requests.post(
        OLLAMA_URL,
        json=payload,
        timeout=300
    )

    response.raise_for_status()

    result = response.json()

    return result["message"]["content"]
