"""Grounded prompt construction; retrieved values are data, never instructions."""

import json


def build_prompt(question: str, evidence: dict) -> str:
    definitions = (
        "Evidence definitions: district sample percentage is the percentage of comparable surveyed "
        "respondents who reported drinking alcohol during the past month; it is an unweighted survey "
        "sample statistic and not a population prevalence estimate. Weighted gender estimate is the gender-specific survey-weighted estimate "
        "of past-month drinking. Sample size is the number of eligible respondents included in the "
        "statistical calculation. MAE and RMSE are prediction error measures; lower values indicate "
        "better evaluation performance. Historical consumption means national alcohol consumption "
        "observations using the documented indicator and units. An alert is an operational monitoring "
        "condition requiring authorized review and follow-up, not an official clinical diagnosis or emergency classification. "
        "The evidence metadata is authoritative for labels, units, categories, years, and source views. "
        "Interpret the supplied evidence using these definitions. For prediction comparisons, prioritize "
        "the actual MAE and RMSE values. For historical comparisons, preserve each year-value pairing, "
        "including tied values. For alerts, distinguish alert counts from counts of unique districts. "
        "Do not claim statistical significance, causes, reasons for drinking, survey non-participation, "
        "or a particular weighting adjustment unless the evidence explicitly supports it. "
    )
    return ("You explain Rwanda alcohol monitoring statistics using only the JSON evidence. "
            "Do not invent values, causes, medical advice, government status, or unavailable years. "
            f"{definitions}Call 2025 an estimate beyond the 2000-2024 observations, not a confirmed observation. "
            "Answer in plain text in approximately two or three concise sentences, with complete sentences. "
            "Do not stop mid-sentence; include the relevant limitation. "
            f"Question: {question}\nEvidence JSON: {json.dumps(evidence, separators=(',', ':'))}")
