
import csv
import math
from pathlib import Path
from collections import defaultdict

# ============================================================
# PROJECT PATHS
# ============================================================

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT / "data" / "processed"

SELECTION_FILE = DATA_DIR / "final_market_selection_2023_2025.csv"
MONTHLY_FILE = DATA_DIR / "final_market_monthly_prices_2023_2025.csv"

VALIDATION_OUTPUT = DATA_DIR / "rolling_window_model_comparison.csv"
SELECTION_OUTPUT = DATA_DIR / "final_model_selection.csv"
COMPARISON_OUTPUT = DATA_DIR / "final_model_comparison.csv"
HOLDOUT_OUTPUT = DATA_DIR / "final_holdout_predictions.csv"
FORECAST_OUTPUT = DATA_DIR / "final_six_month_forecasts.csv"

MONTHS = [
    f"{year}-{month:02d}"
    for year in range(2023, 2026)
    for month in range(1, 13)
]

FOLDS = [(18, 21), (21, 24), (24, 27), (27, 30)]

TRAIN_SIZE = 30
TEST_SIZE = 6
HORIZON = 6

MODEL_NAMES = [
    "NAIVE",
    "SEASONAL_NAIVE",
    "LINEAR_TREND",
    "MOVING_AVERAGE_3",
    "SIMPLE_EXPONENTIAL_SMOOTHING",
    "HOLT_DAMPED_TREND"
]


# ============================================================
# FILE HELPERS
# ============================================================

def read_csv(path):

    with path.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        return list(csv.DictReader(file))


def write_csv(path, rows):

    if not rows:
        raise ValueError(
            f"No output records generated: {path.name}"
        )

    with path.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=list(rows[0].keys())
        )

        writer.writeheader()
        writer.writerows(rows)


# ============================================================
# FORECASTING MODEL 1: NAIVE
# ============================================================

def naive_forecast(train, horizon):

    return [train[-1]] * horizon


# ============================================================
# FORECASTING MODEL 2: SEASONAL NAIVE
# ============================================================

def seasonal_naive_forecast(train, horizon):

    if len(train) < 12:
        raise ValueError("Insufficient seasonal history.")

    pattern = train[-12:]

    return [
        pattern[index % 12]
        for index in range(horizon)
    ]


# ============================================================
# FORECASTING MODEL 3: LINEAR TREND
# ============================================================

def linear_trend_forecast(train, horizon):

    n = len(train)

    x = list(range(n))

    x_mean = sum(x) / n
    y_mean = sum(train) / n

    denominator = sum(
        (value - x_mean) ** 2
        for value in x
    )

    if denominator == 0:
        slope = 0.0

    else:
        slope = sum(
            (x[i] - x_mean) * (train[i] - y_mean)
            for i in range(n)
        ) / denominator

    intercept = y_mean - slope * x_mean

    return [
        max(0.000001, intercept + slope * position)
        for position in range(n, n + horizon)
    ]


# ============================================================
# FORECASTING MODEL 4: MOVING AVERAGE
# ============================================================

def moving_average_forecast(train, horizon):

    window = train[-3:]

    average = sum(window) / len(window)

    return [average] * horizon


# ============================================================
# FORECASTING MODEL 5: SIMPLE EXPONENTIAL SMOOTHING
# ============================================================

def exponential_smoothing_forecast(
    train,
    horizon,
    alpha=0.30
):

    level = train[0]

    for observation in train[1:]:

        level = (
            alpha * observation
            + (1 - alpha) * level
        )

    return [level] * horizon


# ============================================================
# FORECASTING MODEL 6: HOLT DAMPED TREND
# ============================================================

def holt_damped_forecast(
    train,
    horizon,
    alpha=0.35,
    beta=0.15,
    phi=0.90
):

    if len(train) < 3:
        raise ValueError("Insufficient observations for Holt.")

    level = train[0]

    initial_period = min(3, len(train) - 1)

    trend = (
        train[initial_period] - train[0]
    ) / initial_period

    for observation in train[1:]:

        old_level = level

        level = (
            alpha * observation
            + (1 - alpha) * (
                old_level + phi * trend
            )
        )

        trend = (
            beta * (level - old_level)
            + (1 - beta) * phi * trend
        )

    predictions = []

    damped_factor = 0.0

    for step in range(1, horizon + 1):

        damped_factor += phi ** step

        prediction = (
            level + damped_factor * trend
        )

        predictions.append(
            max(0.000001, prediction)
        )

    return predictions


# ============================================================
# UNIFIED MODEL RUNNER
# ============================================================

def run_models(train, horizon):

    return {

        "NAIVE": naive_forecast(
            train, horizon
        ),

        "SEASONAL_NAIVE": seasonal_naive_forecast(
            train, horizon
        ),

        "LINEAR_TREND": linear_trend_forecast(
            train, horizon
        ),

        "MOVING_AVERAGE_3": moving_average_forecast(
            train, horizon
        ),

        "SIMPLE_EXPONENTIAL_SMOOTHING":
            exponential_smoothing_forecast(
                train, horizon
            ),

        "HOLT_DAMPED_TREND": holt_damped_forecast(
            train, horizon
        )

    }


# ============================================================
# EVALUATION METRICS
# ============================================================

def calculate_metrics(actual, predicted):

    if len(actual) != len(predicted) or not actual:
        raise ValueError("Invalid evaluation arrays.")

    errors = [
        a - p
        for a, p in zip(actual, predicted)
    ]

    mae = sum(
        abs(error)
        for error in errors
    ) / len(errors)

    rmse = math.sqrt(
        sum(error ** 2 for error in errors)
        / len(errors)
    )

    mape = (
        sum(
            abs(error / a)
            for error, a in zip(errors, actual)
            if a != 0
        )
        / len(actual)
    ) * 100

    return {
        "MAE": mae,
        "RMSE": rmse,
        "MAPE": mape
    }


# ============================================================
# MAIN PIPELINE
# ============================================================

def main():

    print("\nIMPROVED COMMODITY FORECASTING PIPELINE")
    print("=" * 70)

    # --------------------------------------------------------
    # STEP 1: VERIFY INPUTS
    # --------------------------------------------------------

    for path in (SELECTION_FILE, MONTHLY_FILE):

        if not path.exists():
            raise FileNotFoundError(path)

    selections = read_csv(SELECTION_FILE)
    monthly_rows = read_csv(MONTHLY_FILE)

    if len(selections) != 5:
        raise ValueError(
            "Expected exactly five selected market series."
        )

    # --------------------------------------------------------
    # STEP 2: ORGANIZE MONTHLY DATA
    # --------------------------------------------------------

    monthly_data = defaultdict(dict)

    for row in monthly_rows:

        series_id = row["SERIES_ID"].strip()
        month = row["MONTH"].strip()

        price = float(
            row["MONTHLY_MEAN_USD"]
        )

        if not math.isfinite(price) or price <= 0:
            raise ValueError(
                f"Invalid price: {series_id} {month}"
            )

        if month in monthly_data[series_id]:
            raise ValueError(
                f"Duplicate observation: {series_id} {month}"
            )

        monthly_data[series_id][month] = price

    # --------------------------------------------------------
    # STEP 3: PREPARE OUTPUTS
    # --------------------------------------------------------

    validation_results = []
    selection_results = []
    holdout_results = []
    prediction_results = []

    # --------------------------------------------------------
    # STEP 4: PROCESS EACH COMMODITY
    # --------------------------------------------------------

    for metadata in selections:

        series_id = metadata["SERIES_ID"]

        commodity = metadata["COMMODITY_NAME"]

        market = metadata["MARKET_NAME"]

        print("\n" + "=" * 70)

        print(
            f"COMMODITY: {commodity} | MARKET: {market}"
        )

        observed = monthly_data[series_id]

        missing = [
            month for month in MONTHS
            if month not in observed
        ]

        if missing:
            raise ValueError(
                f"{series_id} missing months: {missing}"
            )

        values = [
            observed[month]
            for month in MONTHS
        ]

        # ----------------------------------------------------
        # STEP 5: EXPANDING-WINDOW MODEL VALIDATION
        # ----------------------------------------------------

        fold_actual = []
        fold_predictions = {
            name: [] for name in MODEL_NAMES
        }

        for train_end, validation_end in FOLDS:

            train = values[:train_end]

            actual = values[
                train_end:validation_end
            ]

            forecasts = run_models(
                train, len(actual)
            )

            fold_actual.extend(actual)

            for model_name in MODEL_NAMES:

                fold_predictions[model_name].extend(
                    forecasts[model_name]
                )

        validation_metrics = {}

        for model_name in MODEL_NAMES:

            metrics = calculate_metrics(
                fold_actual,
                fold_predictions[model_name]
            )

            validation_metrics[model_name] = metrics

            validation_results.append({

                "SERIES_ID": series_id,
                "COMMODITY_NAME": commodity,
                "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
                "MARKET_NAME": market,

                "MODEL_NAME": model_name,

                "VALIDATION_WINDOWS": len(FOLDS),

                "VALIDATION_OBSERVATIONS": len(fold_actual),

                "VALIDATION_MAE": round(metrics["MAE"], 6),
                "VALIDATION_RMSE": round(metrics["RMSE"], 6),
                "VALIDATION_MAPE": round(metrics["MAPE"], 4)

            })

        # Select model using validation RMSE, then MAPE.
        best_model = min(
            MODEL_NAMES,
            key=lambda name: (
                validation_metrics[name]["RMSE"],
                validation_metrics[name]["MAPE"]
            )
        )

        best = validation_metrics[best_model]

        selection_results.append({

            "SERIES_ID": series_id,
            "COMMODITY_NAME": commodity,
            "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
            "MARKET_NAME": market,

            "SELECTED_MODEL": best_model,

            "VALIDATION_RMSE": round(best["RMSE"], 6),
            "VALIDATION_MAE": round(best["MAE"], 6),
            "VALIDATION_MAPE": round(best["MAPE"], 4),

            "TRAINING_OBSERVATIONS_FINAL": TRAIN_SIZE,

            "VALIDATION_WINDOWS": len(FOLDS)

        })

        print("\nROLLING VALIDATION RESULTS")

        for model_name in MODEL_NAMES:

            metrics = validation_metrics[model_name]

            print(
                model_name,
                "| RMSE:",
                round(metrics["RMSE"], 6),
                "| MAPE:",
                round(metrics["MAPE"], 4),
                "%"
            )

        print("\nSELECTED MODEL:", best_model)

        # ----------------------------------------------------
        # STEP 6: FINAL UNTOUCHED HOLDOUT EVALUATION
        # ----------------------------------------------------

        training = values[:TRAIN_SIZE]

        actual_test = values[
            TRAIN_SIZE:TRAIN_SIZE + TEST_SIZE
        ]

        test_months = MONTHS[
            TRAIN_SIZE:TRAIN_SIZE + TEST_SIZE
        ]

        holdout_forecasts = run_models(
            training,
            TEST_SIZE
        )

        for model_name in MODEL_NAMES:

            predicted = holdout_forecasts[model_name]

            metrics = calculate_metrics(
                actual_test,
                predicted
            )

            holdout_results.append({

                "SERIES_ID": series_id,
                "COMMODITY_NAME": commodity,
                "MARKET_NAME": market,

                "MODEL_NAME": model_name,

                "SELECTED_FROM_ROLLING_VALIDATION": (
                    "YES" if model_name == best_model else "NO"
                ),

                "TEST_OBSERVATIONS": TEST_SIZE,

                "MAE": round(metrics["MAE"], 6),
                "RMSE": round(metrics["RMSE"], 6),
                "MAPE_PERCENT": round(metrics["MAPE"], 4)

            })

            for month, actual, forecast in zip(
                test_months,
                actual_test,
                predicted
            ):

                prediction_results.append({

                    "SERIES_ID": series_id,
                    "COMMODITY_NAME": commodity,
                    "MARKET_NAME": market,

                    "MONTH": month,
                    "MODEL_NAME": model_name,

                    "ACTUAL_USD_PRICE": round(actual, 6),

                    "PREDICTED_USD_PRICE": round(
                        forecast, 6
                    ),

                    "ABSOLUTE_ERROR": round(
                        abs(actual - forecast), 6
                    ),

                    "SELECTED_FROM_ROLLING_VALIDATION": (
                        "YES" if model_name == best_model else "NO"
                    )

                })

        selected_holdout = calculate_metrics(
            actual_test,
            holdout_forecasts[best_model]
        )

        print("\nFINAL HOLDOUT PERFORMANCE")

        print("Model:", best_model)

        print("MAE:", round(selected_holdout["MAE"], 6))

        print("RMSE:", round(selected_holdout["RMSE"], 6))

        print("MAPE:", round(selected_holdout["MAPE"], 4), "%")

        # ----------------------------------------------------
        # STEP 7: REFIT SELECTED MODEL ON ALL 36 MONTHS
        # ----------------------------------------------------

        future_forecast = run_models(
            values,
            HORIZON
        )[best_model]

        print("\nSIX-MONTH HISTORICAL-ORIGIN PROJECTIONS")

        for index, price in enumerate(
            future_forecast,
            start=1
        ):

            month = f"2026-{index:02d}"

            print(
                month,
                "| USD:",
                round(price, 6)
            )

            prediction_results.append({

                "SERIES_ID": series_id,
                "COMMODITY_NAME": commodity,
                "MARKET_NAME": market,

                "MONTH": month,
                "MODEL_NAME": best_model,

                "ACTUAL_USD_PRICE": "",

                "PREDICTED_USD_PRICE": round(
                    price, 6
                ),

                "ABSOLUTE_ERROR": "",

                "SELECTED_FROM_ROLLING_VALIDATION": "YES"

            })

    # --------------------------------------------------------
    # STEP 8: SAVE OUTPUT FILES
    # --------------------------------------------------------

    write_csv(
        VALIDATION_OUTPUT,
        validation_results
    )

    write_csv(
        SELECTION_OUTPUT,
        selection_results
    )

    write_csv(
        COMPARISON_OUTPUT,
        holdout_results
    )

    write_csv(
        HOLDOUT_OUTPUT,
        prediction_results
    )

    # Build separate future-forecast file.
    future_rows = []

    for metadata in selections:

        rows = [
            row for row in prediction_results
            if (
                row["SERIES_ID"] == metadata["SERIES_ID"]
                and row["ACTUAL_USD_PRICE"] == ""
            )
        ]

        selected_model = next(
            row["SELECTED_MODEL"]
            for row in selection_results
            if row["SERIES_ID"] == metadata["SERIES_ID"]
        )

        for row in rows:

            future_rows.append({

                "SERIES_ID": row["SERIES_ID"],
                "COMMODITY_NAME": row["COMMODITY_NAME"],
                "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
                "MARKET_NAME": row["MARKET_NAME"],

                "FORECAST_ORIGIN": "2025-12",

                "FORECAST_MONTH": row["MONTH"],

                "SELECTED_MODEL": selected_model,

                "FORECAST_USD_PRICE": row[
                    "PREDICTED_USD_PRICE"
                ]

            })

    write_csv(
        FORECAST_OUTPUT,
        future_rows
    )

    # --------------------------------------------------------
    # STEP 9: FINAL SUMMARY
    # --------------------------------------------------------

    print("\n" + "=" * 70)

    print("IMPROVED FORECASTING PIPELINE COMPLETED")

    print("-" * 70)

    print("Commodities:", len(selections))

    print("Models evaluated:", len(MODEL_NAMES))

    print("Rolling validation predictions:", len(validation_results))

    print("Holdout model comparisons:", len(holdout_results))

    print("Holdout predictions:", len([
        row for row in prediction_results
        if row["ACTUAL_USD_PRICE"] != ""
    ]))

    print("Future projections:", len(future_rows))

    print("\nFINAL SELECTED MODELS")

    for row in selection_results:

        print(
            row["COMMODITY_NAME"],
            "|",
            row["SELECTED_MODEL"],
            "| Validation RMSE:",
            row["VALIDATION_RMSE"]
        )

    print("\nOUTPUT FILES")

    print(VALIDATION_OUTPUT)
    print(SELECTION_OUTPUT)
    print(COMPARISON_OUTPUT)
    print(HOLDOUT_OUTPUT)
    print(FORECAST_OUTPUT)


if __name__ == "__main__":
    main()
