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


def validate_answer(answer: str, evidence: dict) -> bool:
    if evidence.get("topic") == "prediction":
        return _validate_prediction_answer(answer, evidence)
    if evidence.get("topic") == "district":
        if not _validate_district_answer(answer):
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
