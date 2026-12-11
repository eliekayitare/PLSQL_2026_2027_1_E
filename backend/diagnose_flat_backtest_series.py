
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

OUTPUT_FILE = (
    ROOT / "data" / "processed"
    / "backtest_flat_series_diagnostics.csv"
)

# These columns exist in BOTH CSV files.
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

TRAIN_SIZE = 30
TEST_SIZE = 6
TOLERANCE = 0.000001


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def clean_row(row):

    return {
        str(key).strip().upper(): (
            value.strip() if isinstance(value, str)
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


def parse_month(value):

    value = (value or "").strip()

    from datetime import datetime

    formats = [
        "%Y-%m",
        "%Y-%m-%d",
        "%d-%b-%y",
        "%d-%b-%Y"
    ]

    for fmt in formats:

        try:
            return datetime.strptime(
                value, fmt
            ).strftime("%Y-%m")

        except ValueError:
            continue

    return None


def safe_float(value, default=0.0):

    try:
        number = float(value)

        if math.isfinite(number):
            return number

    except (ValueError, TypeError):
        pass

    return default


def population_std(values):

    if not values:
        return 0.0

    mean = sum(values) / len(values)

    variance = sum(
        (value - mean) ** 2
        for value in values
    ) / len(values)

    return math.sqrt(variance)


# ============================================================
# MAIN DIAGNOSTIC
# ============================================================

def main():

    # --------------------------------------------------------
    # STEP 1: CHECK FILES
    # --------------------------------------------------------

    for path in (MONTHLY_FILE, BACKTEST_FILE):

        if not path.exists():
            raise FileNotFoundError(
                f"Required file not found: {path}"
            )

    print("\nBACKTEST FLAT-SERIES DIAGNOSTIC")
    print("=" * 60)

    # --------------------------------------------------------
    # STEP 2: LOAD BACKTEST CANDIDATES
    # --------------------------------------------------------

    candidate_metadata = {}

    candidate_rows = 0

    with BACKTEST_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        if not reader.fieldnames:
            raise ValueError(
                "Backtest CSV has no header."
            )

        headers = {
            name.strip().upper()
            for name in reader.fieldnames
        }

        required_columns = (
            set(KEY_COLUMNS)
            | {
                "MARKET_NAME",
                "NAIVE_RMSE",
                "BEST_BASELINE_MODEL"
            }
        )

        missing = required_columns - headers

        if missing:
            raise ValueError(
                "Backtest CSV is missing columns: "
                + ", ".join(sorted(missing))
            )

        for original_row in reader:

            candidate_rows += 1

            row = clean_row(original_row)

            key = get_key(row)

            if not any(key):
                continue

            if key not in candidate_metadata:
                candidate_metadata[key] = row

    if not candidate_metadata:
        raise ValueError(
            "No valid backtest candidates found."
        )

    print("\nCANDIDATE INFORMATION")
    print("-" * 60)

    print("Total backtest rows:", candidate_rows)

    print(
        "Unique candidate series:",
        len(candidate_metadata)
    )

    print(
        "Duplicate candidate keys:",
        candidate_rows - len(candidate_metadata)
    )

    # --------------------------------------------------------
    # STEP 3: LOAD MONTHLY PRICE OBSERVATIONS
    # --------------------------------------------------------

    monthly_data = defaultdict(
        lambda: defaultdict(list)
    )

    matched_rows = 0
    unmatched_rows = 0
    invalid_months = 0
    invalid_prices = 0

    print("\nReading monthly observations...")

    with MONTHLY_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        if not reader.fieldnames:
            raise ValueError(
                "Monthly price CSV has no header."
            )

        headers = {
            name.strip().upper()
            for name in reader.fieldnames
        }

        required_columns = (
            set(KEY_COLUMNS)
            | {
                "MONTH",
                "MONTHLY_MEAN_USD"
            }
        )

        missing = required_columns - headers

        if missing:
            raise ValueError(
                "Monthly CSV is missing columns: "
                + ", ".join(sorted(missing))
            )

        for original_row in reader:

            row = clean_row(original_row)

            key = get_key(row)

            if key not in candidate_metadata:
                unmatched_rows += 1
                continue

            month = parse_month(
                row.get("MONTH")
            )

            if (
                month is None
                or month not in EXPECTED_MONTHS
            ):
                invalid_months += 1
                continue

            price = safe_float(
                row.get("MONTHLY_MEAN_USD"),
                default=float("nan")
            )

            if not math.isfinite(price) or price <= 0:
                invalid_prices += 1
                continue

            monthly_data[key][month].append(price)

            matched_rows += 1

    # --------------------------------------------------------
    # STEP 4: DIAGNOSE EACH MARKET SERIES
    # --------------------------------------------------------

    results = []

    incomplete_count = 0

    for key, metadata in candidate_metadata.items():

        observations = monthly_data[key]

        observed_months = sorted(
            observations.keys()
        )

        missing_months = [
            month
            for month in EXPECTED_MONTHS
            if month not in observations
        ]

        # Aggregate any repeated month rows.
        monthly_prices = {}

        duplicate_months = 0
        duplicate_extra_rows = 0

        for month, prices in observations.items():

            if len(prices) > 1:

                duplicate_months += 1

                duplicate_extra_rows += (
                    len(prices) - 1
                )

            monthly_prices[month] = (
                sum(prices) / len(prices)
            )

        complete = (
            len(observed_months) == 36
            and not missing_months
        )

        values = [
            monthly_prices[month]
            for month in EXPECTED_MONTHS
            if month in monthly_prices
        ]

        unique_full = len({
            round(value, 6)
            for value in values
        })

        # Default values for incomplete series.
        unique_train = ""
        unique_test = ""

        train_std = ""
        test_std = ""
        full_std = ""

        train_cv = ""
        test_cv = ""

        price_changes = ""

        last_training_price = ""

        test_constant = ""
        test_matches_training = ""
        full_constant = ""

        classification = "INCOMPLETE_DATA"

        if complete:

            train = values[:TRAIN_SIZE]
            test = values[TRAIN_SIZE:]

            # Distinct prices.
            unique_train = len({
                round(value, 6)
                for value in train
            })

            unique_test = len({
                round(value, 6)
                for value in test
            })

            # Price variability.
            train_std_value = population_std(train)
            test_std_value = population_std(test)
            full_std_value = population_std(values)

            train_mean = sum(train) / len(train)
            test_mean = sum(test) / len(test)

            train_cv = (
                round(
                    train_std_value / train_mean * 100,
                    4
                )
                if train_mean > 0 else 0
            )

            test_cv = (
                round(
                    test_std_value / test_mean * 100,
                    4
                )
                if test_mean > 0 else 0
            )

            train_std = round(train_std_value, 6)
            test_std = round(test_std_value, 6)
            full_std = round(full_std_value, 6)

            # Count actual monthly price changes.
            price_changes = sum(
                1
                for previous, current in zip(
                    values,
                    values[1:]
                )
                if abs(current - previous) > TOLERANCE
            )

            last_training_price = train[-1]

            is_test_constant = (
                unique_test == 1
            )

            matches_training = all(
                abs(value - last_training_price)
                <= TOLERANCE
                for value in test
            )

            is_full_constant = (
                unique_full == 1
            )

            test_constant = (
                "YES" if is_test_constant else "NO"
            )

            test_matches_training = (
                "YES" if matches_training else "NO"
            )

            full_constant = (
                "YES" if is_full_constant else "NO"
            )

            # Classify the series.
            if is_full_constant:

                classification = "CONSTANT_36_MONTHS"

            elif (
                is_test_constant
                and matches_training
            ):

                classification = "TEST_FLAT_AT_TRAIN_LEVEL"

            elif is_test_constant:

                classification = "TEST_FLAT_AT_NEW_LEVEL"

            elif unique_full <= 3:

                classification = "VERY_LOW_PRICE_VARIATION"

            else:

                classification = "VARIABLE"

        else:

            incomplete_count += 1

        # ----------------------------------------------------
        # STORE DIAGNOSTIC RESULT
        # ----------------------------------------------------

        results.append({

            "COMMODITY_NAME": metadata["COMMODITY_NAME"],
            "COUNTRY_ISO3": metadata["COUNTRY_ISO3"],
            "MARKET_ID": metadata["MARKET_ID"],
            "MARKET_NAME": metadata["MARKET_NAME"],
            "UNIT_CODE": metadata["UNIT_CODE"],

            "NAIVE_RMSE": metadata["NAIVE_RMSE"],

            "BEST_BASELINE_MODEL": metadata[
                "BEST_BASELINE_MODEL"
            ],

            "OBSERVED_MONTHS": len(observed_months),

            "MISSING_MONTH_COUNT": len(missing_months),

            "MISSING_MONTHS": ", ".join(
                missing_months
            ),

            "DUPLICATE_MONTH_COUNT": duplicate_months,

            "DUPLICATE_EXTRA_ROWS": duplicate_extra_rows,

            "UNIQUE_PRICES_36_MONTHS": unique_full,

            "UNIQUE_TRAIN_PRICES": unique_train,

            "UNIQUE_TEST_PRICES": unique_test,

            "MONTHLY_PRICE_CHANGES": price_changes,

            "TRAIN_STDDEV": train_std,

            "TEST_STDDEV": test_std,

            "FULL_STDDEV": full_std,

            "TRAIN_CV_PERCENT": train_cv,

            "TEST_CV_PERCENT": test_cv,

            "LAST_TRAINING_PRICE": last_training_price,

            "TEST_CONSTANT": test_constant,

            "TEST_MATCHES_LAST_TRAINING_PRICE": (
                test_matches_training
            ),

            "FULL_SERIES_CONSTANT": full_constant,

            "SERIES_CLASSIFICATION": classification

        })

    # --------------------------------------------------------
    # STEP 5: EXPORT DIAGNOSTIC CSV
    # --------------------------------------------------------

    if not results:
        raise ValueError(
            "No diagnostic results were generated."
        )

    results.sort(
        key=lambda row: (
            row["COMMODITY_NAME"],
            row["SERIES_CLASSIFICATION"],
            row["COUNTRY_ISO3"],
            row["MARKET_NAME"]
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

    # --------------------------------------------------------
    # STEP 6: GENERATE SUMMARY
    # --------------------------------------------------------

    complete_results = [
        row for row in results
        if row["SERIES_CLASSIFICATION"] != "INCOMPLETE_DATA"
    ]

    full_flat = [
        row for row in complete_results
        if row["FULL_SERIES_CONSTANT"] == "YES"
    ]

    flat_test = [
        row for row in complete_results
        if row["TEST_MATCHES_LAST_TRAINING_PRICE"] == "YES"
    ]

    variable = [
        row for row in complete_results
        if row["SERIES_CLASSIFICATION"] == "VARIABLE"
    ]

    very_low = [
        row for row in complete_results
        if row["SERIES_CLASSIFICATION"]
        == "VERY_LOW_PRICE_VARIATION"
    ]

    print("\nDIAGNOSTIC SUMMARY")
    print("=" * 60)

    print("Backtest rows:", candidate_rows)

    print(
        "Unique candidate series:",
        len(candidate_metadata)
    )

    print(
        "Matching monthly observations:",
        matched_rows
    )

    print(
        "Unmatched monthly observations:",
        unmatched_rows
    )

    print(
        "Complete 36-month series:",
        len(complete_results)
    )

    print(
        "Incomplete series:",
        incomplete_count
    )

    print(
        "Constant across 36 months:",
        len(full_flat)
    )

    print(
        "Test prices match last training price:",
        len(flat_test)
    )

    print(
        "Very low price variation:",
        len(very_low)
    )

    print(
        "Variable series:",
        len(variable)
    )

    print("Invalid months:", invalid_months)

    print("Invalid prices:", invalid_prices)

    # --------------------------------------------------------
    # STEP 7: RESULTS BY COMMODITY
    # --------------------------------------------------------

    print("\nRESULTS BY COMMODITY")
    print("-" * 60)

    commodities = sorted({
        row["COMMODITY_NAME"]
        for row in results
    })

    for commodity in commodities:

        rows = [
            row for row in results
            if row["COMMODITY_NAME"] == commodity
        ]

        complete_count = sum(
            row["SERIES_CLASSIFICATION"]
            != "INCOMPLETE_DATA"
            for row in rows
        )

        constant_count = sum(
            row["FULL_SERIES_CONSTANT"] == "YES"
            for row in rows
        )

        flat_test_count = sum(
            row["TEST_MATCHES_LAST_TRAINING_PRICE"] == "YES"
            for row in rows
        )

        print(
            f"{commodity}: "
            f"{len(rows)} candidates | "
            f"{complete_count} complete | "
            f"{constant_count} constant | "
            f"{flat_test_count} flat test periods"
        )

    # --------------------------------------------------------
    # STEP 8: ZERO-ERROR INVESTIGATION
    # --------------------------------------------------------

    print("\nZERO-ERROR NAIVE FORECAST CANDIDATES")
    print("-" * 60)

    zero_error = [
        row for row in complete_results
        if safe_float(row["NAIVE_RMSE"]) <= TOLERANCE
    ]

    if not zero_error:
        print("No zero-error candidates found.")

    for row in zero_error[:15]:

        print(
            f"{row['COMMODITY_NAME']} | "
            f"{row['COUNTRY_ISO3']} | "
            f"{row['MARKET_NAME']} | "
            f"Unique prices: "
            f"{row['UNIQUE_PRICES_36_MONTHS']} | "
            f"Classification: "
            f"{row['SERIES_CLASSIFICATION']}"
        )

    # --------------------------------------------------------
    # STEP 9: OUTPUT
    # --------------------------------------------------------

    print("\nDIAGNOSTIC OUTPUT FILE:")
    print(OUTPUT_FILE)

    print("\nFLAT-SERIES DIAGNOSTIC COMPLETED")


# ============================================================
# ENTRY POINT
# ============================================================

if __name__ == "__main__":
    main()
