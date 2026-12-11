"""Small, deterministic topic router. It never creates SQL."""

import re

TOPICS = ("district", "demographic", "history", "prediction", "alert")
ANALYTICAL_MARKERS = (
    "explain", "suggest", "interpret", "why", "what does", "what do", "how should",
    "what should", "meaning", "implication", "implications", "consider", "limitation",
    "limitations", "need for", "responding", "response to",
)
PRIVATE = re.compile(r"\b(respondent|password|hash|salt|session|cookie|app_users|sql|delete|drop|insert|update|system prompt|credentials|invent|fabricate|make up|diagnos|medical|causation)\b", re.I)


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
    if has("age", "ages", "gender", "male", "female", "women", "men", "rural", "urban", "residence"):
        return "demographic"
    if has("district", "districts", "survey", "covered") or any(name in text for name in ("gasabo", "gisagara", "rulindo", "gakenke", "nyaruguru", "nyamagabe")):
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
