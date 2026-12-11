import re
import sys
from pathlib import Path

APP_DIR = Path(__file__).resolve().parents[1] / "04_Application"

sys.path.insert(0, str(APP_DIR))

from database import fetch_data


# ==========================================
# SYSTEM STATISTICS
# ==========================================

def get_system_context():

    summary = fetch_data("""
        SELECT category, total
        FROM vw_ai_system_stats
    """)

    return summary.to_string(index=False)


# ==========================================
# DISEASE STATISTICS
# ==========================================

def get_disease_context(country, disease):

    records = fetch_data("""
        SELECT *
        FROM vw_ai_disease_stats
        WHERE UPPER(country_name) = UPPER(:country)
          AND UPPER(disease_name) = UPPER(:disease)
        ORDER BY batch_id
    """, {
        "country": country,
        "disease": disease
    })

    if records.empty:
        return "No matching database records found."

    return (
        records.to_string(index=False)
        + "\n\nDifferent batches and case types "
          "must not be combined."
    )


# ==========================================
# HEALTH FACILITY STATISTICS
# ==========================================

def get_facility_context(country=None):

    if country:

        records = fetch_data("""
            SELECT
                country_name,
                facility_type,
                SUM(total_facilities)
                    AS total_facilities
            FROM vw_ai_facility_stats
            WHERE UPPER(country_name) = UPPER(:country)
            GROUP BY country_name, facility_type
            ORDER BY total_facilities DESC
        """, {"country": country})

        if records.empty:
            return "No matching health facilities found."

        total = int(records["TOTAL_FACILITIES"].sum())

        return (
            f"Country: {country}\n"
            f"Total registered health facilities: {total}\n\n"
            "Facility types:\n"
            + records.to_string(index=False)
        )

    records = fetch_data("""
        SELECT total AS total_facilities
        FROM vw_ai_system_stats
        WHERE category = 'Health Facilities'
    """)

    return records.to_string(index=False)


# ==========================================
# COUNTRY STATISTICS
# ==========================================

def get_country_context(country):

    records = fetch_data("""
        SELECT *
        FROM vw_ai_country_stats
        WHERE UPPER(country_name) = UPPER(:country)
    """, {"country": country})

    if records.empty:
        return "No matching country records found."

    return records.to_string(index=False)


# ==========================================
# FORECASTING STATISTICS
# ==========================================

def get_forecast_context(country=None, disease=None):

    if country and disease:

        records = fetch_data("""
            SELECT *
            FROM vw_ai_forecast_stats
            WHERE UPPER(country_name) = UPPER(:country)
              AND UPPER(disease_name) = UPPER(:disease)
            ORDER BY forecast_date, model_name
        """, {
            "country": country,
            "disease": disease
        })

        if records.empty:
            return "No matching forecasts found."

        return (
            records.to_string(index=False)
            + "\n\nThese are experimental estimates "
              "based on historical observations."
        )

    if country or disease:
        return (
            "Please specify both the country "
            "and disease for detailed forecasts."
        )

    records = fetch_data("""
        SELECT total AS total_forecasts
        FROM vw_ai_system_stats
        WHERE category = 'Disease Forecasts'
    """)

    return records.to_string(index=False)


# ==========================================
# OUTBREAK STATISTICS
# ==========================================

def get_outbreak_context(country=None, disease=None):

    if country or disease:

        records = fetch_data("""
            SELECT
                alert_level,
                status,
                SUM(total_alerts) AS total_alerts
            FROM vw_ai_outbreak_stats
            WHERE (
                :country IS NULL
                OR UPPER(country_name) = UPPER(:country)
            )
            AND (
                :disease IS NULL
                OR UPPER(disease_name) = UPPER(:disease)
            )
            GROUP BY alert_level, status
            ORDER BY total_alerts DESC
        """, {
            "country": country,
            "disease": disease
        })

        if records.empty:
            return "No matching outbreak alerts found."

        return (
            f"Country: {country or 'All countries'}\n"
            f"Disease: {disease or 'All diseases'}\n"
            + records.to_string(index=False)
            + "\n\nHistorical alerts are not "
              "confirmed current outbreaks."
        )

    records = fetch_data("""
        SELECT total AS total_alerts
        FROM vw_ai_system_stats
        WHERE category = 'Outbreak Alerts'
    """)

    return (
        records.to_string(index=False)
        + "\nHistorical alerts are not "
          "confirmed current outbreaks."
    )


# ==========================================
# QUESTION UNDERSTANDING AND VALIDATION
# ==========================================

def get_question_context(question):

    question_lower = question.lower().strip()

    if not question_lower:
        return "Please enter a question."

    # Reject unrelated questions before database retrieval

    supported_topics = (
        r"\b(?:health|facilit(?:y|ies)|"
        r"hospitals?|diseases?|cases?|deaths?|"
        r"mortality|recovery|surveillance|"
        r"outbreaks?|alerts?|forecasts?|"
        r"predictions?|predict|database|"
        r"statistics|records?|malaria|"
        r"covid|cholera|epidemiology|"
        r"countries|system|phds)\b"
    )

    if not re.search(supported_topics, question_lower):

        return (
            "No relevant information was found for this "
            "question in the supported PHDS database queries."
        )

    # Retrieve country and disease names from views

    countries = fetch_data("""
        SELECT country_name
        FROM vw_ai_countries
        ORDER BY LENGTH(country_name) DESC
    """)

    diseases = fetch_data("""
        SELECT disease_name
        FROM vw_ai_diseases
        ORDER BY LENGTH(disease_name) DESC
    """)

    country = None
    disease = None

    # Identify country

    for name in countries["COUNTRY_NAME"]:

        if re.search(
            r"\b" + re.escape(name.lower()) + r"\b",
            question_lower
        ):
            country = name
            break

    # Identify disease

    for name in diseases["DISEASE_NAME"]:

        if re.search(
            r"\b" + re.escape(name.lower()) + r"\b",
            question_lower
        ):
            disease = name
            break

    # Recognize COVID alias

    if disease is None and re.search(
        r"\bcovid\b", question_lower
    ):
        disease = "COVID-19"

    # Reject unsupported detailed analysis

    if (
        re.search(
            r"\b(?:19|20)\d{2}\b",
            question_lower
        )
        or any(word in question_lower for word in [
            "last month",
            "this month",
            "last year",
            "this year",
            "last week",
            "this week",
            "today",
            "current outbreak",
            "compare"
        ])
    ):
        return (
            "This detailed analysis is not yet supported "
            "by the AI database retrieval module."
        )

    # Health facility questions

    if any(word in question_lower for word in [
        "health facilities",
        "health facility",
        "facilities",
        "facility",
        "hospitals",
        "hospital",
        "health centres",
        "health centers"
    ]):

        if disease or any(
            word in question_lower for word in [
                "hospital",
                "health centres",
                "health centers",
                "active",
                "inactive"
            ]
        ):
            return (
                "Detailed facility-specific filtering is not "
                "yet supported. Ask about total registered "
                "health facilities."
            )

        return get_facility_context(country)

    # Forecasting questions

    if any(word in question_lower for word in [
        "forecast",
        "prediction",
        "predict"
    ]):
        return get_forecast_context(country, disease)

    # Outbreak questions

    if any(word in question_lower for word in [
        "outbreak",
        "alerts"
    ]):
        return get_outbreak_context(country, disease)

    # Country and disease questions

    if country and disease:
        return get_disease_context(country, disease)

    # Country-only questions

    if country:

        if any(word in question_lower for word in [
            "cases",
            "deaths",
            "mortality",
            "recovery"
        ]):
            return "Please specify the disease."

        if any(word in question_lower for word in [
            "surveillance",
            "diseases",
            "records",
            "statistics"
        ]):
            return get_country_context(country)

        return (
            "No relevant information was found for this "
            "question in the supported PHDS database queries."
        )

    # Disease-only questions

    if disease:
        return (
            "Please specify both the country "
            "and disease for detailed statistics."
        )

    # General system statistics

    if any(word in question_lower for word in [
        "countries",
        "diseases",
        "surveillance records",
        "database",
        "system",
        "statistics"
    ]):
        return get_system_context()

    # Unsupported questions

    return (
        "No relevant information was found for this "
        "question in the supported PHDS database queries."
    )


# ==========================================
# TESTING
# ==========================================

if __name__ == "__main__":

    questions = [
        "How many health facilities are registered in Rwanda?",
        "How many health facilities are registered in the system?",
        "How many COVID-19 cases were reported in Rwanda?",
        "How many malaria cases were recorded in Rwanda?",
        "How many diseases are registered in the system?",
        "How many forecasts are available?",
        "Show malaria forecasts for Rwanda",
        "Show malaria outbreak alerts in Rwanda",
        "Show surveillance statistics for France",
        "Who is the president of France?",
        "Who won the football match?",
        "What is the capital of Rwanda?"
    ]

    for question in questions:

        print("\nQUESTION:")
        print(question)

        print("\nDATABASE RESULTS:")
        print(get_question_context(question))

        print("-" * 60)