"""Phase 7 RAG orchestration and deterministic fallback answers."""

import re
from ai_prompt import build_prompt
from ai_retrieval import retrieve
from ai_router import question_intent, route_question
from ai_validation import validate_answer
from ollama_client import generate


def deterministic_answer(question: str, evidence: dict) -> str:
    topic, rows = evidence["topic"], evidence["rows"]
    text = question.lower()
    if topic == "district":
        values = rows["district"]
        if "how many" in text or "covered" in text:
            return f"The approved district statistics view contains {len(values)} district records. This is geographic coverage, not a population prevalence estimate."
        if "lowest" in text:
            row = min(values, key=lambda value: value[2])
            return f"{row[0]} has the lowest district sample percentage at {row[2]}%, meaning that percentage of comparable surveyed respondents reported drinking during the past month. This is not a population prevalence estimate."
        if "compare" in text:
            names = re.findall(r"\b(Gisagara|Rulindo|Gakenke|Nyaruguru|Nyamagabe|Gasabo)\b", question, re.I)
            selected = [row for row in values if row[0].lower() in {name.lower() for name in names}]
            if selected:
                return "District comparison using sample percentages: " + "; ".join(f"{row[0]} ({row[2]}%)" for row in selected) + ". Each percentage is the share of comparable surveyed respondents reporting past-month drinking, not a population prevalence estimate."
        name = next((m.group(1) for m in [re.search(r"\b(?:in|for)\s+([A-Za-z]+)", question, re.I)] if m), None)
        if name:
            match = next((row for row in values if str(row[0]).lower() == name.lower()), None)
            if match: return f"{match[0]} has a district sample percentage of {match[2]}%, meaning that percentage of comparable surveyed respondents reported drinking during the past month. This is not a population prevalence estimate."
        top = values[:5]
        return "The five highest district sample percentages are: " + "; ".join(f"{r[0]} ({r[2]}%)" for r in top) + ". Each is the share of comparable surveyed respondents reporting past-month drinking, not evidence of a population-level problem."
    if topic == "demographic":
        if any(word in text for word in ("suggest", "interpret", "difference", "meaning")) and ("male" in text or "female" in text or "gender" in text):
            values = rows.get("gender", [])
            if len(values) >= 2:
                labels = {"F": "Female", "M": "Male"}
                named = {labels.get(str(row[0]).upper(), str(row[0])): row[1] for row in values}
                return f"The weighted estimates are {named.get('Male', 'Male unavailable')} for men and {named.get('Female', 'Female unavailable')} for women. The difference is consistent with a substantial gender gap in this survey, but the data does not establish why it exists or prove causation."
        if "male" in text or "female" in text or "women" in text or "men" in text:
            labels = {"F": "Female", "M": "Male"}
            return "Weighted national estimates are: " + "; ".join(f"{labels.get(str(r[0]).upper(), r[0])} ({r[1]}%)" for r in rows["gender"]) + ". Male and female weights are reported separately."
        if "rural" in text or "urban" in text or "residence" in text:
            return "Residence sample percentages are: " + "; ".join(f"{r[0]} ({r[3]}%)" for r in rows["residence"]) + ". These are unweighted sample percentages."
        return "Age-group unweighted sample percentages are: " + "; ".join(f"ages {r[0]} ({r[3]}%)" for r in rows["demographic"]) + "."
    if topic == "history":
        values = rows["history"]
        if any(word in text for word in ("suggest", "interpret", "meaning", "need for")):
            return f"The available historical measurements rise from {values[0][1]} litres per capita in {values[0][0]} to {values[-1][1]} in {values[-1][0]}. This supports continued monitoring, but the historical increase does not prove that the same rate will continue and is not a causal explanation."
        if "how many" in text: return f"There are {len(values)} historical observations, covering {values[0][0]}-{values[-1][0]} (WHO historical measurements)."
        if "2000" in text and "2024" not in text:
            return f"The historical observation for 2000 was {values[0][1]} litres per capita. This is a historical measurement, not a forecast."
        if "between" in text or "changed" in text or "trend" in text:
            return f"Historical consumption was {values[0][1]} litres per capita in {values[0][0]} and {values[-1][1]} litres per capita in {values[-1][0]}. These are historical measurements, not forecasts."
        latest = values[-1]
        return f"The latest available historical observation is {latest[0]} at {latest[1]} litres per capita. Historical observations are distinct from forecasts."
    if topic == "prediction":
        values = rows["prediction"]
        details = "; ".join(
            f"{r[1]} for {r[0]}: predicted value {r[2]} litres, MAE {r[3]}, RMSE {r[4]}, selected={r[5]}"
            for r in values
        )
        selected = next((r for r in values if str(r[5]).upper() in {"Y", "YES", "TRUE", "1"} or r[5] is True or r[5] == 1), None)
        selected_text = f" The evidence marks {selected[1]} as selected." if selected else " No selected model is marked in the supplied evidence."
        return f"Prediction comparison: {details}.{selected_text} Lower MAE and RMSE indicate better evaluation performance; predicted values are estimates beyond the observed history."
    counts = rows["alert"]
    if any(word in text for word in ("suggest", "interpret", "consider", "respond")):
        return "The approved alert summary indicates current open alert counts that should be reviewed with their underlying evidence and verified conditions. Alert counts alone do not establish emergency severity or justify a specific intervention, and the approved view does not provide unsupported district details."
    return "Current alert summary: " + "; ".join(f"{r[0]} {r[1]} = {r[2]}" for r in counts) + ". Only aggregate counts are available in the approved view."


def answer_question(question: str) -> dict:
    topic = route_question(question)
    if not topic:
        return {"answer": "I can answer only supported aggregate questions about districts, demographics, historical trends, predictions, and alert counts. Private records, credentials, arbitrary SQL, causal claims, and unavailable years are outside this assistant's scope.", "source_views": [], "generated_by": "deterministic", "limitations": ["The question was unsupported or requested restricted information."]}
    intent = question_intent(question)
    evidence = retrieve(topic, question)
    fallback = deterministic_answer(question, evidence)
    deterministic_prediction = topic == "prediction"
    if intent == "numerical" or deterministic_prediction:
        return {"answer": fallback, "source_views": evidence["source_views"], "source": "Database-generated answer from current approved Oracle aggregate views.", "statistics": evidence["rows"], "generated_by": "deterministic", "intent": intent, "topic": topic, "limitations": ["An exact numerical answer was returned directly from the database; Ollama was not needed.", "Survey sample percentages are not official district population prevalence estimates."]}
    model_answer, model_error, telemetry = generate(build_prompt(question, evidence))
    if model_answer and validate_answer(model_answer, evidence):
        return {"answer": model_answer, "source_views": evidence["source_views"], "source": "Current aggregate statistics from approved Oracle views.", "statistics": evidence["rows"], "generated_by": "ollama", "intent": intent, "topic": topic, "limitations": ["Survey sample percentages are not official population prevalence estimates.", "Statistical association does not establish causation."], "telemetry": telemetry}
    return {"answer": fallback, "source_views": evidence["source_views"], "source": "Database-generated fallback explanation from current approved Oracle aggregate views.", "statistics": evidence["rows"], "generated_by": "deterministic", "intent": intent, "topic": topic, "limitations": [model_error or "The model response did not pass the factual consistency check; the database-generated answer was returned.", "Survey sample percentages are not official population prevalence estimates."], "telemetry": telemetry}
