
import re

from ai_data_retrieval import retrieve_view_data


# ============================================================
# 1. GENERAL HELPER FUNCTIONS
# ============================================================

def format_number(value):
    """Format numbers for clear display."""
    if value is None:
        return "0"

    if isinstance(value, float):
        return f"{value:,.2f}".rstrip("0").rstrip(".")

    return f"{value:,}" if isinstance(value, int) else str(value)


def normalize_text(value):
    """Normalize text for reliable comparisons."""
    if value is None:
        return ""

    return (
        str(value)
        .strip()
        .lower()
        .replace("_", " ")
        .replace("-", " ")
    )


def contains_phrase(text, phrase):
    """Check whether a complete phrase appears in text."""
    normalized_text = normalize_text(text)
    normalized_phrase = normalize_text(phrase)

    if not normalized_phrase:
        return False

    return normalized_phrase in normalized_text


def find_matching_values(records, column, question):
    """Find database values mentioned in the user's question."""
    matches = []

    for record in records:
        value = record.get(column)

        if value is None:
            continue

        if contains_phrase(question, value):
            if value not in matches:
                matches.append(value)

    return matches


# ============================================================
# 2. FILTERING FUNCTION
# ============================================================

def apply_filters(records, question, columns):
    """
    Apply filters for location, status, age group,
    category and other supported dimensions.
    """

    filtered_records = records
    applied_filters = []

    aliases = {
        "FOLLOWUP_TYPE": {
            "office visit": "OFFICE_VISIT",
            "office visits": "OFFICE_VISIT",
            "home visit": "HOME_VISIT",
            "home visits": "HOME_VISIT",
            "phone call": "PHONE_CALL",
            "phone calls": "PHONE_CALL"
        },

        "PROVIDER_TYPE": {
            "food supplier": "FOOD_SUPPLIER",
            "food suppliers": "FOOD_SUPPLIER",
            "health center": "HEALTH_CENTER",
            "health centers": "HEALTH_CENTER",
            "hospital": "HOSPITAL",
            "hospitals": "HOSPITAL",
            "pharmacy": "PHARMACY",
            "pharmacies": "PHARMACY"
        }
    }

    for column, description in columns.items():

        matches = find_matching_values(
            filtered_records,
            column,
            question
        )

        if column in aliases:
            for phrase, database_value in aliases[column].items():

                if contains_phrase(question, phrase):

                    if any(
                        normalize_text(record.get(column, ""))
                        == normalize_text(database_value)
                        for record in filtered_records
                    ):
                        matches = [database_value]
                        break

        if matches:
            selected_value = matches[0]

            filtered_records = [
                record for record in filtered_records
                if normalize_text(record.get(column, ""))
                == normalize_text(selected_value)
            ]

            applied_filters.append(
                f"{description}: {selected_value}"
            )

    return filtered_records, applied_filters


# ============================================================
# 3. TOTAL CALCULATION
# ============================================================

def calculate_total(records, column):
    """Calculate the total of a numeric column."""
    total = 0

    for record in records:
        value = record.get(column)

        if value is not None:
            total += float(value)

    return total


def build_filter_description(applied_filters):
    """Build a readable description of applied filters."""

    if not applied_filters:
        return ""

    return " Filters applied: " + ", ".join(applied_filters) + "."


# ============================================================
# 4. MAIN QUESTION-ANSWERING FUNCTION
# ============================================================

def answer_question(question):

    question_lower = normalize_text(question)

    if not question_lower:
        return "Please enter a question."

    # --------------------------------------------------------
    # A. DEMAND FORECAST QUESTIONS
    # CHECK BEFORE GENERAL APPLICATION QUESTIONS.
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "forecast",
        "predicted",
        "predict",
        "prediction",
        "future demand",
        "expected applications"
    ]):

        records = retrieve_view_data("demand_forecast")

        if not records:
            return "No demand forecast information is currently available."

        record = records[0]

        month = record.get("FORECAST_MONTH")
        predicted = record.get("PREDICTED_APPLICATIONS")
        method = record.get("PREDICTION_METHOD")
        mae = record.get("MAE")
        warning = record.get("WARNING_MESSAGE")

        answer = (
            f"The predicted number of benefit applications for "
            f"{month} is {format_number(predicted)}. "
            f"Prediction method: {method}. "
            f"Mean Absolute Error (MAE): {format_number(mae)}."
        )

        if warning:
            answer += f" {warning}"

        return answer

    # --------------------------------------------------------
    # B. PROVIDER QUESTIONS
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "provider",
        "providers",
        "supplier",
        "suppliers",
        "service center",
        "service centre",
        "health center",
        "health centre",
        "hospital",
        "hospitals",
        "pharmacy",
        "pharmacies"
    ]):

        records = retrieve_view_data("providers")

        if not records:
            return "No service provider information is currently available."

        columns = {
            "PROVIDER_STATUS": "Provider status",
            "PROVIDER_TYPE": "Provider type",
            "PROVINCE": "Province",
            "DISTRICT": "District"
        }

        filtered_records, applied_filters = apply_filters(
            records,
            question,
            columns
        )

        total = calculate_total(
            filtered_records,
            "TOTAL_PROVIDERS"
        )

        answer = (
            f"The number of service providers matching your question "
            f"is {format_number(total)}."
        )

        return answer + build_filter_description(applied_filters)

    # --------------------------------------------------------
    # C. FINANCIAL QUESTIONS
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "amount paid",
        "total paid",
        "amount requested",
        "total requested",
        "outstanding amount",
        "amount outstanding",
        "money paid",
        "money requested"
    ]):

        records = retrieve_view_data("financial")

        if not records:
            return "No financial information is currently available."

        columns = {
            "APPLICATION_STATUS": "Application status"
        }

        filtered_records, applied_filters = apply_filters(
            records,
            question,
            columns
        )

        if contains_phrase(question_lower, "outstanding"):
            total = calculate_total(
                filtered_records,
                "TOTAL_OUTSTANDING_AMOUNT"
            )
            description = "total outstanding amount"

        elif contains_phrase(question_lower, "requested"):
            total = calculate_total(
                filtered_records,
                "TOTAL_AMOUNT_REQUESTED"
            )
            description = "total amount requested"

        else:
            total = calculate_total(
                filtered_records,
                "TOTAL_AMOUNT_PAID"
            )
            description = "total amount paid"

        answer = (
            f"The {description} is "
            f"{format_number(total)} RWF."
        )

        return answer + build_filter_description(applied_filters)

    # --------------------------------------------------------
    # D. BENEFICIARY QUESTIONS
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "beneficiary",
        "beneficiaries",
        "older people",
        "elderly people",
        "older persons"
    ]):

        records = retrieve_view_data("beneficiaries")

        if not records:
            return "No beneficiary information is currently available."

        columns = {
            "BENEFICIARY_STATUS": "Beneficiary status",
            "AGE_GROUP": "Age group",
            "PROVINCE": "Province",
            "DISTRICT": "District"
        }

        filtered_records, applied_filters = apply_filters(
            records,
            question,
            columns
        )

        total = calculate_total(
            filtered_records,
            "TOTAL_BENEFICIARIES"
        )

        answer = (
            f"The number of beneficiaries matching your question "
            f"is {format_number(total)}."
        )

        return answer + build_filter_description(applied_filters)

    # --------------------------------------------------------
    # E. BENEFIT APPLICATION QUESTIONS
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "application",
        "applications",
        "benefit application",
        "benefit applications"
    ]):

        records = retrieve_view_data("applications")

        if not records:
            return "No benefit application information is currently available."

        columns = {
            "APPLICATION_STATUS": "Application status",
            "BENEFIT_CATEGORY": "Benefit category",
            "PROVINCE": "Province",
            "DISTRICT": "District"
        }

        filtered_records, applied_filters = apply_filters(
            records,
            question,
            columns
        )

        total = calculate_total(
            filtered_records,
            "TOTAL_APPLICATIONS"
        )

        answer = (
            f"The number of benefit applications matching your question "
            f"is {format_number(total)}."
        )

        return answer + build_filter_description(applied_filters)

    # --------------------------------------------------------
    # F. HEALTHCARE ASSISTANCE QUESTIONS
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "healthcare",
        "health care",
        "medical assistance",
        "medical support",
        "health assistance",
        "healthcare assistance"
    ]):

        records = retrieve_view_data("healthcare")

        if not records:
            return "No healthcare assistance information is currently available."

        columns = {
            "ASSISTANCE_STATUS": "Assistance status",
            "ASSISTANCE_TYPE": "Assistance type",
            "PROVINCE": "Province",
            "DISTRICT": "District"
        }

        filtered_records, applied_filters = apply_filters(
            records,
            question,
            columns
        )

        total = calculate_total(
            filtered_records,
            "TOTAL_ASSISTANCE_RECORDS"
        )

        answer = (
            f"The number of healthcare assistance records matching "
            f"your question is {format_number(total)}."
        )

        return answer + build_filter_description(applied_filters)

    # --------------------------------------------------------
    # G. BENEFICIARY FOLLOW-UP QUESTIONS
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "followup",
        "follow-up",
        "follow up",
        "followups",
        "follow-ups",
        "follow ups",
        "office visit",
        "office visits",
        "home visit",
        "home visits",
        "phone call",
        "phone calls"
    ]):

        records = retrieve_view_data("followups")

        if not records:
            return "No beneficiary follow-up information is currently available."

        columns = {
            "FOLLOWUP_STATUS": "Status",
            "FOLLOWUP_TYPE": "Follow-up type",
            "PROVINCE": "Province",
            "DISTRICT": "District"
        }

        filtered_records, applied_filters = apply_filters(
            records,
            question,
            columns
        )

        total = calculate_total(
            filtered_records,
            "TOTAL_FOLLOWUPS"
        )

        answer = (
            f"The number of beneficiary follow-ups matching "
            f"your question is {format_number(total)}."
        )

        return answer + build_filter_description(applied_filters)

    # --------------------------------------------------------
    # H. FOOD BENEFIT USAGE QUESTIONS
    # --------------------------------------------------------

    if any(contains_phrase(question_lower, word) for word in [
        "food usage",
        "food benefit usage",
        "food discount",
        "food discounts",
        "discount usage",
        "discounts used"
    ]):

        records = retrieve_view_data("food_usage")

        if not records:
            return "No food benefit usage information is currently available."

        columns = {
            "USAGE_STATUS": "Usage status",
            "PROVINCE": "Province",
            "DISTRICT": "District"
        }

        filtered_records, applied_filters = apply_filters(
            records,
            question,
            columns
        )

        total = calculate_total(
            filtered_records,
            "TOTAL_USAGE_RECORDS"
        )

        answer = (
            f"The total food usage records are {format_number(total)}."
        )

        return answer + build_filter_description(applied_filters)

    # --------------------------------------------------------
    # I. UNSUPPORTED QUESTIONS
    # --------------------------------------------------------

    return (
        "Sorry, I cannot answer that question using the available "
        "RECBMS information. Please ask about beneficiaries, benefit "
        "applications, financial information, food usage, healthcare "
        "assistance, beneficiary follow-ups, service providers, "
        "or demand forecasts."
    )
