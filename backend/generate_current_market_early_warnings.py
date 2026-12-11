
from pathlib import Path
from collections import defaultdict, Counter
from datetime import datetime
import csv
import math

# ============================================================
# CURRENT MARKET PRICE EARLY-WARNING SYSTEM
# Project: Global Commodity Price Prediction and Early Warning
# ============================================================

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT / "data" / "processed"

HISTORY_FILE = (
    DATA_DIR
    / "final_forecasting_selected_series_monthly_2023_2026.csv"
)

FORECAST_FILE = (
    DATA_DIR
    / "current_market_forecasts_6_months_2026_2027.csv"
)

OUTPUT_ALERTS = (
    DATA_DIR / "current_market_early_warning_alerts_2026_2027.csv"
)

OUTPUT_SUMMARY = (
    DATA_DIR / "current_market_early_warning_summary_2026_2027.csv"
)

AS_OF_MONTH = "2026-12"

# ============================================================
# DATE AND STATISTICS FUNCTIONS
# ============================================================

def month_number(month_text):
    date = datetime.strptime(month_text, "%Y-%m")
    return date.year * 12 + date.month - 1


def percentile(values, percentile_value):
    """Calculate a percentile using linear interpolation."""
    if not values:
        return None

    sorted_values = sorted(values)

    if len(sorted_values) == 1:
        return sorted_values[0]

    position = (len(sorted_values) - 1) * percentile_value / 100
    lower_index = math.floor(position)
    upper_index = math.ceil(position)

    if lower_index == upper_index:
        return sorted_values[lower_index]

    fraction = position - lower_index

    return (
        sorted_values[lower_index] * (1 - fraction)
        + sorted_values[upper_index] * fraction
    )


def write_csv(path, rows):
    if not rows:
        print(f"WARNING: No records to write: {path.name}")
        return

    with path.open("w", newline="", encoding="utf-8-sig") as file:
        writer = csv.DictWriter(file, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


# ============================================================
# LOAD HISTORICAL PRICE OBSERVATIONS
# ============================================================

def load_history():
    if not HISTORY_FILE.exists():
        raise FileNotFoundError(
            f"Historical dataset not found: {HISTORY_FILE}"
        )

    history = defaultdict(list)

    with HISTORY_FILE.open(
        "r", newline="", encoding="utf-8-sig"
    ) as file:
        reader = csv.DictReader(file)

        required = {
            "series_id",
            "observation_month",
            "usd_price",
            "record_status",
        }

        missing = required - set(reader.fieldnames or [])

        if missing:
            raise ValueError(
                "Missing historical columns: "
                + ", ".join(sorted(missing))
            )

        for row in reader:
            if row["record_status"].strip().upper() != "OBSERVED":
                continue

            try:
                series_id = row["series_id"].strip()
                month = row["observation_month"].strip()[:7]
                datetime.strptime(month, "%Y-%m")

                price = float(row["usd_price"])

                if (
                    not series_id
                    or not math.isfinite(price)
                    or price <= 0
                ):
                    continue

                history[series_id].append({
                    "month": month,
                    "price": price,
                })

            except (ValueError, TypeError):
                continue

    for series_id in history:
        history[series_id].sort(
            key=lambda item: item["month"]
        )

    return history


# ============================================================
# CALCULATE HISTORICAL MONTH-TO-MONTH PRICE INCREASES
# ============================================================

def calculate_historical_thresholds(history):
    thresholds = {}

    for series_id, observations in history.items():
        positive_changes = []

        for index in range(1, len(observations)):
            previous = observations[index - 1]
            current = observations[index]

            # Only compare consecutive calendar months.
            # This avoids treating missing-month gaps as normal
            # one-month price changes.
            month_difference = (
                month_number(current["month"])
                - month_number(previous["month"])
            )

            if month_difference != 1:
                continue

            if previous["price"] <= 0:
                continue

            percentage_change = (
                (current["price"] - previous["price"])
                / previous["price"]
            ) * 100

            # Early warnings focus on price increases.
            if percentage_change > 0:
                positive_changes.append(percentage_change)

        thresholds[series_id] = {
            "sample_count": len(positive_changes),
            "p75": percentile(positive_changes, 75),
            "p90": percentile(positive_changes, 90),
            "p95": percentile(positive_changes, 95),
        }

    return thresholds


# ============================================================
# MAIN EARLY-WARNING PROCESS
# ============================================================

def main():
    print("\nCURRENT MARKET EARLY-WARNING SYSTEM")
    print("=" * 72)

    if not FORECAST_FILE.exists():
        raise FileNotFoundError(
            f"Forecast file not found: {FORECAST_FILE}"
        )

    history = load_history()
    thresholds = calculate_historical_thresholds(history)

    print(f"Historical series loaded: {len(history)}")

    alerts = []
    summary_counter = Counter()
    series_status = defaultdict(Counter)

    # Last actual observation for every series.
    last_observed = {}

    for series_id, observations in history.items():
        if observations:
            last_observed[series_id] = observations[-1]

    with FORECAST_FILE.open(
        "r", newline="", encoding="utf-8-sig"
    ) as file:
        reader = csv.DictReader(file)

        required = {
            "series_id",
            "country",
            "commodity",
            "market",
            "forecast_month",
            "forecast_usd_price",
            "selected_model",
            "forecast_type",
            "data_age_months_as_of_2026_12",
            "data_freshness",
            "validation_rmse",
        }

        missing = required - set(reader.fieldnames or [])

        if missing:
            raise ValueError(
                "Missing forecast columns: "
                + ", ".join(sorted(missing))
            )

        forecast_rows = list(reader)

    forecast_rows.sort(
        key=lambda row: (
            row["series_id"],
            row["forecast_month"]
        )
    )

    previous_projected_price = {}

    for row in forecast_rows:
        series_id = row["series_id"]

        forecast_month = row["forecast_month"]
        forecast_price = float(row["forecast_usd_price"])

        if (
            not math.isfinite(forecast_price)
            or forecast_price < 0
        ):
            continue

        if series_id not in last_observed:
            print(
                f"WARNING: No historical baseline for {series_id}"
            )
            continue

        # Start from the last actual observed price.
        if series_id not in previous_projected_price:
            previous_projected_price[series_id] = (
                last_observed[series_id]["price"]
            )

        previous_price = previous_projected_price[series_id]

        if previous_price > 0:
            change_percent = (
                (forecast_price - previous_price)
                / previous_price
            ) * 100
        else:
            change_percent = 0.0

        threshold = thresholds.get(series_id, {})

        sample_count = threshold.get("sample_count", 0)
        p75 = threshold.get("p75")
        p90 = threshold.get("p90")
        p95 = threshold.get("p95")

        forecast_type = row["forecast_type"].strip()
        freshness = row["data_freshness"].strip().upper()

        # ----------------------------------------------------
        # CLASSIFY THE FORECAST
        # ----------------------------------------------------

        if forecast_type == "GAP_PROJECTION_NOT_OBSERVED":
            status = "GAP_ESTIMATE_NOT_MONITORED"
            explanation = (
                "Estimate for a month without an observed "
                "record; not treated as an actual price alert."
            )

        elif freshness == "VERY STALE":
            status = "STALE_DATA_REVIEW"
            explanation = (
                "Historical data is more than three months old. "
                "Refresh the source before relying on a risk alert."
            )

        elif freshness == "STALE":
            status = "STALE_DATA_REVIEW"
            explanation = (
                "Historical data is three months old. "
                "Review data freshness before relying on a risk alert."
            )

        elif sample_count < 5 or p75 is None:
            status = "INSUFFICIENT_HISTORY"
            explanation = (
                "Not enough consecutive historical price increases "
                "to establish reliable warning thresholds."
            )

        elif change_percent >= p95:
            status = "CRITICAL"
            explanation = (
                "Projected price increase reaches or exceeds "
                "the historical 95th percentile."
            )

        elif change_percent >= p90:
            status = "WARNING"
            explanation = (
                "Projected price increase reaches or exceeds "
                "the historical 90th percentile."
            )

        elif change_percent >= p75:
            status = "WATCH"
            explanation = (
                "Projected price increase reaches or exceeds "
                "the historical 75th percentile."
            )

        else:
            status = "NORMAL"
            explanation = (
                "Projected price increase is below the historical "
                "warning thresholds."
            )

        alerts.append({
            "series_id": series_id,
            "country": row["country"],
            "commodity": row["commodity"],
            "market": row["market"],
            "forecast_month": forecast_month,
            "previous_projected_usd_price": round(
                previous_price, 6
            ),
            "forecast_usd_price": round(
                forecast_price, 6
            ),
            "projected_change_percent": round(
                change_percent, 4
            ),
            "historical_increase_samples": sample_count,
            "historical_p75_percent": (
                round(p75, 4) if p75 is not None else ""
            ),
            "historical_p90_percent": (
                round(p90, 4) if p90 is not None else ""
            ),
            "historical_p95_percent": (
                round(p95, 4) if p95 is not None else ""
            ),
            "selected_model": row["selected_model"],
            "validation_rmse": row["validation_rmse"],
            "forecast_type": forecast_type,
            "data_freshness": freshness,
            "data_age_months": row[
                "data_age_months_as_of_2026_12"
            ],
            "alert_status": status,
            "explanation": explanation,
        })

        summary_counter[status] += 1
        series_status[series_id][status] += 1

        # Carry projected prices forward for sequential
        # month-to-month comparisons.
        previous_projected_price[series_id] = forecast_price

    # --------------------------------------------------------
    # CREATE SUMMARY BY ALERT STATUS
    # --------------------------------------------------------

    summary_rows = []

    for status in [
        "NORMAL",
        "WATCH",
        "WARNING",
        "CRITICAL",
        "STALE_DATA_REVIEW",
        "GAP_ESTIMATE_NOT_MONITORED",
        "INSUFFICIENT_HISTORY",
    ]:
        summary_rows.append({
            "alert_status": status,
            "number_of_forecast_records": summary_counter[status],
        })

    # --------------------------------------------------------
    # SAVE OUTPUTS
    # --------------------------------------------------------

    write_csv(OUTPUT_ALERTS, alerts)
    write_csv(OUTPUT_SUMMARY, summary_rows)

    # --------------------------------------------------------
    # DISPLAY RESULTS
    # --------------------------------------------------------

    print("\nEARLY-WARNING RESULTS")
    print("-" * 72)

    print(f"Forecast records assessed: {len(alerts)}")

    for status, count in summary_counter.items():
        print(f"{status}: {count}")

    print("\nSERIES-BY-SERIES ALERT SUMMARY")
    print("-" * 72)

    for series_id in sorted(series_status):
        counts = ", ".join(
            f"{status}: {count}"
            for status, count in series_status[series_id].items()
        )
        print(f"{series_id} | {counts}")

    print("\nOUTPUT FILES")
    print("-" * 72)

    print(OUTPUT_ALERTS)
    print(OUTPUT_SUMMARY)

    print("\nCURRENT MARKET EARLY-WARNING COMPLETED")


if __name__ == "__main__":
    main()
