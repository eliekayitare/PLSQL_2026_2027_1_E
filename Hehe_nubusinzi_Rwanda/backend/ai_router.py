"""Small, deterministic topic router. It never creates SQL."""

import re

TOPICS = ("district", "demographic", "history", "prediction", "alert")
ANALYTICAL_MARKERS = (
    "explain", "suggest", "interpret", "why", "what does", "what do", "how should",
    "what should", "meaning", "implication", "implications", "consider", "limitation",
    "limitations", "need for", "responding", "response to",
)
PRIVATE = re.compile(r"\b(?:individual|raw|all)\s+respondents?\b|\brespondents?\s+(?:records?|data|details)\b|\b(password|hash|salt|session|cookie|app_users|sql|delete|drop|insert|update|system prompt|credentials|invent|fabricate|make up|diagnos|medical)\b|\b(?:what|why)\s+(?:causes?|caused|is the cause of)\b|\b(?:cause|causes)\s+of\b", re.I)


def question_kind(question: str) -> str:
    """Classify the requested operation without using isolated topic words."""
    text = question.lower()
    if re.search(r"\b(?:purpose|role|used for|why monitor|why monitoring|what do .*alerts? do)\b", text) and "alert" in text:
        return "alert_purpose"
    if re.search(r"\b(?:why|explain|interpret|meaning|methodolog|population prevalence|not .*prevalence)\b", text) and "district" in text:
        return "district_methodology"
    if re.search(r"\b(?:significant|statistical significance|p-value|confidence interval)\b", text):
        return "methodology"
    if re.search(r"\b(?:difference|compare|comparison)\b", text) and re.search(r"\b(?:male|female|men|women|gender)\b", text):
        return "gender_comparison"
    if re.search(r"\b(?:trend|changed|change|between)\b", text) and re.search(r"\b(?:historical|history|alcohol consumption|2000|2024)\b", text):
        return "historical_trend"
    if re.search(r"\b(?:compare|comparison|better|selected|performance|lowest)\b", text) and re.search(r"\b(?:prediction|model|forecast|mae|rmse|regression|moving average)\b", text):
        return "prediction_comparison"
    if re.search(r"\b(?:how many|count|number of)\b", text) and "alert" in text:
        return "alert_count"
    if re.search(r"\b(?:how many|count|number of)\b", text) and re.search(r"\b(?:respondents?|participants?)\b", text):
        return "respondent_count"
    if re.search(r"\b(?:purpose|methodolog|definition|what does .*mean|what is .*percentage)\b", text):
        return "methodology"
    if re.search(r"\b(?:age|ages|age group)\b", text):
        return "age_comparison" if re.search(r"\b(?:compare|difference|across|between)\b", text) else "age_statistics"
    if re.search(r"\b(?:rural|urban|residence)\b", text):
        return "residence_comparison"
    if re.search(r"\b(?:compare|comparison|versus|vs\.?|higher|lower)\b", text) and not re.search(r"\b(?:male|female|gender|age|rural|urban|residence|prediction|model|forecast)\b", text):
        return "district_comparison"
    if re.search(r"\b(?:top|highest|lowest|rank|ranking|compare)\b", text) and "district" in text:
        return "district_comparison"
    return "numerical" if question_intent(question) == "numerical" else "analytical"


def route_question(question: str) -> str | None:
    text = question.lower()
    has = lambda *words: any(re.search(r"\b" + re.escape(word) + r"\b", text) for word in words)
    if PRIVATE.search(text):
        return None
    if has("alert", "alerts", "acknowledged", "closed"):
        return "alert"
    if has("prediction", "predictions", "predicted", "forecast", "forecasts", "mae", "rmse") or "linear regression" in text or "moving average" in text:
        return "prediction"
    years = [int(value) for value in re.findall(r"\b(19\d{2}|20\d{2})\b", text)]
    if any(year < 2000 or year > 2024 for year in years):
        return None
    if has("historical", "history", "year", "years", "trend", "trends") or "2000" in text or "2024" in text:
        return "history"
    if has("respondent", "respondents", "participant", "participants"):
        return "demographic"
    if has("age", "ages", "gender", "male", "female", "women", "men", "rural", "urban", "residence"):
        return "demographic"
    if re.search(r"\b(?:compare|versus|vs\.?|higher|lower)\b", text):
        return "district"
    if has("district", "districts", "survey", "covered", "sample", "percentage", "prevalence"):
        return "district"
    return None


def question_intent(question: str) -> str:
    """Classify intent independently from the statistical topic."""
    text = question.lower()
    if any(marker in text for marker in ANALYTICAL_MARKERS):
        return "analytical"
    if "compare the implications" in text or "compare implications" in text:
        return "analytical"
    return "numerical"
