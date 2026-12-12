
from collections import Counter
import re

from backend.oracle_service import (
    search_price_history,
    search_forecast_results,
    search_price_alerts,
    search_selected_market_summary,
)


# ============================================================
# COMMODITYIQ QUESTION ANSWERING SERVICE
# Author: Manzi Kevin
# Read-only data retrieval and question answering from approved Oracle views
# ============================================================

COUNTRIES = {
    "rwanda": "RWA",
    "kenya": "KEN",
    "tanzania": "TZA",
    "tanzania united republic": "TZA",
}


COMMODITY_TERMS = [
    "maize flour",
    "wheat flour",
    "imported rice",
    "rice",
    "maize",
    "wheat",
]


# ============================================================
# QUESTION UNDERSTANDING
# ============================================================

def normalize_question(question):
    if not isinstance(question, str):
        raise ValueError("Please enter a question.")

    question = question.strip()

    if len(question) < 3:
        raise ValueError("Please enter a longer question.")

    if len(question) > 1000:
        raise ValueError("The question is too long.")

    return re.sub(r"\s+", " ", question.lower())


def identify_country(question):
    for name, code in COUNTRIES.items():
        if re.search(rf"\b{re.escape(name)}\b", question):
            return code

    return None


def identify_commodity(question):
    for commodity in COMMODITY_TERMS:
        if re.search(
            rf"\b{re.escape(commodity)}\b",
            question
        ):
            return commodity

    return None


def identify_market(question, market_rows):
    for row in market_rows:
        name = row.get("market", "").strip()

        if name and name.lower() in question:
            return name

    return None


def extract_filters(question, market_rows):
    return {
        "country": identify_country(question),
        "commodity": identify_commodity(question),
        "market": identify_market(question, market_rows),
    }


# ============================================================
# MARKET FILTERING
# ============================================================

def filter_markets(rows, filters):
    results = []

    for row in rows:

        if (
            filters["country"]
            and row["country"] != filters["country"]
        ):
            continue

        if filters["commodity"]:
            commodity = row["commodity"].lower()
            term = filters["commodity"]

            if term == "maize":
                if not commodity.startswith("maize"):
                    continue

            elif term == "rice":
                if "rice" not in commodity:
                    continue

            elif term == "wheat":
                if not commodity.startswith("wheat"):
                    continue

            elif term not in commodity:
                continue

        if (
            filters["market"]
            and row["market"].lower() != filters["market"].lower()
        ):
            continue

        results.append(row)

    return results


def filter_forecasts(rows, filters):
    results = []

    for row in rows:

        if (
            filters["country"]
            and row["country"] != filters["country"]
        ):
            continue

        if filters["commodity"]:
            commodity = row["commodity"].lower()
            term = filters["commodity"]

            if term == "maize":
                if not commodity.startswith("maize"):
                    continue

            elif term == "rice":
                if "rice" not in commodity:
                    continue

            elif term == "wheat":
                if not commodity.startswith("wheat"):
                    continue

            elif term not in commodity:
                continue

        if (
            filters["market"]
            and row["market"].lower() != filters["market"].lower()
        ):
            continue

        results.append(row)

    return results


def filter_alerts(rows, filters):
    return filter_forecasts(rows, filters)


# ============================================================
# ORACLE FORECAST AND ALERT ROW NORMALIZATION
# ============================================================

def _first_value(row, *column_names):
    """Return the first non-empty value among known Oracle column aliases."""
    for name in column_names:
        value = row.get(name)
        if value is not None and str(value).strip() != "":
            return value
    return None


def _country_code(row):
    value = _first_value(row, "COUNTRY_ISO3", "COUNTRY", "COUNTRY_CODE")
    if value:
        normalized = str(value).strip().upper()
        if normalized in ("RWA", "KEN", "TZA"):
            return normalized
        mapped = COUNTRIES.get(str(value).strip().lower())
        if mapped:
            return mapped

    country_name = _first_value(row, "COUNTRY_NAME", "COUNTRY_FULL_NAME")
    if country_name:
        return COUNTRIES.get(str(country_name).strip().lower())
    return None


def _month_value(value):
    if value is None:
        return "Unknown month"
    text = str(value).strip()
    # Oracle DATE/TIMESTAMP values are serialized as ISO text by oracle_service.
    if re.match(r"^\d{4}-\d{2}", text):
        return text[:7]
    return text


def normalize_oracle_market_summary(row):
    """Normalize a row from VW_AI_SELECTED_MARKET_SUMMARY."""
    country = _country_code(row)
    commodity = _first_value(row, "COMMODITY_NAME")
    market = _first_value(row, "MARKET_NAME")
    latest_month = _first_value(row, "LATEST_OBS_MONTH", "LATEST_OBSERVED_MONTH")
    latest_price = _first_value(row, "LATEST_OBS_USD", "LATEST_OBSERVED_USD_PRICE")
    freshness = _first_value(row, "DATA_FRESHNESS")
    data_age = _first_value(row, "DATA_AGE_MONTHS")

    if not country or not commodity or not market:
        raise ValueError(
            "The Oracle selected-market summary view is missing "
            "COUNTRY_ISO3, COMMODITY_NAME or MARKET_NAME."
        )

    if latest_month is None or latest_price is None:
        raise ValueError(
            "The Oracle selected-market summary view is missing "
            "LATEST_OBS_MONTH or LATEST_OBS_USD."
        )

    if freshness is None or data_age is None:
        raise ValueError(
            "The Oracle selected-market summary view is missing "
            "DATA_FRESHNESS or DATA_AGE_MONTHS."
        )

    freshness = str(freshness).strip().upper()
    if freshness not in {"RECENT", "STALE", "VERY STALE"}:
        raise ValueError(
            f"Unsupported Oracle DATA_FRESHNESS value: {freshness!r}."
        )

    try:
        age_value = int(data_age)
    except (TypeError, ValueError) as exc:
        raise ValueError(
            f"Invalid Oracle DATA_AGE_MONTHS value: {data_age!r}."
        ) from exc

    if age_value < 0:
        raise ValueError("Oracle DATA_AGE_MONTHS cannot be negative.")

    return {
        "series_id": str(_first_value(row, "SERIES_ID") or ""),
        "country": country,
        "commodity": str(commodity),
        "market": str(market),
        "latest_observed_month": _month_value(latest_month),
        "latest_observed_usd_price": latest_price,
        "data_freshness": freshness,
        "data_age_months": age_value,
        "selected_model": str(_first_value(row, "SELECTED_MODEL") or "Unavailable"),
        "validation_rmse": _first_value(row, "VALIDATION_RMSE"),
        "validation_mape_percent": _first_value(
            row, "VALIDATION_MAPE_PCT", "VALIDATION_MAPE_PERCENT"
        ),
        "first_projection_month": _month_value(
            _first_value(row, "FIRST_PROJ_MONTH")
        ),
        "sixth_projection_month": _month_value(
            _first_value(row, "SIXTH_PROJ_MONTH")
        ),
        "loaded_at": _first_value(row, "LOADED_AT"),
    }


def normalize_oracle_forecast(row):
    """Map the approved forecast view's columns to the assistant's stable format."""
    country = _country_code(row) or "Unknown"
    commodity = _first_value(row, "COMMODITY_NAME", "COMMODITY", "PRODUCT_NAME")
    market = _first_value(row, "MARKET_NAME", "MARKET")
    forecast_date = _first_value(
        row, "FORECAST_DATE", "PREDICTION_DATE", "FORECAST_MONTH", "TARGET_DATE"
    )
    predicted_price = _first_value(
        row, "PREDICTED_PRICE", "FORECAST_USD_PRICE", "USD_PRICE", "FORECAST_PRICE"
    )
    series_id = _first_value(row, "SERIES_ID")

    if not commodity or not market or predicted_price is None:
        raise ValueError(
            "The Oracle forecast view is missing a required commodity, market, "
            "or predicted-price column. Check VW_AI_FORECAST_RESULTS."
        )

    model_name = _first_value(row, "ALGORITHM_NAME", "SELECTED_MODEL", "MODEL_NAME")
    lower_bound = _first_value(row, "LOWER_BOUND", "INDICATIVE_LOWER")
    upper_bound = _first_value(row, "UPPER_BOUND", "INDICATIVE_UPPER")
    forecast_type = _first_value(row, "FORECAST_TYPE")

    return {
        "series_id": str(series_id or f"{country}_{market}_{commodity}"),
        "country": country,
        "commodity": str(commodity),
        "market": str(market),
        "forecast_month": _month_value(forecast_date),
        "forecast_usd_price": predicted_price,
        "forecast_type": str(forecast_type) if forecast_type is not None else None,
        "model_name": str(model_name) if model_name is not None else None,
        "lower_bound": lower_bound,
        "upper_bound": upper_bound,
        "currency_code": str(_first_value(row, "CURRENCY_CODE", "CURRENCY") or "USD"),
        "unit_code": str(_first_value(row, "UNIT_CODE", "UNIT") or ""),
    }


def normalize_oracle_alert(row):
    """Map the approved alert view's columns to the assistant's stable format."""
    country = _country_code(row) or "Unknown"
    commodity = _first_value(row, "COMMODITY_NAME", "COMMODITY", "PRODUCT_NAME")
    market = _first_value(row, "MARKET_NAME", "MARKET")
    alert_date = _first_value(
        row,
        "RELATED_PRICE_DATE",
        "FORECAST_DATE",
        "PREDICTION_DATE",
        "ALERT_DATE",
        "CREATED_AT",
    )
    status = _first_value(row, "ALERT_STATUS", "STATUS") or "OPEN"
    severity = _first_value(row, "SEVERITY", "ALERT_SEVERITY") or "UNSPECIFIED"
    message = _first_value(row, "ALERT_MESSAGE", "EVENT_DESCRIPTION")
    alert_type = _first_value(row, "ALERT_TYPE") or "PRICE_ALERT"
    threshold = _first_value(row, "THRESHOLD_PERCENT", "PROJECTED_CHANGE_PERCENT")
    predicted_price = _first_value(
        row, "PREDICTED_PRICE", "FORECAST_USD_PRICE", "USD_PRICE"
    )

    if not commodity or not market:
        raise ValueError(
            "The Oracle price-alert view is missing a commodity or market column. "
            "Check VW_AI_PRICE_ALERTS."
        )

    return {
        "series_id": str(_first_value(row, "SERIES_ID") or f"{country}_{market}_{commodity}"),
        "country": country,
        "commodity": str(commodity),
        "market": str(market),
        "forecast_month": _month_value(alert_date),
        "alert_status": str(status).upper(),
        "severity": str(severity).upper(),
        "alert_type": str(alert_type),
        "alert_message": str(message) if message is not None else "",
        "projected_change_percent": threshold,
        "forecast_usd_price": predicted_price,
    }


# ============================================================
# FORMATTING
# ============================================================

def money(value):
    try:
        return f"${float(value):.4f}"
    except (ValueError, TypeError):
        return "Unavailable"


def market_description(row):
    return (
        f"{row['commodity']} in {row['market']}, "
        f"{row['country']}"
    )


def add_source(answer, source):
    return {
        "success": True,
        "answer": answer,
        "source": source,
        "read_only": True,
    }


def no_match(message):
    return {
        "success": True,
        "answer": message,
        "source": "Project data",
        "read_only": True,
    }


# ============================================================
# QUESTION: LATEST OBSERVED PRICE
# Source: Oracle VW_AI_SELECTED_MARKET_SUMMARY.
# ============================================================

def answer_latest_price(markets, filters):
    selected = filter_markets(markets, filters)

    if not selected:
        return no_match(
            "I could not find a matching selected market in the "
            "Oracle selected-market summary view. Try specifying "
            "Rwanda, Kenya or Tanzania and the commodity name."
        )

    lines = [
        "Latest observed prices retrieved from the Oracle selected-market summary:"
    ]

    for row in selected:
        lines.append(
            f"- {market_description(row)}: "
            f"{money(row['latest_observed_usd_price'])} USD. "
            f"Latest observation: {row['latest_observed_month']}. "
            f"Data freshness: {row['data_freshness']}."
        )

    lines.append(
        "These are stored observed prices, not future projections. "
        "The values are returned from the approved Oracle read-only view."
    )

    return add_source(
        "\n".join(lines),
        "Oracle read-only selected-market summary view"
    )


# ============================================================
# QUESTION: DATA FRESHNESS
# Source: Oracle VW_AI_SELECTED_MARKET_SUMMARY.
# ============================================================

def answer_stale_data(markets, filters):
    selected = filter_markets(markets, filters)

    if not selected:
        return no_match(
            "No matching market was found in the Oracle selected-market "
            "summary view for the data-freshness query."
        )

    stale = [
        row for row in selected
        if row["data_freshness"] in ("STALE", "VERY STALE")
    ]

    if not stale:
        return add_source(
            "None of the matching market series is classified as STALE "
            "or VERY STALE in the Oracle selected-market summary.",
            "Oracle read-only selected-market summary view"
        )

    lines = ["Markets requiring data-freshness review:"]

    for row in sorted(stale, key=lambda item: item["series_id"]):
        lines.append(
            f"- {market_description(row)}: "
            f"last observed {row['latest_observed_month']}; "
            f"status {row['data_freshness']}; "
            f"{row['data_age_months']} month(s) old."
        )

    lines.append(
        f"{len(stale)} matching market series require a data-freshness review. "
        "A stale-data label means a newer observation is needed; "
        "it does not prove that the price increased."
    )

    return add_source(
        "\n".join(lines),
        "Oracle read-only selected-market summary view"
    )


# ============================================================
# QUESTION: FORECASTS
# ============================================================

def answer_forecasts(filters):
    try:
        oracle_rows = search_forecast_results(limit=100)
        selected = [normalize_oracle_forecast(row) for row in oracle_rows]
        selected = filter_forecasts(selected, filters)
    except Exception:
        return no_match(
            "The Oracle forecast view is temporarily unavailable. "
            "Please check the AI_READONLY connection and forecast view."
        )

    if not selected:
        return no_match(
            "No matching forecast records were found in the Oracle forecast view. "
            "Try specifying a selected commodity and country."
        )

    selected.sort(
        key=lambda row: (
            row["series_id"],
            row["forecast_month"]
        )
    )

    lines = ["Selected market price projections retrieved from Oracle:"]

    for row in selected:
        details = (
            f"- {market_description(row)}; "
            f"{row['forecast_month']}: "
            f"{money(row['forecast_usd_price'])} {row['currency_code']}"
        )
        if row["forecast_type"]:
            details += f"; type: {row['forecast_type']}"
        if row["model_name"]:
            details += f"; model: {row['model_name']}"
        if row["unit_code"]:
            details += f"; unit: {row['unit_code']}"
        if row["lower_bound"] is not None and row["upper_bound"] is not None:
            details += (
                f"; indicative range: {money(row['lower_bound'])}–"
                f"{money(row['upper_bound'])} {row['currency_code']}"
            )
        lines.append(details + ".")

    lines.append(
        "These are model projections, not guaranteed market prices. "
        "Prices from different commodities and units should not "
        "be compared as equivalent quantities."
    )

    return add_source(
        "\n".join(lines),
        "Oracle read-only forecast view"
    )


# ============================================================
# QUESTION: EARLY WARNINGS
# ============================================================

def answer_alerts(filters):
    try:
        oracle_rows = search_price_alerts(limit=100)
        selected = [normalize_oracle_alert(row) for row in oracle_rows]
        selected = filter_forecasts(selected, filters)
    except Exception:
        return no_match(
            "The Oracle price-alert view is temporarily unavailable. "
            "Please check the AI_READONLY connection and alert view."
        )

    if not selected:
        return no_match(
            "No stored actionable price alerts matched your question in Oracle. "
            "The Oracle alert view stores actionable alerts; normal, stale-data "
            "and unobserved-month classifications are not stored as price alerts."
        )

    counts = Counter(row["alert_status"] for row in selected)
    lines = [
        f"Oracle contains {len(selected)} matching actionable price alert(s):"
    ]

    for status, count in sorted(counts.items()):
        lines.append(f"- Status {status}: {count}")

    for row in selected:
        detail = (
            f"- {market_description(row)}; {row['forecast_month']}; "
            f"status: {row['alert_status']}; severity: {row['severity']}; "
            f"type: {row['alert_type']}"
        )
        if row["projected_change_percent"] is not None:
            detail += f"; recorded threshold: {row['projected_change_percent']}%"
        if row["forecast_usd_price"] is not None:
            detail += f"; forecast price: {money(row['forecast_usd_price'])} USD"
        if row["alert_message"]:
            detail += f"; details: {row['alert_message']}"
        lines.append(detail + ".")

    lines.append(
        "This view contains stored actionable price alerts only. "
        "It does not represent all 48 early-warning forecast classifications."
    )

    return add_source(
        "\n".join(lines),
        "Oracle read-only actionable price-alert view"
    )


# ============================================================
# QUESTION: HISTORICAL ORACLE DATA
# ============================================================

def answer_historical(question, filters):
    try:
        records = search_price_history(
            country=filters["country"],
            commodity=filters["commodity"],
            market=filters["market"],
            limit=5
        )

        if not records:
            return no_match(
                "No matching historical Oracle price records were found."
            )

        lines = [
            "Historical records retrieved from Oracle "
            "(latest five matching records):"
        ]

        for row in records:
            date = str(row["OBSERVATION_DATE"])[:10]

            lines.append(
                f"- {row['COMMODITY_NAME']} at "
                f"{row['MARKET_NAME']}, "
                f"{row['COUNTRY_NAME']}, {date}: "
                f"{money(row['USD_PRICE'])} USD; "
                f"local price {row['LOCAL_PRICE']} "
                f"{row['CURRENCY_CODE']} per "
                f"{row['UNIT_CODE']}."
            )

        lines.append(
            "This search uses the Oracle historical database, "
            "whose imported dataset ends on 15 December 2025."
        )

        return add_source(
            "\n".join(lines),
            "Oracle read-only historical price view"
        )

    except Exception:
        return no_match(
            "The Oracle historical search is temporarily unavailable. "
            "Please check the database connection."
        )


# ============================================================
# QUESTION: MARKET OVERVIEW
# ============================================================

def answer_market_overview(markets, filters):
    selected = filter_markets(markets, filters)

    if not selected:
        return no_match(
            "No selected-market summary records matched those filters "
            "in the Oracle read-only view."
        )

    lines = [
        f"The Oracle selected-market summary contains {len(selected)} "
        "matching market series:"
    ]

    for row in sorted(selected, key=lambda item: item["series_id"]):
        lines.append(
            f"- {market_description(row)}; "
            f"latest observation {row['latest_observed_month']}; "
            f"data status {row['data_freshness']}; "
            f"data age {row['data_age_months']} month(s); "
            f"selected model {row['selected_model']}."
        )

    return add_source(
        "\n".join(lines),
        "Oracle read-only selected-market summary view"
    )


# ============================================================
# MAIN QUESTION ANSWERING FUNCTION
# ============================================================

def answer_question(question):

    question = normalize_question(question)

    # Latest observed prices, freshness and selected-market names come only
    # from the approved Oracle read-only summary view. No CSV fallback exists.
    summary_available = True
    try:
        oracle_market_rows = search_selected_market_summary(limit=100)
        markets = [
            normalize_oracle_market_summary(row)
            for row in oracle_market_rows
        ]
        if not markets:
            summary_available = False
    except Exception:
        markets = []
        summary_available = False

    filters = extract_filters(question, markets)

    # An explicit overview request takes priority over words such as
    # "freshness" or "stale" that may appear as requested overview fields.
    overview_phrases = (
        "overview",
        "all selected markets",
        "selected-market summary",
        "selected market summary",
        "summary of selected markets",
    )
    if any(phrase in question for phrase in overview_phrases):
        if not summary_available:
            return no_match(
                "The Oracle selected-market summary view is unavailable "
                "or contains no rows. Check the AI_READONLY connection, "
                "the view grant, and SELECTED_MARKET_SUMMARY data."
            )
        return answer_market_overview(markets, filters)

    # Historical database questions
    historical_words = (
        "historical",
        "history",
        "past prices",
        "previous prices",
        "database records",
    )

    if any(word in question for word in historical_words):
        return answer_historical(question, filters)

    # Early-warning questions
    alert_words = (
        "alert",
        "warning",
        "risk",
        "critical",
        "watch",
    )

    if any(word in question for word in alert_words):
        return answer_alerts(filters)

    # Data freshness questions
    freshness_words = (
        "stale",
        "freshness",
        "outdated",
        "old data",
        "data age",
    )

    if any(word in question for word in freshness_words):
        if not summary_available:
            return no_match(
                "The Oracle selected-market summary view is unavailable "
                "or contains no rows. Check the AI_READONLY connection, "
                "the view grant, and SELECTED_MARKET_SUMMARY data."
            )
        return answer_stale_data(markets, filters)

    # Forecasting questions
    forecast_words = (
        "forecast",
        "forecasted",
        "projection",
        "projected",
        "prediction",
        "predict",
        "future price",
    )

    if any(word in question for word in forecast_words):
        return answer_forecasts(filters)

    # Latest observed price questions
    latest_words = (
        "latest",
        "current price",
        "observed price",
        "most recent",
        "price of",
    )

    if any(word in question for word in latest_words):
        if not summary_available:
            return no_match(
                "The Oracle selected-market summary view is unavailable "
                "or contains no rows. Check the AI_READONLY connection, "
                "the view grant, and SELECTED_MARKET_SUMMARY data."
            )
        return answer_latest_price(markets, filters)

    # Market overview
    if (
        "market" in question
        or "selected series" in question
        or "how many" in question
    ):
        if not summary_available:
            return no_match(
                "The Oracle selected-market summary view is unavailable "
                "or contains no rows. Check the AI_READONLY connection, "
                "the view grant, and SELECTED_MARKET_SUMMARY data."
            )
        return answer_market_overview(markets, filters)

    return no_match(
        "I can answer questions about latest selected-market prices, "
        "historical Oracle prices, forecasts, market freshness and "
        "early-warning alerts. Please try one of those topics."
    )
