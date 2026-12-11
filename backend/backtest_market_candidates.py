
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

CANDIDATE_FILE = (
    ROOT / "data" / "processed"
    / "top_market_series_by_commodity.csv"
)

OUTPUT_FILE = (
    ROOT / "data" / "processed"
    / "market_series_backtest_results.csv"
)

KEY_COLUMNS = [
    "COUNTRY_ISO3",
    "MARKET_ID",
    "COMMODITY_ID",
    "UNIT_CODE",
    "PRICE_TYPE"
]

EXPECTED_MONTHS = [
    f"{year}-{month:02d}"
    for year in range(2023, 2026)
    for month in range(1, 13)
]

TRAIN_SIZE = 30
TEST_SIZE = 6


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def get_key(row):
    return tuple(
        (row.get(column) or "").strip()
        for column in KEY_COLUMNS
    )


def calculate_metrics(actual, predicted):

    errors = [
        a - p for a, p in zip(actual, predicted)
    ]

    mae = sum(
        abs(error) for error in errors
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
        (x - x_mean) ** 2 for x in x_values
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
        for x in range(len(train), len(train) + horizon)
    ]


# ============================================================
# MAIN BACKTEST
# ============================================================

def main():

    for path in (MONTHLY_FILE, CANDIDATE_FILE):

        if not path.exists():
            raise FileNotFoundError(
                f"File not found: {path}"
            )

    # --------------------------------------------------------
    # STEP 1: LOAD TOP MARKET CANDIDATES
    # --------------------------------------------------------

    candidates = {}

    with CANDIDATE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        for row in reader:
            candidates[get_key(row)] = row

    print("\nMARKET SERIES BACKTEST")
    print("=" * 60)

    print("Candidate market series:", len(candidates))

    # --------------------------------------------------------
    # STEP 2: LOAD MONTHLY PRICE OBSERVATIONS
    # --------------------------------------------------------

    market_prices = defaultdict(dict)
    duplicate_keys = set()

    with MONTHLY_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        for row in reader:

            key = get_key(row)

            if key not in candidates:
                continue

            month = row["MONTH"].strip()

            if month not in EXPECTED_MONTHS:
                continue

            price = float(row["MONTHLY_MEAN_USD"])

            if not math.isfinite(price) or price <= 0:
                continue

            if month in market_prices[key]:
                duplicate_keys.add(key)
            else:
                market_prices[key][month] = price

    # --------------------------------------------------------
    # STEP 3: EVALUATE FORECASTING METHODS
    # --------------------------------------------------------

    results = []

    skipped = 0

    for key, metadata in candidates.items():

        if key in duplicate_keys:
            skipped += 1
            continue

        observations = market_prices[key]

        # Require all 36 months.
        if any(
            month not in observations
            for month in EXPECTED_MONTHS
        ):
            skipped += 1
            continue

        values = [
            observations[month]
            for month in EXPECTED_MONTHS
        ]

        train = values[:TRAIN_SIZE]
        actual = values[TRAIN_SIZE:]

        # Model 1: Naive forecast.
        naive_forecast = [
            train[-1]
        ] * TEST_SIZE

        # Model 2: Seasonal naive.
        seasonal_forecast = [
            values[index - 12]
            for index in range(
                TRAIN_SIZE,
                TRAIN_SIZE + TEST_SIZE
            )
        ]

        # Model 3: Linear trend.
        trend_forecast = linear_trend_forecast(
            train,
            TEST_SIZE
        )

        # Calculate evaluation metrics.
        naive = calculate_metrics(
            actual,
            naive_forecast
        )

        seasonal = calculate_metrics(
            actual,
            seasonal_forecast
        )

        trend = calculate_metrics(
            actual,
            trend_forecast
        )

        model_metrics = {
            "NAIVE": naive,
            "SEASONAL_NAIVE": seasonal,
            "LINEAR_TREND": trend
        }

        best_model = min(
            model_metrics,
            key=lambda model: model_metrics[model]["RMSE"]
        )

        best_metrics = model_metrics[best_model]

        results.append({

            "COMMODITY_NAME": metadata["COMMODITY_NAME"],
            "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
            "MARKET_ID": metadata["MARKET_ID"],
            "MARKET_NAME": metadata["MARKET_NAME"],
            "UNIT_CODE": metadata["UNIT_CODE"],
            "PRICE_TYPE": metadata["PRICE_TYPE"],

            "TRAIN_MONTHS": TRAIN_SIZE,
            "TEST_MONTHS": TEST_SIZE,

            "NAIVE_MAE": naive["MAE"],
            "NAIVE_RMSE": naive["RMSE"],
            "NAIVE_MAPE": naive["MAPE"],

            "SEASONAL_NAIVE_MAE": seasonal["MAE"],
            "SEASONAL_NAIVE_RMSE": seasonal["RMSE"],
            "SEASONAL_NAIVE_MAPE": seasonal["MAPE"],

            "LINEAR_TREND_MAE": trend["MAE"],
            "LINEAR_TREND_RMSE": trend["RMSE"],
            "LINEAR_TREND_MAPE": trend["MAPE"],

            "BEST_BASELINE_MODEL": best_model,
            "BEST_RMSE": best_metrics["RMSE"],
            "BEST_MAE": best_metrics["MAE"],
            "BEST_MAPE": best_metrics["MAPE"]

        })

    # --------------------------------------------------------
    # STEP 4: RANK RESULTS
    # --------------------------------------------------------

    if not results:
        raise ValueError(
            "No complete market series available for backtesting."
        )

    results.sort(
        key=lambda row: (
            row["COMMODITY_NAME"],
            row["BEST_RMSE"]
        )
    )

    # --------------------------------------------------------
    # STEP 5: EXPORT RESULTS
    # --------------------------------------------------------

    with OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=list(results[0].keys())
        )

        writer.writeheader()
        writer.writerows(results)

    # --------------------------------------------------------
    # STEP 6: DISPLAY SUMMARY
    # --------------------------------------------------------

    print("\nBACKTEST SUMMARY")
    print("-" * 60)

    print("Candidates received:", len(candidates))
    print("Series successfully evaluated:", len(results))
    print("Series skipped:", skipped)

    print("\nBEST MARKET CANDIDATES BY COMMODITY")
    print("-" * 60)

    grouped = defaultdict(list)

    for row in results:
        grouped[row["COMMODITY_NAME"]].append(row)

    for commodity in sorted(grouped):

        rows = sorted(
            grouped[commodity],
            key=lambda row: row["BEST_RMSE"]
        )

        print(f"\n{commodity}")

        for index, row in enumerate(rows[:5], start=1):

            print(
                f"{index}. {row['COUNTRY_ISO3']} | "
                f"{row['MARKET_NAME']} | "
                f"Model: {row['BEST_BASELINE_MODEL']} | "
                f"RMSE: {row['BEST_RMSE']} | "
                f"MAPE: {row['BEST_MAPE']}%"
            )

    print("\nBACKTEST RESULTS FILE:")
    print(OUTPUT_FILE)

    print("\nMARKET SERIES BACKTEST COMPLETED")


if __name__ == "__main__":
    main()
