"""Phase 7 RAG orchestration and deterministic fallback answers."""

import difflib
import re
from ai_prompt import build_prompt
from ai_retrieval import retrieve
from ai_router import question_intent, question_kind, route_question
from ai_validation import validate_answer
from ollama_client import generate


def _number(value, places: int = 2) -> str:
    return f"{float(value):.{places}f}".rstrip("0").rstrip(".")


_DISTRICT_STOP_WORDS = {
    "compare", "compared", "comparison", "does", "how", "what", "which", "district", "districts",
    "is", "are", "the", "a", "an", "to", "with", "and", "or", "versus", "vs", "higher", "lower",
}


def _district_matches(question: str, rows: list[list]) -> tuple[list[list], list[str], dict[str, str]]:
    """Match every requested district against names returned by the approved view."""
    names = [str(row[0]) for row in rows]
    normalized = {name.casefold(): name for name in names}
    found_names = []
    spans = []
    for name in sorted(names, key=len, reverse=True):
        for match in re.finditer(rf"(?<![A-Za-z]){re.escape(name)}(?![A-Za-z])", question, re.I):
            canonical = normalized[name.casefold()]
            if canonical.casefold() not in {value.casefold() for value in found_names}:
                found_names.append(canonical)
                spans.append((match.start(), canonical))
    suggestions = {}
    unresolved = []
    comparison = re.search(r"\b(?:compare|versus|vs\.?|higher|lower)\b", question, re.I)
    if comparison:
        # Comparison clauses make the requested names explicit even when a
        # misspelling prevents an exact match. Fuzzy matching only proposes a
        # view-derived name; it never silently substitutes one.
        clauses = re.split(r"\b(?:versus|vs\.?|and|to|with)\b", question, flags=re.I)
        for clause in clauses:
            words = re.findall(r"[A-Za-z][A-Za-z'-]*", clause)
            for word in words:
                if word.casefold() in _DISTRICT_STOP_WORDS or word.casefold() in normalized:
                    continue
                match = difflib.get_close_matches(word, names, n=1, cutoff=0.72)
                if match:
                    suggestions[word] = match[0]
                    unresolved.append(word)
                elif len(word) >= 4 and word.casefold() not in {value.casefold() for value in found_names}:
                    # Ignore ordinary question words, but preserve an
                    # unresolved comparison operand for clarification.
                    if word.casefold() not in {"explain", "show", "tell", "which", "one", "than", "sample", "percentages"}:
                        unresolved.append(word)
    selected = []
    by_name = {str(row[0]).casefold(): row for row in rows}
    for _, name in sorted(spans, key=lambda item: item[0]):
        selected.append(by_name[name.casefold()])
    for name in found_names:
        if by_name[name.casefold()] not in selected:
            selected.append(by_name[name.casefold()])
    return selected, list(dict.fromkeys(unresolved)), suggestions


def _district_clarification(question: str, rows: list[list]) -> str | None:
    selected, unresolved, suggestions = _district_matches(question, rows)
    if not unresolved:
        return None
    recognized = ", ".join(str(row[0]) for row in selected) or "none"
    hints = "; ".join(f"{bad} → {good}" for bad, good in suggestions.items())
    suggestion_text = f" Likely match: {hints}." if hints else ""
    available = ", ".join(str(row[0]) for row in rows)
    return (f"I could identify these requested districts: {recognized}. I could not identify: {', '.join(unresolved)}.{suggestion_text} "
            f"Please clarify using an approved district name. Available districts are: {available}.")


def deterministic_answer(question: str, evidence: dict) -> str:
    topic, rows = evidence["topic"], evidence["rows"]
    text = question.lower()
    kind = evidence.get("intent_kind", question_kind(question))
    if topic == "district":
        values = rows["district"]
        if kind == "district_methodology":
            return ("A district sample percentage is the unweighted share of comparable surveyed respondents in that district "
                    "who reported drinking during the past month. It describes this survey sample, so it should not be interpreted "
                    "as the alcohol-drinking prevalence of the entire district population; the approved evidence does not provide a population prevalence estimate.")
        comparison_requested = kind == "district_comparison" or re.search(r"\b(?:compare|versus|vs\.?|higher|lower)\b", text)
        if comparison_requested:
            clarification = _district_clarification(question, values)
            if clarification:
                return clarification
            selected, _, _ = _district_matches(question, values)
            if len(selected) >= 2:
                entries = [f"{row[0]} ({_number(row[2])}%)" for row in selected]
                differences = []
                baseline = selected[0]
                for row in selected[1:]:
                    difference = abs(float(baseline[2]) - float(row[2]))
                    higher = baseline[0] if float(baseline[2]) > float(row[2]) else row[0]
                    differences.append(f"{higher} is higher than the other by {_number(difference)} percentage points")
                return ("District comparison using unweighted sample percentages: " + "; ".join(entries) + ". "
                        + " and ".join(differences) + ". These percentages are the shares of comparable surveyed respondents reporting past-month drinking, "
                        "not population prevalence estimates.")
        if "how many" in text or "covered" in text:
            return f"The approved district statistics view contains {len(values)} district records. This is geographic coverage, not a population prevalence estimate."
        if "lowest" in text:
            row = min(values, key=lambda value: value[2])
            return f"{row[0]} has the lowest district sample percentage at {row[2]}%, meaning that percentage of comparable surveyed respondents reported drinking during the past month. This is not a population prevalence estimate."
        name = next((m.group(1) for m in [re.search(r"\b(?:in|for)\s+([A-Za-z]+)", question, re.I)] if m), None)
        if name:
            match = next((row for row in values if str(row[0]).lower() == name.lower()), None)
            if match: return f"{match[0]} has a district sample percentage of {match[2]}%, meaning that percentage of comparable surveyed respondents reported drinking during the past month. This is not a population prevalence estimate."
        top = values[:5]
        return "The five highest district sample percentages are: " + "; ".join(f"{r[0]} ({r[2]}%)" for r in top) + ". Each is the share of comparable surveyed respondents reporting past-month drinking, not evidence of a population-level problem."
    if topic == "demographic":
        if kind == "methodology":
            return "The approved aggregate views provide descriptive sample percentages and sex-specific weighted estimates, but no statistical test, p-value, confidence interval, causal analysis, or survey-weight adjustment explanation. Therefore this evidence cannot establish statistical significance or explain why the observed difference exists."
        if kind == "respondent_count":
            values = rows.get("demographic", [])
            comparable = sum(int(row[1]) for row in values)
            return f"The approved age-statistics view contains {comparable:,} comparable survey respondents across its age groups. This is the eligible comparable sample represented by the approved view, not a count of individual records exposed to the assistant."
        if any(word in text for word in ("difference", "compare", "comparison")) and any(word in text for word in ("male", "female", "gender", "men", "women")):
            values = rows.get("gender", [])
            if len(values) >= 2:
                labels = {"F": "Female", "M": "Male"}
                named = {labels.get(str(row[0]).upper(), str(row[0])): row for row in values}
                male = named.get("Male")
                female = named.get("Female")
                if male and female:
                    difference = round(abs(float(male[1]) - float(female[1])), 2)
                    sample_size = sum(int(row[2]) for row in values)
                    drinkers = sum(int(row[3]) for row in values)
                    overall = round(100 * drinkers / sample_size, 2) if sample_size else 0
                    return (f"Male weighted past-month drinking was {float(male[1]):.2f}%, compared with {float(female[1]):.2f}% for female respondents, "
                            f"a difference of {difference:.2f} percentage points. The overall unweighted comparable-sample percentage was "
                            f"{overall:.2f}%; this overall sample figure must not be confused with either sex-specific weighted estimate.")
        if "male" in text or "female" in text or "women" in text or "men" in text:
            labels = {"F": "Female", "M": "Male"}
            return "Weighted national estimates are: " + "; ".join(f"{labels.get(str(r[0]).upper(), r[0])} ({r[1]}%)" for r in rows["gender"]) + ". Male and female weights are reported separately."
        if "rural" in text or "urban" in text or "residence" in text:
            return "Residence sample percentages are: " + "; ".join(f"{r[0]} ({_number(r[3])}%)" for r in rows["residence"]) + ". These are unweighted sample percentages."
        return "Age-group unweighted sample percentages are: " + "; ".join(f"ages {r[0]} ({_number(r[3])}%)" for r in rows["demographic"]) + "."
    if topic == "history":
        values = rows["history"]
        if any(word in text for word in ("suggest", "interpret", "meaning", "need for")):
            return f"The available historical measurements changed from {_number(values[0][1])} litres per capita in {values[0][0]} to {_number(values[-1][1])} in {values[-1][0]}. This supports continued monitoring, but the historical change does not prove that the same rate will continue and is not a causal explanation."
        if "how many" in text: return f"There are {len(values)} historical observations, covering {values[0][0]}-{values[-1][0]} (WHO historical measurements)."
        if "2000" in text and "2024" not in text:
            return f"The historical observation for 2000 was {_number(values[0][1])} litres per capita. This is a historical measurement, not a forecast."
        if "between" in text or "changed" in text or "trend" in text:
            return f"Historical consumption was {_number(values[0][1])} litres per capita in {values[0][0]} and {_number(values[-1][1])} litres per capita in {values[-1][0]}. These are historical measurements, not forecasts."
        latest = values[-1]
        return f"The latest available historical observation is {latest[0]} at {_number(latest[1])} litres per capita. Historical observations are distinct from forecasts."
    if topic == "prediction":
        values = rows["prediction"]
        details = "; ".join(
            f"{r[1]} for {r[0]}: predicted value {_number(r[2])} litres, MAE {_number(r[3])}, RMSE {_number(r[4])}, selected={r[5]}"
            for r in values
        )
        selected = next((r for r in values if str(r[5]).upper() in {"Y", "YES", "TRUE", "1"} or r[5] is True or r[5] == 1), None)
        selected_text = f" The evidence marks {selected[1]} as selected." if selected else " No selected model is marked in the supplied evidence."
        return f"Prediction comparison: {details}.{selected_text} Lower MAE and RMSE indicate better evaluation performance; predicted values are estimates beyond the observed history."
    counts = rows["alert"]
    if kind == "alert_purpose":
        return ("Monitoring alerts identify aggregate observations that meet the system's configured operational conditions so authorized users can review the underlying evidence and follow up. "
                "They are monitoring indicators, not clinical diagnoses, proof of causation, or automatic instructions to change data.")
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
    deterministic_kinds = {"alert_purpose", "district_methodology", "district_comparison", "gender_comparison", "methodology", "prediction_comparison", "historical_trend", "respondent_count"}
    deterministic_prediction = topic == "prediction"
    if intent == "numerical" or deterministic_prediction or evidence.get("intent_kind") in deterministic_kinds:
        return {"answer": fallback, "source_views": evidence["source_views"], "source": "Database-generated answer from current approved Oracle aggregate views.", "statistics": evidence["rows"], "generated_by": "deterministic", "intent": intent, "topic": topic, "limitations": ["An exact numerical answer was returned directly from the database; Ollama was not needed.", "Survey sample percentages are not official district population prevalence estimates."]}
    model_answer, model_error, telemetry = generate(build_prompt(question, evidence))
    if model_answer and validate_answer(model_answer, evidence):
        return {"answer": model_answer, "source_views": evidence["source_views"], "source": "Qwen-generated response via local Ollama using current aggregate statistics from approved Oracle views.", "statistics": evidence["rows"], "generated_by": "ollama", "intent": intent, "topic": topic, "limitations": ["Survey sample percentages are not official population prevalence estimates.", "Statistical association does not establish causation."], "telemetry": telemetry}
    return {"answer": fallback, "source_views": evidence["source_views"], "source": "Database-generated fallback explanation from current approved Oracle aggregate views.", "statistics": evidence["rows"], "generated_by": "deterministic", "intent": intent, "topic": topic, "limitations": [model_error or "The model response did not pass the factual consistency check; the database-generated answer was returned.", "Survey sample percentages are not official population prevalence estimates."], "telemetry": telemetry}
