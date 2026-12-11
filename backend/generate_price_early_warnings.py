
import csv
import math
from pathlib import Path
from collections import defaultdict

# ============================================================
# PROJECT PATHS
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

DATA_DIR = ROOT / "data" / "processed"

HISTORICAL_FILE = (
    DATA_DIR / "final_market_monthly_prices_2023_2025.csv"
)

FORECAST_FILE = (
    DATA_DIR / "final_six_month_forecasts.csv"
)

ALERT_FILE = (
    DATA_DIR / "price_early_warning_alerts.csv"
)

SUMMARY_FILE = (
    DATA_DIR / "price_early_warning_summary.csv"
)

MIN_POSITIVE_CHANGES = 5


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def read_csv(path):

    with path.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        return list(csv.DictReader(file))


def write_csv(path, rows):

    if not rows:
        raise ValueError(
            f"No records to write: {path.name}"
        )

    with path.open(
        "w",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=list(rows[0].keys())
        )

        writer.writeheader()
        writer.writerows(rows)


def percentile(values, percentage):

    if not values:
        return None

    values = sorted(values)

    position = (
        len(values) - 1
    ) * percentage

    lower = math.floor(position)
    upper = math.ceil(position)

    if lower == upper:
        return values[lower]

    fraction = position - lower

    return (
        values[lower] * (1 - fraction)
        + values[upper] * fraction
    )


def calculate_percentage_change(previous, current):

    if previous <= 0:
        raise ValueError(
            "Previous price must be positive."
        )

    return (
        (current - previous) / previous
    ) * 100


def determine_alert(change, thresholds, history_count):

    if change <= 0:
        return "NORMAL"

    if history_count < MIN_POSITIVE_CHANGES:
        return "INSUFFICIENT_HISTORY"

    p75, p90, p95 = thresholds

    if change >= p95:
        return "CRITICAL"

    if change >= p90:
        return "WARNING"

    if change >= p75:
        return "WATCH"

    return "NORMAL"


def recommended_action(level):

    actions = {

        "NORMAL":
            "Continue routine price monitoring.",

        "WATCH":
            "Review the predicted increase and verify it "
            "against a new market observation.",

        "WARNING":
            "Investigate possible supply and demand changes "
            "and verify the price before escalating.",

        "CRITICAL":
            "Prioritize market verification and escalate "
            "for human review.",

        "INSUFFICIENT_HISTORY":
            "Collect additional observations before "
            "classifying the predicted increase."

    }

    return actions[level]


# ============================================================
# MAIN EARLY-WARNING PROCESS
# ============================================================

def main():

    print("\nCOMMODITY PRICE EARLY-WARNING SYSTEM")
    print("=" * 65)

    # --------------------------------------------------------
    # STEP 1: VERIFY INPUT FILES
    # --------------------------------------------------------

    for path in (HISTORICAL_FILE, FORECAST_FILE):

        if not path.exists():
            raise FileNotFoundError(path)

    # --------------------------------------------------------
    # STEP 2: READ HISTORICAL MONTHLY PRICES
    # --------------------------------------------------------

    historical_rows = read_csv(
        HISTORICAL_FILE
    )

    historical_data = defaultdict(list)

    metadata = {}

    for row in historical_rows:

        series_id = row["SERIES_ID"].strip()

        month = row["MONTH"].strip()

        price = float(
            row["MONTHLY_MEAN_USD"]
        )

        if not math.isfinite(price) or price <= 0:
            raise ValueError(
                f"Invalid historical price: {series_id}, {month}"
            )

        historical_data[series_id].append(
            (month, price)
        )

        metadata[series_id] = row

    # --------------------------------------------------------
    # STEP 3: CALCULATE HISTORICAL WARNING THRESHOLDS
    # --------------------------------------------------------

    thresholds_by_series = {}

    for series_id, observations in historical_data.items():

        observations.sort(
            key=lambda item: item[0]
        )

        historical_changes = []

        for index in range(
            1,
            len(observations)
        ):

            previous_month, previous_price = (
                observations[index - 1]
            )

            current_month, current_price = (
                observations[index]
            )

            change = calculate_percentage_change(
                previous_price,
                current_price
            )

            # Only consecutive months are compared.
            previous_year, previous_m = map(
                int, previous_month.split("-")
            )

            current_year, current_m = map(
                int, current_month.split("-")
            )

            month_difference = (
                (current_year - previous_year) * 12
                + current_m - previous_m
            )

            if month_difference == 1 and change > 0:

                historical_changes.append(change)

        p75 = percentile(
            historical_changes, 0.75
        )

        p90 = percentile(
            historical_changes, 0.90
        )

        p95 = percentile(
            historical_changes, 0.95
        )

        thresholds_by_series[series_id] = {

            "P75": p75,
            "P90": p90,
            "P95": p95,

            "POSITIVE_HISTORY_COUNT": len(
                historical_changes
            )

        }

    print(
        "Historical market series:",
        len(historical_data)
    )

    # --------------------------------------------------------
    # STEP 4: READ FUTURE FORECASTS
    # --------------------------------------------------------

    forecasts = read_csv(
        FORECAST_FILE
    )

    if not forecasts:
        raise ValueError(
            "No forecast records available."
        )

    forecasts_by_series = defaultdict(list)

    for row in forecasts:

        series_id = row["SERIES_ID"].strip()

        if series_id not in historical_data:
            raise ValueError(
                f"Unknown forecast series: {series_id}"
            )

        forecasts_by_series[series_id].append(row)

    # --------------------------------------------------------
    # STEP 5: GENERATE EARLY-WARNING ALERTS
    # --------------------------------------------------------

    alert_results = []

    summary_results = []

    print("\nGENERATING PRICE WARNINGS")
    print("-" * 65)

    for series_id, forecast_rows in forecasts_by_series.items():

        forecast_rows.sort(
            key=lambda row: row["FORECAST_MONTH"]
        )

        historical = historical_data[series_id]

        historical.sort(
            key=lambda item: item[0]
        )

        previous_price = historical[-1][1]

        thresholds = thresholds_by_series[
            series_id
        ]

        warning_thresholds = (
            thresholds["P75"],
            thresholds["P90"],
            thresholds["P95"]
        )

        commodity = forecast_rows[0]["COMMODITY_NAME"]

        market = forecast_rows[0]["MARKET_NAME"]

        country = forecast_rows[0]["COUNTRY_ISO3"]

        model = forecast_rows[0]["SELECTED_MODEL"]

        counts = {
            "NORMAL": 0,
            "WATCH": 0,
            "WARNING": 0,
            "CRITICAL": 0,
            "INSUFFICIENT_HISTORY": 0
        }

        for row in forecast_rows:

            month = row["FORECAST_MONTH"]

            forecast_price = float(
                row["FORECAST_USD_PRICE"]
            )

            if (
                not math.isfinite(forecast_price)
                or forecast_price <= 0
            ):
                raise ValueError(
                    f"Invalid forecast: {series_id}, {month}"
                )

            change = calculate_percentage_change(
                previous_price,
                forecast_price
            )

            level = determine_alert(
                change,
                warning_thresholds,
                thresholds["POSITIVE_HISTORY_COUNT"]
            )

            counts[level] += 1

            alert_results.append({

                "SERIES_ID": series_id,

                "COMMODITY_NAME": commodity,

                "COUNTRY_ISO3": country,

                "MARKET_NAME": market,

                "FORECAST_MONTH": month,

                "FORECAST_ORIGIN": row["FORECAST_ORIGIN"],

                "SELECTED_MODEL": model,

                "PREVIOUS_PRICE_USD": round(
                    previous_price, 6
                ),

                "FORECAST_PRICE_USD": round(
                    forecast_price, 6
                ),

                "EXPECTED_CHANGE_PERCENT": round(
                    change, 4
                ),

                "HISTORICAL_POSITIVE_CHANGES": (
                    thresholds["POSITIVE_HISTORY_COUNT"]
                ),

                "WATCH_THRESHOLD_P75": (
                    round(thresholds["P75"], 4)
                    if thresholds["P75"] is not None
                    else ""
                ),

                "WARNING_THRESHOLD_P90": (
                    round(thresholds["P90"], 4)
                    if thresholds["P90"] is not None
                    else ""
                ),

                "CRITICAL_THRESHOLD_P95": (
                    round(thresholds["P95"], 4)
                    if thresholds["P95"] is not None
                    else ""
                ),

                "ALERT_LEVEL": level,

                "ALERT_BASIS":
                    "HISTORICAL_PRICE_THRESHOLD_AND_MODEL_FORECAST",

                "DATA_STATUS":
                    "HISTORICAL_ORIGIN_PROJECTION_NOT_LIVE",

                "RECOMMENDED_ACTION": (
                    recommended_action(level)
                )

            })

            print(
                commodity,
                "|",
                month,
                "| Change:",
                round(change, 4),
                "%",
                "| Alert:",
                level
            )

            previous_price = forecast_price

        # ----------------------------------------------------
        # STEP 6: GENERATE COMMODITY SUMMARY
        # ----------------------------------------------------

        summary_results.append({

            "SERIES_ID": series_id,

            "COMMODITY_NAME": commodity,

            "COUNTRY_ISO3": country,

            "MARKET_NAME": market,

            "FORECAST_MONTHS": len(forecast_rows),

            "NORMAL_ALERTS": counts["NORMAL"],

            "WATCH_ALERTS": counts["WATCH"],

            "WARNING_ALERTS": counts["WARNING"],

            "CRITICAL_ALERTS": counts["CRITICAL"],

            "INSUFFICIENT_HISTORY_ALERTS": (
                counts["INSUFFICIENT_HISTORY"]
            ),

            "HISTORICAL_POSITIVE_CHANGES": (
                thresholds["POSITIVE_HISTORY_COUNT"]
            )

        })

    # --------------------------------------------------------
    # STEP 7: SAVE ALERT FILES
    # --------------------------------------------------------

    write_csv(
        ALERT_FILE,
        alert_results
    )

    write_csv(
        SUMMARY_FILE,
        summary_results
    )

    # --------------------------------------------------------
    # STEP 8: FINAL SUMMARY
    # --------------------------------------------------------

    print("\nEARLY-WARNING SUMMARY")
    print("=" * 65)

    print(
        "Forecast records processed:",
        len(alert_results)
    )

    print(
        "Market series evaluated:",
        len(summary_results)
    )

    total_watch = sum(
        row["WATCH_ALERTS"]
        for row in summary_results
    )

    total_warning = sum(
        row["WARNING_ALERTS"]
        for row in summary_results
    )

    total_critical = sum(
        row["CRITICAL_ALERTS"]
        for row in summary_results
    )

    total_insufficient = sum(
        row["INSUFFICIENT_HISTORY_ALERTS"]
        for row in summary_results
    )

    print("WATCH alerts:", total_watch)

    print("WARNING alerts:", total_warning)

    print("CRITICAL alerts:", total_critical)

    print(
        "Insufficient-history alerts:",
        total_insufficient
    )

    print("\nOUTPUT FILES")

    print(ALERT_FILE)

    print(SUMMARY_FILE)

    print("\nEARLY-WARNING SYSTEM COMPLETED")


if __name__ == "__main__":
    main()
