
import json
import re
import urllib.request
import urllib.error
from decimal import Decimal
from datetime import date, datetime


# ---------------------------------------------------------
# OLLAMA SETTINGS
# ---------------------------------------------------------

OLLAMA_URL = "http://localhost:11434/api/chat"
OLLAMA_MODEL = "llama3.2:3b"

OLLAMA_TIMEOUT = 40
MAX_HISTORY_MESSAGES = 6


# ---------------------------------------------------------
# APPROVED READ-ONLY DATABASE VIEWS
#
# The AI can select these views, but it cannot create SQL.
# Every database query is defined here in Python.
# ---------------------------------------------------------

APPROVED_QUERIES = {
    "overview": """
        SELECT *
        FROM V_AI_TRAFFIC_OVERVIEW
    """,

    "attacks": """
        SELECT *
        FROM V_AI_ATTACK_DISTRIBUTION
    """,

    "ports": """
        SELECT *
        FROM V_AI_MALICIOUS_PORTS
    """,

    "predictions": """
        SELECT *
        FROM V_AI_PREDICTION_SUMMARY
    """,

    "alerts": """
        SELECT *
        FROM V_AI_ALERT_SUMMARY
    """,

    "incidents": """
        SELECT *
        FROM V_AI_INCIDENT_SUMMARY
    """,

    "quality": """
        SELECT *
        FROM V_AI_DATA_QUALITY_SUMMARY
    """,

    "imports": """
        SELECT *
        FROM V_AI_IMPORT_SUMMARY
    """,

    "models": """
        SELECT *
        FROM V_AI_MODEL_PERFORMANCE
    """
}


SYSTEM_INFORMATION = """
NTAIMS means Network Threat Analysis and Incident Management System.

It analyses network traffic, identifies malicious activity,
summarises predictions, manages alerts and incidents, monitors
data quality, tracks imports and reports machine-learning model
performance.

The chatbot must answer questions about NTAIMS using approved
database information only.
"""


FALLBACK_MESSAGE = (
    "Sorry, I cannot help with that. "
    "I only assist with understanding NTAIMS."
)


TEMPORARY_ERROR_MESSAGE = (
    "The NTAIMS assistant is temporarily unavailable. "
    "Please try again shortly."
)


# ---------------------------------------------------------
# OLLAMA COMMUNICATION
# ---------------------------------------------------------

def call_ollama(messages):
    """
    Sends one request to the local Ollama model.

    Returns the model response as text.
    Returns None if Ollama is unavailable or times out.
    """

    payload = {
        "model": OLLAMA_MODEL,
        "messages": messages,
        "stream": False,
        "format": "json",
        "keep_alive": "10m",
        "options": {
            "temperature": 0,
            "num_predict": 180,
            "num_ctx": 2048
        }
    }

    request_data = json.dumps(payload).encode("utf-8")

    request = urllib.request.Request(
        OLLAMA_URL,
        data=request_data,
        headers={
            "Content-Type": "application/json"
        },
        method="POST"
    )

    try:
        with urllib.request.urlopen(
            request,
            timeout=OLLAMA_TIMEOUT
        ) as response:

            result = json.loads(
                response.read().decode("utf-8")
            )

            return result.get("message", {}).get("content", "")

    except (
        urllib.error.URLError,
        urllib.error.HTTPError,
        TimeoutError,
        OSError,
        json.JSONDecodeError
    ):
        return None


# ---------------------------------------------------------
# CONVERSATION HISTORY
# ---------------------------------------------------------

def prepare_history(history):
    """
    Keeps a small amount of recent conversation context.

    Supports history stored as dictionaries or plain strings.
    """

    messages = []

    if not history:
        return messages

    for item in history[-MAX_HISTORY_MESSAGES:]:

        if isinstance(item, dict):
            role = item.get("role", "user")
            content = item.get("content", "")

        else:
            role = "user"
            content = str(item)

        if role not in ("user", "assistant"):
            continue

        if not content:
            continue

        messages.append({
            "role": role,
            "content": str(content)[:1200]
        })

    return messages


# ---------------------------------------------------------
# AI QUESTION UNDERSTANDING
# ---------------------------------------------------------

def get_question_plan(question, history=None):
    """
    Uses the language model to understand the question.

    The model selects approved view names only.
    It is never allowed to generate database SQL.
    """

    categories = """
    Available NTAIMS information:

    overview:
        Total traffic, benign traffic, malicious traffic,
        threat counts, percentages and average traffic statistics.

    attacks:
        Attack categories, attack distribution and counts.

    ports:
        Destination ports associated with malicious traffic.

    predictions:
        Model predictions, predicted labels, confidence
        and prediction agreement.

    alerts:
        Security alert counts, severity and alert status.

    incidents:
        Incident counts and incident statuses.

    quality:
        Data quality issues, rejection reasons and their status.

    imports:
        Import batches, source files, accepted rows,
        rejected rows and import status.

    models:
        Machine-learning models and their performance metrics.
    """

    system_prompt = f"""
You are the question-understanding component of NTAIMS.

{SYSTEM_INFORMATION}

{categories}

Your task is to understand what the user means, even when the
question is informal, short, misspelled or phrased differently.

Examples of equivalent meanings:

- "How many threats do we have?"
- "How much bad traffic was detected?"
- "What is the number of malicious records?"
- "How many dangerous network records are in the system?"

These questions concern the overview.

Important distinctions:

- Threats or malicious traffic records are not the same as alerts.
- Alerts are not the same as incidents.
- Total traffic includes both benign and malicious records.
- Predictions are not the same as actual labels.
- Model accuracy is not the same as database-wide prediction agreement.

Follow-up questions must use the conversation context when relevant.

Do not answer the user's question.
Do not generate SQL.
Do not invent statistics.
Do not select database tables.
Do not select anything outside the approved views.

Return valid JSON only, using this structure:

{{
    "in_scope": true,
    "views": ["overview"],
    "focus": "malicious_records"
}}

Rules:

1. "in_scope" must be false for questions unrelated to NTAIMS.
2. "views" must contain only names from the approved categories.
3. Select every relevant view if the question needs more than one.
4. Select the smallest number of views needed.
5. Use an empty list if the question is unrelated to NTAIMS.
6. The focus field should briefly describe what information
   the user is asking about.
7. If a follow-up depends on previous context, use that context.
8. Do not include explanations outside the JSON.
"""

    messages = [
        {
            "role": "system",
            "content": system_prompt
        }
    ]

    messages.extend(prepare_history(history))

    messages.append({
        "role": "user",
        "content": str(question)[:1500]
    })

    response = call_ollama(messages)

    if not response:
        return None

    try:
        # Remove possible Markdown code fences.
        response = response.strip()

        response = re.sub(
            r"^```(?:json)?\s*",
            "",
            response,
            flags=re.IGNORECASE
        )

        response = re.sub(
            r"\s*```$",
            "",
            response
        )

        plan = json.loads(response)

        if not isinstance(plan, dict):
            return None

        return plan

    except (json.JSONDecodeError, TypeError):
        return None


# ---------------------------------------------------------
# DATABASE RESULT HELPERS
# ---------------------------------------------------------

def get_value(row, *possible_names):
    """
    Reads a value from a dictionary row without depending
    on whether Oracle returned uppercase or lowercase keys.
    """

    if not isinstance(row, dict):
        return None

    row_values = {
        str(key).upper(): value
        for key, value in row.items()
    }

    for name in possible_names:
        if name.upper() in row_values:
            return row_values[name.upper()]

    return None


def format_number(value):
    if value is None:
        return "N/A"

    if isinstance(value, Decimal):
        value = float(value)

    if isinstance(value, float):
        return f"{value:,.2f}".rstrip("0").rstrip(".")

    if isinstance(value, int):
        return f"{value:,}"

    return str(value)


def format_percentage(value):
    if value is None:
        return "N/A"

    if isinstance(value, Decimal):
        value = float(value)

    if isinstance(value, (int, float)):
        return f"{value:.2f}%"

    return str(value)


def format_date(value):
    if isinstance(value, (datetime, date)):
        return value.strftime("%Y-%m-%d %H:%M")

    return str(value) if value is not None else "N/A"


def first_row(data):
    if isinstance(data, list) and data:
        return data[0]

    return None


# ---------------------------------------------------------
# DATABASE ANSWER FORMATTERS
# ---------------------------------------------------------

def format_overview(data, focus=""):
    row = first_row(data)

    if not row:
        return "There is currently no traffic overview information available."

    total = get_value(row, "TOTAL_RECORDS")
    benign = get_value(row, "BENIGN_RECORDS")
    malicious = get_value(row, "MALICIOUS_RECORDS")
    percentage = get_value(row, "MALICIOUS_PERCENTAGE")

    avg_duration = get_value(row, "AVG_FLOW_DURATION")
    avg_bytes = get_value(row, "AVG_FLOW_BYTES_PER_SECOND")
    avg_packets = get_value(row, "AVG_FLOW_PACKETS_PER_SECOND")

    focus_text = str(focus).lower()

    if any(word in focus_text for word in (
        "malicious", "threat", "attack", "dangerous"
    )):
        return (
            f"NTAIMS currently contains "
            f"{format_number(malicious)} malicious traffic records "
            f"out of {format_number(total)} total traffic records. "
            f"Malicious traffic represents "
            f"{format_percentage(percentage)} of the dataset."
        )

    if any(word in focus_text for word in (
        "benign", "normal", "legitimate", "safe"
    )):
        return (
            f"NTAIMS contains {format_number(benign)} benign "
            f"traffic records out of {format_number(total)} "
            f"total traffic records."
        )

    if any(word in focus_text for word in (
        "duration", "bytes", "packets", "rate", "average"
    )):
        return (
            "Traffic statistics:\n"
            f"- Average flow duration: {format_number(avg_duration)}\n"
            f"- Average flow bytes per second: {format_number(avg_bytes)}\n"
            f"- Average flow packets per second: {format_number(avg_packets)}"
        )

    return (
        "NTAIMS traffic overview:\n"
        f"- Total traffic records: {format_number(total)}\n"
        f"- Benign records: {format_number(benign)}\n"
        f"- Malicious records: {format_number(malicious)}\n"
        f"- Malicious traffic percentage: {format_percentage(percentage)}"
    )


def format_attacks(data):
    if not data:
        return "No attack distribution information is currently available."

    lines = ["Attack distribution in NTAIMS:"]

    for row in data[:10]:
        category = get_value(row, "ATTACK_CATEGORY")
        count = get_value(row, "RECORD_COUNT")
        percentage = get_value(row, "PERCENTAGE")

        lines.append(
            f"- {category}: {format_number(count)} records "
            f"({format_percentage(percentage)})"
        )

    return "\n".join(lines)


def format_ports(data):
    if not data:
        return "No malicious destination-port information is available."

    lines = ["Destination ports associated with malicious traffic:"]

    for row in data[:10]:
        port = get_value(row, "DESTINATION_PORT")
        count = get_value(row, "MALICIOUS_RECORDS")
        duration = get_value(row, "AVG_FLOW_DURATION")
        bytes_rate = get_value(row, "AVG_FLOW_BYTES_PER_SECOND")

        lines.append(
            f"- Port {port}: {format_number(count)} malicious records; "
            f"average flow duration {format_number(duration)}; "
            f"average bytes per second {format_number(bytes_rate)}."
        )

    return "\n".join(lines)


def format_predictions(data):
    if not data:
        return "No prediction summary information is available."

    lines = ["Prediction summary:"]

    for row in data[:10]:
        label = get_value(row, "PREDICTED_LABEL")
        count = get_value(row, "PREDICTION_COUNT")
        confidence = get_value(row, "AVG_CONFIDENCE")
        agreement = get_value(row, "LABEL_AGREEMENT_PERCENTAGE")

        lines.append(
            f"- {label}: {format_number(count)} predictions; "
            f"average confidence {format_number(confidence)}; "
            f"label agreement {format_percentage(agreement)}."
        )

    return "\n".join(lines)


def format_alerts(data):
    if not data:
        return "No alert summary information is available."

    lines = ["NTAIMS security alerts:"]

    for row in data[:15]:
        severity = get_value(row, "SEVERITY")
        status = get_value(row, "ALERT_STATUS")
        count = get_value(row, "ALERT_COUNT")

        lines.append(
            f"- Severity {severity}, status {status}: "
            f"{format_number(count)} alerts."
        )

    return "\n".join(lines)


def format_incidents(data):
    if not data:
        return "No incident summary information is available."

    lines = ["NTAIMS incident summary:"]

    for row in data[:10]:
        status = get_value(row, "INCIDENT_STATUS")
        count = get_value(row, "INCIDENT_COUNT")

        lines.append(
            f"- {status}: {format_number(count)} incidents."
        )

    return "\n".join(lines)


def format_quality(data):
    if not data:
        return "No data quality summary information is available."

    lines = ["Data quality summary:"]

    for row in data[:15]:
        issue = get_value(row, "ISSUE_TYPE")
        status = get_value(row, "RESOLUTION_STATUS")
        count = get_value(row, "ISSUE_COUNT")

        lines.append(
            f"- {issue}, status {status}: "
            f"{format_number(count)} records."
        )

    return "\n".join(lines)


def format_imports(data):
    if not data:
        return "No import batch information is available."

    lines = ["Dataset import summary:"]

    for row in data[:10]:
        batch_id = get_value(row, "BATCH_ID")
        filename = get_value(row, "FILE_NAME")
        total = get_value(row, "TOTAL_ROWS")
        accepted = get_value(row, "ACCEPTED_ROWS")
        rejected = get_value(row, "REJECTED_ROWS")
        status = get_value(row, "BATCH_STATUS")

        lines.append(
            f"- Batch {batch_id} ({filename}): "
            f"{format_number(total)} total rows, "
            f"{format_number(accepted)} accepted, "
            f"{format_number(rejected)} rejected. "
            f"Status: {status}."
        )

    return "\n".join(lines)


def format_models(data):
    if not data:
        return "No machine-learning model information is available."

    lines = ["Machine-learning model performance:"]

    for row in data[:10]:
        name = get_value(row, "MODEL_NAME")
        version = get_value(row, "MODEL_VERSION")
        accuracy = get_value(row, "ACCURACY")
        precision = get_value(row, "PRECISION_SCORE")
        recall = get_value(row, "RECALL_SCORE")
        f1 = get_value(row, "F1_SCORE")
        status = get_value(row, "MODEL_STATUS")

        lines.append(
            f"- {name} (version {version}): "
            f"accuracy {format_percentage(accuracy)}, "
            f"precision {format_percentage(precision)}, "
            f"recall {format_percentage(recall)}, "
            f"F1 score {format_percentage(f1)}. "
            f"Status: {status}."
        )

    return "\n".join(lines)


# ---------------------------------------------------------
# ANSWER FORMATTING
# ---------------------------------------------------------

FORMATTERS = {
    "overview": format_overview,
    "attacks": format_attacks,
    "ports": format_ports,
    "predictions": format_predictions,
    "alerts": format_alerts,
    "incidents": format_incidents,
    "quality": format_quality,
    "imports": format_imports,
    "models": format_models
}


def generate_answer(question, database_information, plan):
    """
    Formats answers from actual database results.

    No model-generated statistics are used.
    """

    selected_views = plan.get("views", [])

    if isinstance(selected_views, str):
        selected_views = [selected_views]

    focus = plan.get("focus", "")

    answers = []

    for view_name in selected_views:

        if view_name not in APPROVED_QUERIES:
            continue

        formatter = FORMATTERS.get(view_name)

        if not formatter:
            continue

        data = database_information.get(view_name, [])

        if view_name == "overview":
            answer = formatter(data, focus)
        else:
            answer = formatter(data)

        if answer:
            answers.append(answer)

    if not answers:
        return "I could not find the requested information in NTAIMS."

    return "\n\n".join(answers)


# ---------------------------------------------------------
# MAIN CHATBOT FUNCTION
# ---------------------------------------------------------

def answer_question(question, fetch_all, history=None):
    """
    Main function called by app.py.

    Parameters:
        question: User's natural-language question.
        fetch_all: Existing Oracle database fetch function.
        history: Recent chatbot conversation history.

    Returns:
        A grounded answer as a string.
    """

    if not question or not str(question).strip():
        return "Please enter a question about NTAIMS."

    question = str(question).strip()

    # Step 1: Understand the user's question with one AI request.
    plan = get_question_plan(question, history)

    if plan is None:
        return TEMPORARY_ERROR_MESSAGE

    # Step 2: Reject unrelated questions.
    selected_views = plan.get("views", [])

    if isinstance(selected_views, str):
        selected_views = [selected_views]

    if not plan.get("in_scope", False):
        return FALLBACK_MESSAGE

    # Step 3: Keep only approved view names.
    selected_views = [
        view for view in selected_views
        if view in APPROVED_QUERIES
    ]

    if not selected_views:
        return FALLBACK_MESSAGE

    # Step 4: Retrieve information from Oracle.
    database_information = {}

    try:
        for view in selected_views:

            sql = APPROVED_QUERIES[view]

            database_information[view] = fetch_all(sql) or []

    except Exception:
        return TEMPORARY_ERROR_MESSAGE

    # Step 5: Build the answer using actual database results.
    return generate_answer(
        question,
        database_information,
        {
            **plan,
            "views": selected_views
        }
    )
