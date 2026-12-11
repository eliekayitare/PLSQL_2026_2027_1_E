"""Fixed, allow-listed queries against HEHE_RW_AI's eight approved views."""

from database import ai_connection
from ai_router import question_kind

QUERIES = {
    # HEHE_RW_AI receives grants on HEHE_RW-owned views. Owner qualification is
    # required because the restricted account intentionally has no synonyms.
    "district": "SELECT district_name, sample_size, sample_percent FROM HEHE_RW.VW_RW_DISTRICT_STATS ORDER BY sample_percent DESC, district_name",
    "demographic": "SELECT age_group, sample_size, drinkers, sample_percent FROM HEHE_RW.VW_RW_AGE_STATS ORDER BY age_group",
    "gender": "SELECT gender, weighted_percent, sample_size, drinkers FROM HEHE_RW.VW_RW_WEIGHTED_STATS WHERE group_type = 'NATIONAL' ORDER BY gender",
    "residence": "SELECT residence_type, sample_size, drinkers, sample_percent FROM HEHE_RW.VW_RW_RESIDENCE_STATS ORDER BY residence_type",
    "history": "SELECT observation_year, consumption_value FROM HEHE_RW.VW_RW_HISTORY_STATS ORDER BY observation_year",
    "prediction": "SELECT forecast_year, model_name, predicted_value, mae, rmse, is_selected FROM HEHE_RW.VW_RW_AI_FORECASTS ORDER BY model_name",
    "alert": "SELECT alert_type, status, total_alerts FROM HEHE_RW.VW_RW_AI_ALERT_SUMMARY ORDER BY alert_type, status",
}

SOURCES = {
    "district": ["VW_RW_DISTRICT_STATS"],
    "demographic": ["VW_RW_AGE_STATS", "VW_RW_GENDER_STATS", "VW_RW_RESIDENCE_STATS", "VW_RW_WEIGHTED_STATS"],
    "history": ["VW_RW_HISTORY_STATS"],
    "prediction": ["VW_RW_AI_FORECASTS"],
    "alert": ["VW_RW_AI_ALERT_SUMMARY"],
}


def retrieve(topic: str, question: str = "") -> dict:
    with ai_connection() as connection:
        cursor = connection.cursor()
        rows = {}
        selected_keys = None
        if topic == "demographic":
            text = question.lower()
            if any(word in text for word in ("male", "female", "gender", "women", "men")):
                keys = ("gender",)
            elif any(word in text for word in ("rural", "urban", "residence")):
                keys = ("residence",)
            elif any(word in text for word in ("age", "ages", "respondent", "participant")):
                keys = ("demographic",)
            else:
                keys = ("demographic", "gender", "residence")
            selected_keys = keys
            for key in keys:
                cursor.execute(QUERIES[key])
                rows[key] = [list(row) for row in cursor.fetchall()]
        else:
            cursor.execute(QUERIES[topic])
            rows[topic] = [list(row) for row in cursor.fetchall()]
    if selected_keys is None:
        source_views = SOURCES[topic]
    else:
        view_by_key = {"demographic": "VW_RW_AGE_STATS", "gender": "VW_RW_WEIGHTED_STATS", "residence": "VW_RW_RESIDENCE_STATS"}
        source_views = [view_by_key[key] for key in selected_keys]
    definitions = {
        "district": {"indicator": "district sample percentage", "unit": "percent", "classification": "unweighted comparable survey sample", "limitation": "not an official population prevalence estimate"},
        "demographic": {"indicator": "age, sex, or residence past-month drinking statistic", "unit": "percent", "limitation": "descriptive survey statistic; no causal or significance test is supplied"},
        "history": {"indicator": "historical national alcohol consumption", "unit": "litres per capita", "classification": "historical observation", "limitation": "not a forecast or causal explanation"},
        "prediction": {"indicator": "forecast and model evaluation", "unit": "forecast unit, MAE, and RMSE", "classification": "prediction beyond observed history", "limitation": "predictions are estimates, not confirmed observations"},
        "alert": {"indicator": "operational alert summary", "unit": "alert count", "classification": "monitoring condition", "limitation": "not a clinical diagnosis or emergency classification"},
    }
    return {"topic": topic, "intent_kind": question_kind(question), "source_views": source_views, "definitions": definitions.get(topic, {}), "rows": rows}
