
from pathlib import Path
from datetime import datetime
from collections import defaultdict
import csv
import math

# ============================================================
# CURRENT MARKET FORECASTING PIPELINE
# Project: Global Commodity Price Prediction and Early Warning
# Historical data: 2023-2026
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = (
    ROOT / "data" / "processed"
    / "final_forecasting_selected_series_monthly_2023_2026.csv"
)

OUTPUT_DIR = ROOT / "data" / "processed"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

AS_OF_MONTH = "2026-12"
FORECAST_HORIZON = 6

MODELS = [
    "Naive",
    "Seasonal Naive",
    "Moving Average 3",
    "Linear Trend",
]


def month_number(month_text):
    """Convert YYYY-MM into a continuous month number."""
    date = datetime.strptime(month_text, "%Y-%m")
    return date.year * 12 + date.month - 1


def month_text(number):
    """Convert a continuous month number into YYYY-MM."""
    year = number // 12
    month = number % 12 + 1
    return f"{year:04d}-{month:02d}"


def add_months(month, amount):
    return month_text(month_number(month) + amount)


def write_csv(path, rows):
    if not rows:
        print(f"WARNING: No rows to write: {path.name}")
        return

    with path.open("w", newline="", encoding="utf-8-sig") as file:
        writer = csv.DictWriter(file, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


def linear_trend(history, target_month):
    """Fit a simple linear trend using actual calendar month positions."""
    if len(history) < 2:
        return history[-1]["price"]

    first_month = month_number(history[0]["month"])

    x_values = [
        month_number(item["month"]) - first_month
        for item in history
    ]
    y_values = [item["price"] for item in history]

    x_mean = sum(x_values) / len(x_values)
    y_mean = sum(y_values) / len(y_values)

    denominator = sum((x - x_mean) ** 2 for x in x_values)

    if denominator == 0:
        return y_values[-1]

    slope = sum(
        (x - x_mean) * (y - y_mean)
        for x, y in zip(x_values, y_values)
    ) / denominator

    intercept = y_mean - slope * x_mean

    target_x = month_number(target_month) - first_month
    return intercept + slope * target_x


def predict(model, history, target_month):
    """Predict one target month using information before the target."""
    if not history:
        return None

    last_price = history[-1]["price"]

    if model == "Naive":
        prediction = last_price

    elif model == "Seasonal Naive":
        previous_year_month = add_months(target_month, -12)

        matching = [
            item["price"]
            for item in history
            if item["month"] == previous_year_month
        ]

        prediction = matching[-1] if matching else last_price

    elif model == "Moving Average 3":
        recent_prices = [
            item["price"] for item in history[-3:]
        ]
        prediction = sum(recent_prices) / len(recent_prices)

    elif model == "Linear Trend":
        prediction = linear_trend(history, target_month)

    else:
        raise ValueError(f"Unknown model: {model}")

    # Commodity prices cannot be negative.
    return max(0.0, prediction)


def calculate_metrics(predictions):
    if not predictions:
        return None, None, None

    errors = [
        item["actual"] - item["prediction"]
        for item in predictions
    ]

    mae = sum(abs(error) for error in errors) / len(errors)

    rmse = math.sqrt(
        sum(error ** 2 for error in errors) / len(errors)
    )

    percentage_errors = [
        abs(item["actual"] - item["prediction"])
        / item["actual"] * 100
        for item in predictions
        if item["actual"] != 0
    ]

    mape = (
        sum(percentage_errors) / len(percentage_errors)
        if percentage_errors else None
    )

    return mae, rmse, mape


def data_age_months(latest_month):
    return month_number(AS_OF_MONTH) - month_number(latest_month)


def freshness_label(age):
    if age <= 1:
        return "RECENT"
    if age <= 3:
        return "STALE"
    return "VERY STALE"


def main():
    if not SOURCE_FILE.exists():
        raise FileNotFoundError(
            f"Source dataset not found: {SOURCE_FILE}"
        )

    required_columns = {
        "series_id",
        "countryiso3",
        "market_id",
        "market",
        "commodity",
        "observation_month",
        "usd_price",
        "currency",
        "unit",
        "pricetype",
        "record_status",
    }

    grouped = defaultdict(list)
    metadata = {}

    print("\nCURRENT MARKET FORECASTING PIPELINE")
    print("=" * 72)

    with SOURCE_FILE.open(
        "r", newline="", encoding="utf-8-sig"
    ) as file:
        reader = csv.DictReader(file)

        missing_columns = required_columns - set(reader.fieldnames or [])

        if missing_columns:
            raise ValueError(
                "Missing required CSV columns: "
                + ", ".join(sorted(missing_columns))
            )

        for row in reader:
            if row["record_status"].strip().upper() != "OBSERVED":
                continue

            try:
                month = row["observation_month"].strip()[:7]
                datetime.strptime(month, "%Y-%m")

                price = float(row["usd_price"])

                if not math.isfinite(price) or price <= 0:
                    continue

                series_id = row["series_id"].strip()

                if not series_id:
                    continue

                grouped[series_id].append({
                    "month": month,
                    "price": price,
                })

                metadata[series_id] = {
                    "country": row["countryiso3"].strip(),
                    "market": row["market"].strip(),
                    "commodity": row["commodity"].strip(),
                    "unit": row["unit"].strip(),
                    "currency": row["currency"].strip(),
                    "price_type": row["pricetype"].strip(),
                    "market_id": row["market_id"].strip(),
                }

            except (ValueError, TypeError, KeyError):
                continue

    if not grouped:
        raise ValueError("No valid observed market records were found.")

    validation_details = []
    comparison_rows = []
    selected_rows = []
    forecast_rows = []
    summary_rows = []

    for series_id, observations in sorted(grouped.items()):
        observations.sort(key=lambda item: item["month"])

        # Check duplicate months before modelling.
        months = [item["month"] for item in observations]

        if len(months) != len(set(months)):
            raise ValueError(
                f"Duplicate observation months found in {series_id}"
            )

        latest_month = observations[-1]["month"]
        latest_price = observations[-1]["price"]
        age = data_age_months(latest_month)

        print(
            f"\n{series_id} | {metadata[series_id]['commodity']} "
            f"| {metadata[series_id]['market']}"
        )
        print(
            f"Observed months: {len(observations)} "
            f"| Latest: {latest_month} "
            f"| Latest USD price: {latest_price:.4f}"
        )

        # ----------------------------------------------------
        # ROLLING VALIDATION
        # Four chronological validation windows.
        # Each window forecasts the next three calendar months.
        # Missing months are not filled or treated as observations.
        # ----------------------------------------------------

        series_predictions = {
            model: [] for model in MODELS
        }

        validation_origins = [
            add_months(latest_month, -12),
            add_months(latest_month, -9),
            add_months(latest_month, -6),
            add_months(latest_month, -3),
        ]

        completed_folds = 0

        for fold_number, origin in enumerate(
            validation_origins, start=1
        ):
            training = [
                item for item in observations
                if item["month"] <= origin
            ]

            horizon_end = add_months(origin, 3)

            testing = [
                item for item in observations
                if origin < item["month"] <= horizon_end
            ]

            if len(training) < 18 or not testing:
                continue

            completed_folds += 1

            for actual_item in testing:
                target_month = actual_item["month"]

                for model in MODELS:
                    prediction = predict(
                        model, training, target_month
                    )

                    result = {
                        "series_id": series_id,
                        "country": metadata[series_id]["country"],
                        "commodity": metadata[series_id]["commodity"],
                        "market": metadata[series_id]["market"],
                        "model": model,
                        "fold": fold_number,
                        "training_origin": origin,
                        "target_month": target_month,
                        "actual_usd_price": round(
                            actual_item["price"], 6
                        ),
                        "predicted_usd_price": round(
                            prediction, 6
                        ),
                        "absolute_error": round(
                            abs(actual_item["price"] - prediction), 6
                        ),
                    }

                    validation_details.append(result)

                    series_predictions[model].append({
                        "actual": actual_item["price"],
                        "prediction": prediction,
                    })

        if completed_folds == 0:
            print("WARNING: Not enough data for rolling validation.")
            continue

        # ----------------------------------------------------
        # MODEL COMPARISON AND SELECTION
        # Lowest rolling-validation RMSE wins.
        # ----------------------------------------------------

        model_metrics = {}

        for model in MODELS:
            predictions = series_predictions[model]
            mae, rmse, mape = calculate_metrics(predictions)

            if rmse is None:
                continue

            model_metrics[model] = {
                "mae": mae,
                "rmse": rmse,
                "mape": mape,
                "prediction_count": len(predictions),
            }

            comparison_rows.append({
                "series_id": series_id,
                "country": metadata[series_id]["country"],
                "commodity": metadata[series_id]["commodity"],
                "market": metadata[series_id]["market"],
                "model": model,
                "validation_predictions": len(predictions),
                "validation_mae": round(mae, 6),
                "validation_rmse": round(rmse, 6),
                "validation_mape_percent": (
                    round(mape, 4) if mape is not None else ""
                ),
            })

        if not model_metrics:
            continue

        best_model = min(
            model_metrics,
            key=lambda model: model_metrics[model]["rmse"]
        )

        best_metrics = model_metrics[best_model]
        validation_rmse = best_metrics["rmse"]

        selected_rows.append({
            "series_id": series_id,
            "country": metadata[series_id]["country"],
            "commodity": metadata[series_id]["commodity"],
            "market": metadata[series_id]["market"],
            "market_id": metadata[series_id]["market_id"],
            "unit": metadata[series_id]["unit"],
            "price_type": metadata[series_id]["price_type"],
            "observed_months": len(observations),
            "latest_observed_month": latest_month,
            "latest_observed_usd_price": round(latest_price, 6),
            "validation_folds": completed_folds,
            "selected_model": best_model,
            "validation_mae": round(best_metrics["mae"], 6),
            "validation_rmse": round(validation_rmse, 6),
            "validation_mape_percent": (
                round(best_metrics["mape"], 4)
                if best_metrics["mape"] is not None else ""
            ),
            "data_age_months_as_of_2026_12": age,
            "data_freshness": freshness_label(age),
        })

        print(
            f"Selected model: {best_model} "
            f"| Validation RMSE: {validation_rmse:.6f}"
        )

        # ----------------------------------------------------
        # SIX-MONTH PROJECTION
        # Uses the selected model and all available observations.
        # ----------------------------------------------------

        for step in range(1, FORECAST_HORIZON + 1):
            target_month = add_months(latest_month, step)

            prediction = predict(
                best_model, observations, target_month
            )

            # This is an indicative range based on validation RMSE,
            # not a statistical confidence interval.
            lower = max(0.0, prediction - validation_rmse)
            upper = prediction + validation_rmse

            forecast_type = (
                "GAP_PROJECTION_NOT_OBSERVED"
                if target_month <= AS_OF_MONTH
                else "FUTURE_FORECAST"
            )

            forecast_rows.append({
                "series_id": series_id,
                "country": metadata[series_id]["country"],
                "commodity": metadata[series_id]["commodity"],
                "market": metadata[series_id]["market"],
                "unit": metadata[series_id]["unit"],
                "price_type": metadata[series_id]["price_type"],
                "latest_observed_month": latest_month,
                "forecast_month": target_month,
                "forecast_usd_price": round(prediction, 6),
                "indicative_lower": round(lower, 6),
                "indicative_upper": round(upper, 6),
                "selected_model": best_model,
                "validation_rmse": round(validation_rmse, 6),
                "data_age_months_as_of_2026_12": age,
                "data_freshness": freshness_label(age),
                "forecast_type": forecast_type,
            })

        summary_rows.append({
            "series_id": series_id,
            "country": metadata[series_id]["country"],
            "commodity": metadata[series_id]["commodity"],
            "market": metadata[series_id]["market"],
            "latest_observed_month": latest_month,
            "latest_observed_usd_price": round(latest_price, 6),
            "selected_model": best_model,
            "validation_rmse": round(validation_rmse, 6),
            "validation_mape_percent": (
                round(best_metrics["mape"], 4)
                if best_metrics["mape"] is not None else ""
            ),
            "data_age_months_as_of_2026_12": age,
            "data_freshness": freshness_label(age),
            "first_projection_month": add_months(latest_month, 1),
            "sixth_projection_month": add_months(
                latest_month, FORECAST_HORIZON
            ),
        })

    # --------------------------------------------------------
    # SAVE ALL OUTPUTS
    # --------------------------------------------------------

    write_csv(
        OUTPUT_DIR / "current_market_model_validation_2023_2026.csv",
        validation_details
    )

    write_csv(
        OUTPUT_DIR / "current_market_model_comparison_2023_2026.csv",
        comparison_rows
    )

    write_csv(
        OUTPUT_DIR / "current_market_selected_models_2023_2026.csv",
        selected_rows
    )

    write_csv(
        OUTPUT_DIR / "current_market_forecasts_6_months_2026_2027.csv",
        forecast_rows
    )

    write_csv(
        OUTPUT_DIR / "current_market_forecast_summary_2026_2027.csv",
        summary_rows
    )

    # --------------------------------------------------------
    # FINAL REPORT
    # --------------------------------------------------------

    print("\n" + "=" * 72)
    print("CURRENT MARKET FORECASTING SUMMARY")
    print("=" * 72)

    print(f"Series processed: {len(grouped)}")
    print(f"Series with selected models: {len(selected_rows)}")
    print(f"Validation prediction rows: {len(validation_details)}")
    print(f"Forecast rows: {len(forecast_rows)}")

    print("\nSELECTED MODELS")
    print("-" * 72)

    for row in selected_rows:
        print(
            f"{row['country']} | {row['commodity']} | "
            f"{row['market']} | {row['selected_model']} | "
            f"MAPE: {row['validation_mape_percent']}%"
        )

    print("\nDATA FRESHNESS")
    print("-" * 72)

    for row in summary_rows:
        print(
            f"{row['series_id']} | Latest: "
            f"{row['latest_observed_month']} | "
            f"{row['data_freshness']} "
            f"({row['data_age_months_as_of_2026_12']} month(s) behind)"
        )

    print("\nOUTPUT FILES")
    print("-" * 72)

    print("1. current_market_model_validation_2023_2026.csv")
    print("2. current_market_model_comparison_2023_2026.csv")
    print("3. current_market_selected_models_2023_2026.csv")
    print("4. current_market_forecasts_6_months_2026_2027.csv")
    print("5. current_market_forecast_summary_2026_2027.csv")

    print("\nCURRENT MARKET FORECASTING COMPLETED")


if __name__ == "__main__":
    main()
