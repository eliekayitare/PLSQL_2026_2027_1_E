"""Conservative output check: unexpected numeric claims cause deterministic fallback."""

import math
import re


def _numbers_after_label(answer: str, labels: str) -> list[float]:
    pattern = rf"\b(?:{labels})\b\s*(?:is|are|of|=|:)?\s*([-+]?\d+(?:\.\d+)?)"
    return [float(value) for value in re.findall(pattern, answer, re.I)]


def _matches_any(number: float, values: list[float]) -> bool:
    return any(math.isclose(number, value, rel_tol=0.001, abs_tol=0.05) for value in values)


def _validate_prediction_answer(answer: str, evidence: dict) -> bool:
    rows = evidence["rows"].get("prediction", [])
    if not rows:
        return False
    predicted_values = [float(row[2]) for row in rows]
    mae_values = [float(row[3]) for row in rows]
    rmse_values = [float(row[4]) for row in rows]

    # A metric label must be followed by a value from that metric's column.
    for number in _numbers_after_label(answer, r"MAE|mean absolute error"):
        if not _matches_any(number, mae_values):
            return False
    for number in _numbers_after_label(answer, r"RMSE|root mean squared error"):
        if not _matches_any(number, rmse_values):
            return False
    # Forecast/prediction values must be drawn from the predicted_value column.
    for number in _numbers_after_label(answer, r"predicted value|predicted|forecast(?:ed)? value|forecast(?:ed)?"):
        if not _matches_any(number, predicted_values):
            return False

    # If the answer makes a named lower-error comparison, verify it against the rows.
    models = {str(row[1]).lower(): row for row in rows}
    for model_name, row in models.items():
        if re.search(rf"\b{re.escape(model_name)}\b[^.]*\blower\s+(?:MAE|RMSE|errors?)\b", answer, re.I):
            for other_name, other in models.items():
                if other_name != model_name and not (float(row[3]) < float(other[3]) and float(row[4]) < float(other[4])):
                    return False

    return len(answer) <= 3000


def _validate_district_answer(answer: str) -> bool:
    lowered = answer.lower().replace("-", " ")
    # Qwen may add interpretation, but it must retain the documented survey meaning.
    definition_terms = ("sample", "survey", "past month")
    if not all(term in lowered for term in definition_terms):
        return False
    unsupported_population_claims = (
        r"(?:show|indicate|prove|demonstrate|confirm|reflect)\w*\s+(?:a\s+)?(?:widespread|population[- ]level|general population)",
        r"(?:widespread|population[- ]level|general population)\s+(?:alcohol|drinking|problem|prevalence)",
        r"most people\s+(?:drink|consume|use alcohol)",
    )
    return not any(re.search(pattern, lowered) for pattern in unsupported_population_claims)


def _gender_values(evidence: dict) -> tuple[dict[str, float], float | None]:
    """Return sex-specific weighted values and the comparable unweighted total."""
    weighted = {}
    total_sample = total_drinkers = 0
    for row in evidence.get("rows", {}).get("gender", []):
        if len(row) < 4:
            return {}, None
        gender, weighted_percent, sample_size, drinkers = row[:4]
        weighted[str(gender).upper()] = float(weighted_percent)
        total_sample += int(sample_size)
        total_drinkers += int(drinkers)
    overall = round(100 * total_drinkers / total_sample, 2) if total_sample else None
    return weighted, overall


def _validate_gender_answer(answer: str, evidence: dict) -> bool:
    weighted, overall = _gender_values(evidence)
    if not weighted or overall is None:
        return False
    lowered = answer.lower()
    # A sex-specific weighted estimate must never be presented as the overall
    # comparable-sample percentage. Check each sentence so the model may still
    # report both values when they are correctly distinguished.
    for sentence in re.split(r"(?<=[.!?])\s+", lowered):
        if not re.search(r"\b(?:male|female|men|women|gender)\b", sentence):
            continue
        numbers = [float(value) for value in re.findall(r"(?<![A-Za-z])\d+(?:\.\d+)?", sentence)]
        if re.search(r"\b(?:overall|total|combined|national)\b", sentence) and "%" in sentence:
            overall_numbers = [float(value) for value in re.findall(
                r"\b(?:overall|total|combined|national)\b[^.?!%]{0,45}?\b(\d+(?:\.\d+)?)\s*%",
                sentence,
            )]
            overall_numbers.extend(float(value) for value in re.findall(
                r"\b(\d+(?:\.\d+)?)\s*%[^.?!]{0,45}?\b(?:overall|total|combined|national)\b",
                sentence,
            ))
            if overall_numbers and any(not math.isclose(number, overall, rel_tol=0.001, abs_tol=0.05) for number in overall_numbers):
                return False
        if re.search(r"\b(?:male|men)\b", sentence) and weighted.get("M") is not None:
            if re.search(r"\b(?:male|men)\b[^.?!%]{0,80}(?:overall|total|combined)", sentence) and any(math.isclose(number, weighted["M"], rel_tol=0.001, abs_tol=0.05) for number in numbers):
                return False
        if re.search(r"\b(?:female|women)\b", sentence) and weighted.get("F") is not None:
            if re.search(r"\b(?:female|women)\b[^.?!%]{0,80}(?:overall|total|combined)", sentence) and any(math.isclose(number, weighted["F"], rel_tol=0.001, abs_tol=0.05) for number in numbers):
                return False
    return True


def _validate_supported_claims(answer: str) -> bool:
    """Reject affirmative claims not represented by the approved evidence."""
    negative = re.compile(r"\b(?:not|no|never|cannot|can't|does not|do not|doesn't|insufficient| unavailable|unable to)\b", re.I)
    for sentence in re.split(r"(?<=[.!?])\s+", answer.lower()):
        if re.search(r"\b(?:statistically significant|significant difference|p[- ]?value|confidence interval)\b", sentence) and not negative.search(sentence):
            return False
        if re.search(r"\b(?:cause|causes|caused|causal|reason for|because of)\b", sentence) and not negative.search(sentence):
            return False
        if re.search(r"\bnon[- ]participation\b", sentence) and not negative.search(sentence):
            return False
        if re.search(r"\b(?:diagnos(?:e|is|ed)|medical condition)\b", sentence) and not negative.search(sentence):
            return False
        if re.search(r"\b(?:will definitely|guarantee|certain to|will continue)\b", sentence) and not negative.search(sentence):
            return False
        if re.search(r"\b(?:weight(?:ed|ing)?|survey weights?)\b[^.?!]{0,60}\b(?:correct|adjust|account|represent|calibrat)", sentence) and not negative.search(sentence):
            return False
    return True


def validate_answer(answer: str, evidence: dict) -> bool:
    if not _validate_supported_claims(answer):
        return False
    if evidence.get("topic") == "prediction":
        return _validate_prediction_answer(answer, evidence)
    if evidence.get("topic") == "district":
        if not _validate_district_answer(answer):
            return False
    if evidence.get("topic") == "demographic" and "gender" in evidence.get("rows", {}):
        if not _validate_gender_answer(answer, evidence):
            return False
    allowed = []
    for rows in evidence["rows"].values():
        for row in rows:
            allowed.extend(float(value) for value in row if isinstance(value, (int, float)) and not isinstance(value, bool))
    derived = [abs(left - right) for left in allowed for right in allowed if left != right and abs(left - right) <= 100]
    allowed.extend(derived)
    for token in re.findall(r"(?<![A-Za-z])\d+(?:\.\d+)?", answer):
        number = float(token)
        if not any(math.isclose(number, value, rel_tol=0.001, abs_tol=0.05) for value in allowed) and token not in {"15", "19", "20", "29", "30", "39", "40", "49", "100", "2000", "2020", "2024", "2025"}:
            return False
    return len(answer) <= 3000
