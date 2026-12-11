
import csv
import math
from pathlib import Path
from collections import defaultdict

# ============================================================
# PROJECT PATHS
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

DATA_DIR = ROOT / "data" / "processed"

SELECTION_FILE = (
    DATA_DIR / "final_market_selection_2023_2025.csv"
)

MONTHLY_FILE = (
    DATA_DIR / "final_market_monthly_prices_2023_2025.csv"
)

COMPARISON_FILE = (
    DATA_DIR / "final_model_comparison.csv"
)

HOLDOUT_FILE = (
    DATA_DIR / "final_holdout_predictions.csv"
)

FORECAST_FILE = (
    DATA_DIR / "final_six_month_forecasts.csv"
)

EXPECTED_MONTHS = [
    f"{year}-{month:02d}"
    for year in range(2023, 2026)
    for month in range(1, 13)
]

TRAIN_SIZE = 30
TEST_SIZE = 6
FORECAST_HORIZON = 6

MODEL_NAMES = [
    "NAIVE",
    "SEASONAL_NAIVE",
    "LINEAR_TREND"
]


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
            f"No records available for {path.name}"
        )

    path.parent.mkdir(
        parents=True,
        exist_ok=True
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


def calculate_metrics(actual, predicted):

    if len(actual) != len(predicted) or not actual:
        raise ValueError("Invalid forecast evaluation data.")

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
        "MAE": round(mae, 6),
        "RMSE": round(rmse, 6),
        "MAPE": round(mape, 4)
    }


# ============================================================
# FORECASTING MODELS
# ============================================================

def naive_forecast(train, horizon):

    return [
        train[-1]
    ] * horizon


def seasonal_naive_forecast(train, horizon):

    if len(train) < 12:
        raise ValueError(
            "Seasonal Naive requires at least 12 months."
        )

    return [
        train[-12 + index]
        for index in range(horizon)
    ]


def linear_trend_forecast(train, horizon):

    x_values = list(range(len(train)))

    x_mean = sum(x_values) / len(x_values)
    y_mean = sum(train) / len(train)

    denominator = sum(
        (x - x_mean) ** 2
        for x in x_values
    )

    if denominator == 0:

        slope = 0

    else:

        slope = sum(
            (x - x_mean) * (y - y_mean)
            for x, y in zip(x_values, train)
        ) / denominator

    intercept = y_mean - slope * x_mean

    return [
        intercept + slope * index
        for index in range(
            len(train),
            len(train) + horizon
        )
    ]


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
        )
    }


# ============================================================
# MAIN PROCESS
# ============================================================

def main():

    print("\nFINAL COMMODITY FORECASTING")
    print("=" * 65)

    # --------------------------------------------------------
    # STEP 1: VERIFY INPUT FILES
    # --------------------------------------------------------

    for path in (SELECTION_FILE, MONTHLY_FILE):

        if not path.exists():
            raise FileNotFoundError(
                f"Missing input file: {path}"
            )

    # --------------------------------------------------------
    # STEP 2: LOAD SELECTED MARKETS
    # --------------------------------------------------------

    selected_markets = read_csv(SELECTION_FILE)

    if len(selected_markets) != 5:
        raise ValueError(
            f"Expected 5 selected markets, "
            f"found {len(selected_markets)}."
        )

    monthly_rows = read_csv(MONTHLY_FILE)

    if len(monthly_rows) != 180:
        raise ValueError(
            f"Expected 180 monthly observations, "
            f"found {len(monthly_rows)}."
        )

    print("Selected markets:", len(selected_markets))
    print("Monthly observations:", len(monthly_rows))

    # --------------------------------------------------------
    # STEP 3: GROUP MONTHLY DATA BY SERIES
    # --------------------------------------------------------

    monthly_data = defaultdict(dict)

    for row in monthly_rows:

        series_id = row["SERIES_ID"].strip()

        month = row["MONTH"].strip()

        try:

            price = float(
                row["MONTHLY_MEAN_USD"]
            )

        except (ValueError, TypeError):

            raise ValueError(
                f"Invalid price for {series_id}, {month}"
            )

        if not math.isfinite(price) or price <= 0:

            raise ValueError(
                f"Non-positive price for {series_id}, {month}"
            )

        if month in monthly_data[series_id]:

            raise ValueError(
                f"Duplicate monthly observation: "
                f"{series_id}, {month}"
            )

        monthly_data[series_id][month] = price

    # --------------------------------------------------------
    # STEP 4: PREPARE OUTPUT COLLECTIONS
    # --------------------------------------------------------

    comparison_results = []
    holdout_predictions = []
    future_forecasts = []

    # --------------------------------------------------------
    # STEP 5: TRAIN AND EVALUATE EACH COMMODITY
    # --------------------------------------------------------

    for metadata in selected_markets:

        series_id = metadata["SERIES_ID"]

        commodity = metadata["COMMODITY_NAME"]

        market = metadata["MARKET_NAME"]

        best_model = (
            metadata["BEST_VALIDATION_MODEL"]
            .strip()
            .upper()
        )

        print("\n" + "-" * 65)

        print(
            "COMMODITY:",
            commodity,
            "| MARKET:",
            market
        )

        if best_model not in MODEL_NAMES:

            raise ValueError(
                f"Unknown selected model for "
                f"{commodity}: {best_model}"
            )

        observations = monthly_data[series_id]

        missing = [
            month
            for month in EXPECTED_MONTHS
            if month not in observations
        ]

        if missing:

            raise ValueError(
                f"{commodity} has missing months: {missing}"
            )

        values = [
            observations[month]
            for month in EXPECTED_MONTHS
        ]

        # ----------------------------------------------------
        # STEP 5A: TRAINING PERIOD AND TEST PERIOD
        # ----------------------------------------------------

        training = values[:TRAIN_SIZE]

        actual_test = values[
            TRAIN_SIZE:TRAIN_SIZE + TEST_SIZE
        ]

        test_months = EXPECTED_MONTHS[
            TRAIN_SIZE:TRAIN_SIZE + TEST_SIZE
        ]

        print("Training observations:", len(training))
        print("Testing observations:", len(actual_test))

        print(
            "Selected using rolling validation:",
            best_model
        )

        # ----------------------------------------------------
        # STEP 5B: GENERATE TEST PREDICTIONS
        # ----------------------------------------------------

        predictions = run_models(
            training,
            TEST_SIZE
        )

        model_metrics = {}

        for model_name in MODEL_NAMES:

            predicted = predictions[model_name]

            metrics = calculate_metrics(
                actual_test,
                predicted
            )

            model_metrics[model_name] = metrics

            comparison_results.append({

                "SERIES_ID": series_id,
                "COMMODITY_NAME": commodity,
                "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
                "MARKET_NAME": market,

                "MODEL_NAME": model_name,

                "SELECTED_FROM_VALIDATION": (
                    "YES"
                    if model_name == best_model
                    else "NO"
                ),

                "TEST_OBSERVATIONS": TEST_SIZE,

                "MAE": metrics["MAE"],
                "RMSE": metrics["RMSE"],
                "MAPE_PERCENT": metrics["MAPE"]

            })

            # Save actual versus predicted test values.
            for month, actual, forecast in zip(
                test_months,
                actual_test,
                predicted
            ):

                holdout_predictions.append({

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

                    "SELECTED_FROM_VALIDATION": (
                        "YES"
                        if model_name == best_model
                        else "NO"
                    )

                })

        selected_metrics = model_metrics[best_model]

        print("\nFINAL HOLDOUT PERFORMANCE")

        print("Model:", best_model)

        print("MAE:", selected_metrics["MAE"])

        print("RMSE:", selected_metrics["RMSE"])

        print("MAPE:", selected_metrics["MAPE"], "%")

        # ----------------------------------------------------
        # STEP 6: REFIT SELECTED MODEL ON ALL 36 MONTHS
        # ----------------------------------------------------

        final_predictions = run_models(
            values,
            FORECAST_HORIZON
        )

        selected_forecast = final_predictions[
            best_model
        ]

        # The source dataset ends in December 2025.
        future_months = [
            f"2026-{month:02d}"
            for month in range(1, 7)
        ]

        print("\nMODEL-BASED SIX-MONTH PROJECTION")

        for month, forecast in zip(
            future_months,
            selected_forecast
        ):

            print(
                month,
                "| Forecast USD:",
                round(forecast, 6)
            )

            future_forecasts.append({

                "SERIES_ID": series_id,
                "COMMODITY_NAME": commodity,
                "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
                "MARKET_NAME": market,

                "FORECAST_ORIGIN": "2025-12",

                "FORECAST_MONTH": month,

                "SELECTED_MODEL": best_model,

                "FORECAST_USD_PRICE": round(
                    forecast, 6
                )

            })

    # --------------------------------------------------------
    # STEP 7: SAVE MODEL COMPARISON
    # --------------------------------------------------------

    write_csv(
        COMPARISON_FILE,
        comparison_results
    )

    # --------------------------------------------------------
    # STEP 8: SAVE HOLDOUT PREDICTIONS
    # --------------------------------------------------------

    write_csv(
        HOLDOUT_FILE,
        holdout_predictions
    )

    # --------------------------------------------------------
    # STEP 9: SAVE SIX-MONTH PROJECTIONS
    # --------------------------------------------------------

    write_csv(
        FORECAST_FILE,
        future_forecasts
    )

    # --------------------------------------------------------
    # STEP 10: FINAL SUMMARY
    # --------------------------------------------------------

    print("\n" + "=" * 65)

    print("FINAL FORECASTING SUMMARY")

    print("-" * 65)

    print("Commodities forecasted:", len(selected_markets))

    print("Models compared:", len(MODEL_NAMES))

    print("Holdout observations per commodity:", TEST_SIZE)

    print("Total holdout predictions:", len(holdout_predictions))

    print("Six-month projections:", len(future_forecasts))

    print("\nOUTPUT FILES")

    print("Model comparison:", COMPARISON_FILE)

    print("Holdout predictions:", HOLDOUT_FILE)

    print("Six-month projections:", FORECAST_FILE)

    print("\nFINAL FORECASTING COMPLETED")


if __name__ == "__main__":
    main()
