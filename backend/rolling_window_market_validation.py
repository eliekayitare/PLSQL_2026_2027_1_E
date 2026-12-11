
import csv
import math
from pathlib import Path
from collections import defaultdict

# ============================================================
# PROJECT PATHS
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

MONTHLY_FILE = (
    ROOT / "data" / "processed"
    / "market_series_monthly_prices.csv"
)

BACKTEST_FILE = (
    ROOT / "data" / "processed"
    / "market_series_backtest_results.csv"
)

DIAGNOSTIC_FILE = (
    ROOT / "data" / "processed"
    / "backtest_flat_series_diagnostics.csv"
)

OUTPUT_FILE = (
    ROOT / "data" / "processed"
    / "rolling_window_market_validation.csv"
)

KEY_COLUMNS = [
    "COUNTRY_ISO3",
    "MARKET_ID",
    "COMMODITY_NAME",
    "UNIT_CODE",
    "PRICE_TYPE"
]

EXPECTED_MONTHS = [
    f"{year}-{month:02d}"
    for year in range(2023, 2026)
    for month in range(1, 13)
]

# Four expanding-window validation folds.
FOLDS = [
    (18, 21),
    (21, 24),
    (24, 27),
    (27, 30)
]

HORIZON = 3


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def clean_row(row):

    return {
        key.strip().upper(): (
            value.strip()
            if isinstance(value, str)
            else str(value or "").strip()
        )
        for key, value in row.items()
        if key is not None
    }


def normalize_value(value, column):

    value = (value or "").strip()

    if column == "MARKET_ID":

        try:
            number = float(value)

            if math.isfinite(number) and number.is_integer():
                return str(int(number))

        except (ValueError, TypeError):
            pass

    return " ".join(value.upper().split())


def get_key(row):

    return tuple(
        normalize_value(row.get(column), column)
        for column in KEY_COLUMNS
    )


def get_base_key(row):

    return tuple(
        normalize_value(row.get(column), column)
        for column in KEY_COLUMNS
        if column != "PRICE_TYPE"
    )


def calculate_metrics(actual, predicted):

    if len(actual) != len(predicted) or not actual:
        raise ValueError("Invalid forecasting arrays.")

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
        intercept + slope * x
        for x in range(
            len(train),
            len(train) + horizon
        )
    ]


# ============================================================
# STEP 1: LOAD CANDIDATES AND DIAGNOSTIC CLASSIFICATIONS
# ============================================================

def load_candidates():

    candidates = {}

    with BACKTEST_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        if not reader.fieldnames:
            raise ValueError("Backtest file has no header.")

        required = (
            set(KEY_COLUMNS)
            | {"MARKET_NAME"}
        )

        missing = required - set(reader.fieldnames)

        if missing:
            raise ValueError(
                "Missing backtest columns: "
                + ", ".join(sorted(missing))
            )

        for original_row in reader:

            row = clean_row(original_row)

            key = get_key(row)

            if any(key):
                candidates[key] = row

    if not candidates:
        raise ValueError(
            "No valid market candidates were found."
        )

    # Read diagnostic classifications separately.
    # PRICE_TYPE is not required in the diagnostic file.
    classifications = {}

    if DIAGNOSTIC_FILE.exists():

        with DIAGNOSTIC_FILE.open(
            "r",
            encoding="utf-8-sig",
            newline=""
        ) as file:

            reader = csv.DictReader(file)

            for original_row in reader:

                row = clean_row(original_row)

                classifications[
                    get_base_key(row)
                ] = row.get(
                    "SERIES_CLASSIFICATION",
                    "UNKNOWN"
                )

    return candidates, classifications


# ============================================================
# STEP 2: LOAD MONTHLY PRICE OBSERVATIONS
# ============================================================

def load_monthly_prices(candidates):

    monthly_data = defaultdict(dict)

    matched_rows = 0
    unmatched_rows = 0
    invalid_rows = 0

    with MONTHLY_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        if not reader.fieldnames:
            raise ValueError(
                "Monthly price file has no header."
            )

        required = (
            set(KEY_COLUMNS)
            | {
                "MONTH",
                "MONTHLY_MEAN_USD"
            }
        )

        missing = required - set(reader.fieldnames)

        if missing:
            raise ValueError(
                "Missing monthly CSV columns: "
                + ", ".join(sorted(missing))
            )

        for original_row in reader:

            row = clean_row(original_row)

            key = get_key(row)

            if key not in candidates:
                unmatched_rows += 1
                continue

            month = row.get("MONTH", "")

            if month not in EXPECTED_MONTHS:
                invalid_rows += 1
                continue

            try:
                price = float(
                    row["MONTHLY_MEAN_USD"]
                )

            except (ValueError, TypeError):
                invalid_rows += 1
                continue

            if not math.isfinite(price) or price <= 0:
                invalid_rows += 1
                continue

            if month in monthly_data[key]:
                raise ValueError(
                    f"Duplicate monthly observation: "
                    f"{key} | {month}"
                )

            monthly_data[key][month] = price

            matched_rows += 1

    return (
        monthly_data,
        matched_rows,
        unmatched_rows,
        invalid_rows
    )


# ============================================================
# STEP 3: ROLLING-WINDOW FORECAST VALIDATION
# ============================================================

def validate_market(values):

    predictions = {
        "NAIVE": [],
        "SEASONAL_NAIVE": [],
        "LINEAR_TREND": []
    }

    actual_values = []

    for train_end, validation_end in FOLDS:

        train = values[:train_end]

        actual = values[
            train_end:validation_end
        ]

        # Model 1: Naive.
        naive = [
            train[-1]
        ] * HORIZON

        # Model 2: Seasonal naive.
        seasonal = [
            values[index - 12]
            for index in range(
                train_end,
                validation_end
            )
        ]

        # Model 3: Linear trend.
        trend = linear_trend_forecast(
            train,
            HORIZON
        )

        predictions["NAIVE"].extend(naive)

        predictions["SEASONAL_NAIVE"].extend(
            seasonal
        )

        predictions["LINEAR_TREND"].extend(
            trend
        )

        actual_values.extend(actual)

    model_results = {}

    for model_name, forecast in predictions.items():

        model_results[model_name] = calculate_metrics(
            actual_values,
            forecast
        )

    best_model = min(
        model_results,
        key=lambda model: model_results[model]["RMSE"]
    )

    return model_results, best_model, actual_values


# ============================================================
# STEP 4: MAIN PROCESS
# ============================================================

def main():

    if not MONTHLY_FILE.exists():
        raise FileNotFoundError(MONTHLY_FILE)

    if not BACKTEST_FILE.exists():
        raise FileNotFoundError(BACKTEST_FILE)

    print("\nROLLING-WINDOW MARKET VALIDATION")
    print("=" * 65)

    # Load candidates.
    candidates, classifications = load_candidates()

    print(
        "Complete candidate series:",
        len(candidates)
    )

    # Load monthly prices.
    (
        monthly_data,
        matched_rows,
        unmatched_rows,
        invalid_rows
    ) = load_monthly_prices(candidates)

    print(
        "Matching monthly observations:",
        matched_rows
    )

    print(
        "Unmatched monthly observations:",
        unmatched_rows
    )

    print(
        "Invalid monthly observations:",
        invalid_rows
    )

    # Evaluate every market.
    results = []

    incomplete = 0

    print("\nEvaluating forecasting candidates...")

    for key, metadata in candidates.items():

        observations = monthly_data[key]

        missing_months = [
            month
            for month in EXPECTED_MONTHS
            if month not in observations
        ]

        if missing_months:

            incomplete += 1

            print(
                "Skipped:",
                metadata["MARKET_NAME"],
                "| Missing months:",
                len(missing_months)
            )

            continue

        values = [
            observations[month]
            for month in EXPECTED_MONTHS
        ]

        model_results, best_model, actual = validate_market(
            values
        )

        best_metrics = model_results[best_model]

        base_key = (
            normalize_value(metadata["COUNTRY_ISO3"], "COUNTRY_ISO3"),
            normalize_value(metadata["MARKET_ID"], "MARKET_ID"),
            normalize_value(metadata["COMMODITY_NAME"], "COMMODITY_NAME"),
            normalize_value(metadata["UNIT_CODE"], "UNIT_CODE")
        )

        classification = classifications.get(
            base_key,
            "UNKNOWN"
        )

        results.append({

            "COMMODITY_NAME": metadata["COMMODITY_NAME"],
            "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
            "MARKET_ID": metadata["MARKET_ID"],
            "MARKET_NAME": metadata["MARKET_NAME"],
            "UNIT_CODE": metadata["UNIT_CODE"],
            "PRICE_TYPE": metadata["PRICE_TYPE"],

            "INITIAL_TRAIN_MONTHS": 18,
            "MAX_TRAIN_MONTHS": 30,

            "VALIDATION_WINDOWS": len(FOLDS),

            "OBSERVATIONS_VALIDATED": len(actual),

            "NAIVE_RMSE": model_results["NAIVE"]["RMSE"],
            "NAIVE_MAE": model_results["NAIVE"]["MAE"],
            "NAIVE_MAPE": model_results["NAIVE"]["MAPE"],

            "SEASONAL_NAIVE_RMSE": (
                model_results["SEASONAL_NAIVE"]["RMSE"]
            ),

            "SEASONAL_NAIVE_MAE": (
                model_results["SEASONAL_NAIVE"]["MAE"]
            ),

            "SEASONAL_NAIVE_MAPE": (
                model_results["SEASONAL_NAIVE"]["MAPE"]
            ),

            "LINEAR_TREND_RMSE": (
                model_results["LINEAR_TREND"]["RMSE"]
            ),

            "LINEAR_TREND_MAE": (
                model_results["LINEAR_TREND"]["MAE"]
            ),

            "LINEAR_TREND_MAPE": (
                model_results["LINEAR_TREND"]["MAPE"]
            ),

            "BEST_VALIDATION_MODEL": best_model,

            "BEST_VALIDATION_RMSE": (
                best_metrics["RMSE"]
            ),

            "BEST_VALIDATION_MAE": (
                best_metrics["MAE"]
            ),

            "BEST_VALIDATION_MAPE": (
                best_metrics["MAPE"]
            ),

            "SERIES_CLASSIFICATION": classification

        })

    if not results:
        raise ValueError(
            "No market candidates were successfully validated. "
            "Check the matching monthly observation counts."
        )

    # ========================================================
    # STEP 5: SORT AND EXPORT RESULTS
    # ========================================================

    results.sort(
        key=lambda row: (
            row["COMMODITY_NAME"],
            row["BEST_VALIDATION_RMSE"]
        )
    )

    with OUTPUT_FILE.open(
        "w",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=list(results[0].keys())
        )

        writer.writeheader()
        writer.writerows(results)

    # ========================================================
    # STEP 6: DISPLAY SUMMARY
    # ========================================================

    print("\nROLLING VALIDATION SUMMARY")
    print("-" * 65)

    print("Candidates received:", len(candidates))

    print("Successfully validated:", len(results))

    print("Incomplete candidates:", incomplete)

    print("Validation windows:", len(FOLDS))

    print("Forecast horizon:", HORIZON, "months")

    print(
        "Validation predictions per series:",
        len(FOLDS) * HORIZON
    )

    # Display top five markets per commodity.
    print("\nTOP 5 MARKETS PER COMMODITY")
    print("-" * 65)

    commodities = sorted({
        row["COMMODITY_NAME"]
        for row in results
    })

    for commodity in commodities:

        rows = [
            row for row in results
            if row["COMMODITY_NAME"] == commodity
        ]

        rows.sort(
            key=lambda row: row["BEST_VALIDATION_RMSE"]
        )

        print(f"\n{commodity}")

        for index, row in enumerate(rows[:5], start=1):

            print(
                f"{index}. {row['COUNTRY_ISO3']} | "
                f"{row['MARKET_NAME']} | "
                f"Model: {row['BEST_VALIDATION_MODEL']} | "
                f"RMSE: {row['BEST_VALIDATION_RMSE']} | "
                f"MAPE: {row['BEST_VALIDATION_MAPE']}% | "
                f"Classification: "
                f"{row['SERIES_CLASSIFICATION']}"
            )

    print("\nOUTPUT FILE:")
    print(OUTPUT_FILE)

    print("\nROLLING-WINDOW VALIDATION COMPLETED")


# ============================================================
# ENTRY POINT
# ============================================================

if __name__ == "__main__":
    main()
