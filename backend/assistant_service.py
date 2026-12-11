
from pathlib import Path
from collections import Counter
import csv
import re

from backend.oracle_service import search_price_history


# ============================================================
# COMMODITYIQ QUESTION ANSWERING SERVICE
# Author: Manzi Kevin
# Read-only data retrieval and question answering
# ============================================================

ROOT_DIR = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT_DIR / "data" / "processed"


FILES = {
    "markets": DATA_DIR / (
        "current_market_forecast_summary_2026_2027.csv"
    ),
    "forecasts": DATA_DIR / (
        "current_market_forecasts_6_months_2026_2027.csv"
    ),
    "alerts": DATA_DIR / (
        "current_market_early_warning_alerts_2026_2027.csv"
    ),
}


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
# CSV READING
# ============================================================

def read_records(file_key):
    path = FILES[file_key]

    if not path.exists():
        raise FileNotFoundError(
            f"Required assistant data file is missing: {path.name}"
        )

    with path.open(
        "r",
        newline="",
        encoding="utf-8-sig"
    ) as file:
        return list(csv.DictReader(file))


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
# ============================================================

def answer_latest_price(markets, filters):
    selected = filter_markets(markets, filters)

    if not selected:
        return no_match(
            "I could not find a matching selected market. "
            "Try specifying Rwanda, Kenya or Tanzania and "
            "the commodity name."
        )

    lines = [
        "Latest observed prices in the selected market dataset:"
    ]

    for row in selected:
        lines.append(
            f"- {market_description(row)}: "
            f"{money(row['latest_observed_usd_price'])} USD. "
            f"Latest observation: {row['latest_observed_month']}. "
            f"Data freshness: {row['data_freshness']}."
        )

    lines.append(
        "These are observed prices, not future projections."
    )

    return add_source(
        "\n".join(lines),
        "Selected-market CSV dataset (2023–2026)"
    )


# ============================================================
# QUESTION: DATA FRESHNESS
# ============================================================

def answer_stale_data(markets, filters):
    selected = filter_markets(markets, filters)

    if not selected:
        return no_match(
            "No matching market was found for the data-freshness query."
        )

    stale = [
        row for row in selected
        if row["data_freshness"] in ("STALE", "VERY STALE")
    ]

    if not stale:
        return add_source(
            "No matching market is currently classified as STALE "
            "or VERY STALE in the selected-market summary.",
            "Selected-market forecast summary CSV"
        )

    lines = ["Markets requiring data-freshness review:"]

    for row in stale:
        lines.append(
            f"- {market_description(row)}: "
            f"last observed {row['latest_observed_month']}; "
            f"status {row['data_freshness']}; "
            f"{row['data_age_months_as_of_2026_12']} month(s) behind."
        )

    lines.append(
        "A stale-data label means the market needs a newer "
        "observation; it does not prove that its price increased."
    )

    return add_source(
        "\n".join(lines),
        "Selected-market forecast summary CSV"
    )


# ============================================================
# QUESTION: FORECASTS
# ============================================================

def answer_forecasts(forecasts, filters):
    selected = filter_forecasts(forecasts, filters)

    if not selected:
        return no_match(
            "No matching forecast records were found. "
            "Try specifying a selected commodity and country."
        )

    selected.sort(
        key=lambda row: (
            row["series_id"],
            row["forecast_month"]
        )
    )

    lines = ["Selected market price projections:"]

    for row in selected:
        lines.append(
            f"- {market_description(row)}; "
            f"{row['forecast_month']}: "
            f"{money(row['forecast_usd_price'])} USD; "
            f"type: {row['forecast_type']}."
        )

    lines.append(
        "These are model projections, not guaranteed market prices. "
        "Prices from different commodities and units should not "
        "be compared as equivalent quantities."
    )

    return add_source(
        "\n".join(lines),
        "Six-month Python forecasting CSV"
    )


# ============================================================
# QUESTION: EARLY WARNINGS
# ============================================================

def answer_alerts(alerts, filters):
    selected = filter_alerts(alerts, filters)

    if not selected:
        return no_match(
            "No matching early-warning records were found."
        )

    counts = Counter(
        row["alert_status"]
        for row in selected
    )

    lines = [
        f"Early-warning results for {len(selected)} "
        "matching forecast records:"
    ]

    for status, count in sorted(counts.items()):
        lines.append(f"- {status}: {count}")

    watch_rows = [
        row for row in selected
        if row["alert_status"] in ("WATCH", "WARNING", "CRITICAL")
    ]

    for row in watch_rows:
        lines.append(
            f"- {market_description(row)} in "
            f"{row['forecast_month']}: "
            f"{row['alert_status']}; "
            f"projected change "
            f"{row['projected_change_percent']}%."
        )

    lines.append(
        "GAP_ESTIMATE_NOT_MONITORED records are estimates for "
        "months without observed prices, not confirmed price alerts."
    )

    return add_source(
        "\n".join(lines),
        "Python early-warning alerts CSV"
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

def answer_market_overview(markets):
    lines = [
        f"The selected-market dataset contains {len(markets)} "
        "market series:"
    ]

    for row in markets:
        lines.append(
            f"- {market_description(row)}; "
            f"latest observation {row['latest_observed_month']}; "
            f"data status {row['data_freshness']}."
        )

    return add_source(
        "\n".join(lines),
        "Selected-market forecast summary CSV"
    )


# ============================================================
# MAIN QUESTION ANSWERING FUNCTION
# ============================================================

def answer_question(question):

    question = normalize_question(question)

    markets = read_records("markets")
    forecasts = read_records("forecasts")
    alerts = read_records("alerts")

    filters = extract_filters(question, markets)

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
        return answer_alerts(alerts, filters)

    # Data freshness questions
    freshness_words = (
        "stale",
        "freshness",
        "outdated",
        "old data",
        "data age",
    )

    if any(word in question for word in freshness_words):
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
        return answer_forecasts(forecasts, filters)

    # Latest observed price questions
    latest_words = (
        "latest",
        "current price",
        "observed price",
        "most recent",
        "price of",
    )

    if any(word in question for word in latest_words):
        return answer_latest_price(markets, filters)

    # Market overview
    if (
        "market" in question
        or "selected series" in question
        or "how many" in question
    ):
        return answer_market_overview(markets)

    return no_match(
        "I can answer questions about latest selected-market prices, "
        "historical Oracle prices, forecasts, market freshness and "
        "early-warning alerts. Please try one of those topics."
    )
