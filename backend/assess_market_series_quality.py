
import csv
import math
from pathlib import Path
from collections import defaultdict, Counter
from datetime import datetime

# ============================================================
# PROJECT PATHS
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    ROOT / "data" / "processed"
    / "forecasting_dataset_usd.csv"
)

CANDIDATE_FILE = (
    ROOT / "data" / "processed"
    / "selected_commodity_series_candidates.csv"
)

OUTPUT_FILE = (
    ROOT / "data" / "processed"
    / "market_series_quality_assessment.csv"
)

MONTHLY_FILE = (
    ROOT / "data" / "processed"
    / "market_series_monthly_prices.csv"
)

COMMODITIES = {
    "Eggs",
    "Oil (vegetable)",
    "Sugar",
    "Maize (white)",
    "Rice (imported)"
}

EXPECTED_MONTHS = [
    f"{year}-{month:02d}"
    for year in range(2023, 2026)
    for month in range(1, 13)
]

KEY_COLUMNS = [
    "COUNTRY_ISO3",
    "MARKET_ID",
    "COMMODITY_ID",
    "UNIT_CODE",
    "PRICE_TYPE"
]


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def series_key(row):
    return tuple(
        (row.get(column) or "").strip()
        for column in KEY_COLUMNS
    )


def parse_date(value):
    value = (value or "").strip()

    formats = (
        "%d-%b-%y",
        "%Y-%m-%d",
        "%d-%b-%Y"
    )

    for fmt in formats:
        try:
            return datetime.strptime(value, fmt)
        except ValueError:
            continue

    return None


def standard_deviation(values):

    if not values:
        return 0.0

    average = sum(values) / len(values)

    variance = sum(
        (value - average) ** 2
        for value in values
    ) / len(values)

    return math.sqrt(variance)


def safe_float(value):

    try:
        result = float(value)

        if math.isfinite(result) and result > 0:
            return result

    except (ValueError, TypeError):
        pass

    return None


# ============================================================
# MAIN ANALYSIS
# ============================================================

def main():

    # Verify source files.
    for path in (DATA_FILE, CANDIDATE_FILE):

        if not path.exists():
            raise FileNotFoundError(
                f"Required file not found: {path}"
            )

    # --------------------------------------------------------
    # STEP 1: LOAD ALL ELIGIBLE SERIES
    # --------------------------------------------------------

    selected = {}
    commodity_counts = Counter()

    with CANDIDATE_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        required_columns = (
            set(KEY_COLUMNS)
            | {
                "COMMODITY_NAME",
                "FORECAST_CANDIDATE",
                "MARKET_NAME"
            }
        )

        if not reader.fieldnames or not required_columns.issubset(
            reader.fieldnames
        ):
            raise ValueError(
                "Candidate CSV does not contain all required columns."
            )

        for row in reader:

            commodity = (
                row["COMMODITY_NAME"] or ""
            ).strip()

            if commodity not in COMMODITIES:
                continue

            if row["FORECAST_CANDIDATE"] != "YES":
                continue

            key = series_key(row)

            if key not in selected:
                selected[key] = row
                commodity_counts[commodity] += 1

    if not selected:
        raise ValueError(
            "No eligible market series found."
        )

    print("\nMARKET SERIES QUALITY ASSESSMENT")
    print("=" * 60)

    print("Eligible series loaded:", len(selected))

    print("\nELIGIBLE SERIES BY COMMODITY")

    for commodity in sorted(COMMODITIES):
        print(
            f"{commodity}: "
            f"{commodity_counts[commodity]}"
        )

    # --------------------------------------------------------
    # STEP 2: READ USD PRICE OBSERVATIONS
    # --------------------------------------------------------

    monthly_data = defaultdict(
        lambda: defaultdict(list)
    )

    invalid_dates = 0
    invalid_prices = 0
    matching_records = 0

    print("\nReading USD observations...")

    with DATA_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        required_columns = (
            set(KEY_COLUMNS)
            | {
                "OBSERVATION_DATE",
                "USD_PRICE"
            }
        )

        if not reader.fieldnames or not required_columns.issubset(
            reader.fieldnames
        ):
            raise ValueError(
                "Forecasting dataset is missing required columns."
            )

        for row in reader:

            key = series_key(row)

            if key not in selected:
                continue

            matching_records += 1

            observation_date = parse_date(
                row.get("OBSERVATION_DATE")
            )

            if observation_date is None:
                invalid_dates += 1
                continue

            month = observation_date.strftime("%Y-%m")

            if month not in EXPECTED_MONTHS:
                continue

            price = safe_float(
                row.get("USD_PRICE")
            )

            if price is None:
                invalid_prices += 1
                continue

            monthly_data[key][month].append(price)

    # --------------------------------------------------------
    # STEP 3: CALCULATE MARKET SERIES QUALITY
    # --------------------------------------------------------

    assessment_results = []
    monthly_results = []

    for key in sorted(selected):

        metadata = selected[key]

        observations = monthly_data[key]

        observed_months = sorted(observations.keys())

        missing_months = [
            month
            for month in EXPECTED_MONTHS
            if month not in observations
        ]

        duplicate_months = [
            month
            for month, values in observations.items()
            if len(values) > 1
        ]

        duplicate_observations = sum(
            len(values) - 1
            for values in observations.values()
            if len(values) > 1
        )

        monthly_means = []

        # Calculate monthly statistics.
        for month in observed_months:

            prices = observations[month]

            mean_price = sum(prices) / len(prices)

            monthly_means.append(mean_price)

            monthly_results.append({

                "COUNTRY_ISO3": key[0],
                "MARKET_ID": key[1],
                "MARKET_NAME": metadata["MARKET_NAME"],
                "COMMODITY_ID": key[2],
                "COMMODITY_NAME": metadata["COMMODITY_NAME"],
                "UNIT_CODE": key[3],
                "PRICE_TYPE": key[4],

                "MONTH": month,
                "OBSERVATIONS": len(prices),

                "MONTHLY_MEAN_USD": round(
                    mean_price, 6
                ),

                "MIN_USD_PRICE": min(prices),
                "MAX_USD_PRICE": max(prices)
            })

        # Calculate average price and variability.
        average = (
            sum(monthly_means) / len(monthly_means)
            if monthly_means else 0
        )

        price_std = standard_deviation(
            monthly_means
        )

        price_cv = (
            price_std / average * 100
            if average > 0 else 0
        )

        # Calculate consecutive monthly price changes.
        percentage_changes = []

        for previous, current in zip(
            observed_months,
            observed_months[1:]
        ):

            previous_date = datetime.strptime(
                previous, "%Y-%m"
            )

            current_date = datetime.strptime(
                current, "%Y-%m"
            )

            month_difference = (
                (current_date.year - previous_date.year) * 12
                + current_date.month
                - previous_date.month
            )

            # Skip non-consecutive months.
            if month_difference != 1:
                continue

            old_prices = observations[previous]
            new_prices = observations[current]

            old_mean = sum(old_prices) / len(old_prices)
            new_mean = sum(new_prices) / len(new_prices)

            if old_mean > 0:

                change = (
                    (new_mean - old_mean) / old_mean
                ) * 100

                percentage_changes.append(change)

        change_std = standard_deviation(
            percentage_changes
        )

        max_change = (
            max(abs(value) for value in percentage_changes)
            if percentage_changes else 0
        )

        # Determine quality status.
        quality_status = (
            "PASS"
            if (
                len(observed_months) == 36
                and not missing_months
                and not duplicate_months
                and len(percentage_changes) == 35
            )
            else "REVIEW"
        )

        assessment_results.append({

            "COUNTRY_ISO3": key[0],
            "MARKET_ID": key[1],
            "MARKET_NAME": metadata["MARKET_NAME"],
            "COMMODITY_ID": key[2],
            "COMMODITY_NAME": metadata["COMMODITY_NAME"],
            "UNIT_CODE": key[3],
            "PRICE_TYPE": key[4],

            "TOTAL_OBSERVATIONS": sum(
                len(values)
                for values in observations.values()
            ),

            "OBSERVED_MONTHS": len(observed_months),

            "MISSING_MONTH_COUNT": len(missing_months),

            "MISSING_MONTHS": ", ".join(
                missing_months
            ),

            "DUPLICATE_MONTH_COUNT": len(duplicate_months),

            "DUPLICATE_OBSERVATIONS": duplicate_observations,

            "AVERAGE_MONTHLY_USD": round(
                average, 6
            ),

            "PRICE_CV_PERCENT": round(
                price_cv, 4
            ),

            "MONTHLY_CHANGE_COUNT": len(
                percentage_changes
            ),

            "CHANGE_STDDEV_PERCENT": round(
                change_std, 4
            ),

            "MAX_ABSOLUTE_MONTHLY_CHANGE_PERCENT": round(
                max_change, 4
            ),

            "QUALITY_STATUS": quality_status
        })

    if not assessment_results:
        raise ValueError(
            "No market series could be assessed."
        )

    # --------------------------------------------------------
    # STEP 4: SAVE QUALITY ASSESSMENT CSV
    # --------------------------------------------------------

    with OUTPUT_FILE.open(
        "w",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=list(assessment_results[0].keys())
        )

        writer.writeheader()
        writer.writerows(assessment_results)

    # --------------------------------------------------------
    # STEP 5: SAVE MONTHLY PRICE CSV
    # --------------------------------------------------------

    monthly_fields = [
        "COUNTRY_ISO3",
        "MARKET_ID",
        "MARKET_NAME",
        "COMMODITY_ID",
        "COMMODITY_NAME",
        "UNIT_CODE",
        "PRICE_TYPE",
        "MONTH",
        "OBSERVATIONS",
        "MONTHLY_MEAN_USD",
        "MIN_USD_PRICE",
        "MAX_USD_PRICE"
    ]

    with MONTHLY_FILE.open(
        "w",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=monthly_fields
        )

        writer.writeheader()
        writer.writerows(monthly_results)

    # --------------------------------------------------------
    # STEP 6: GENERATE SUMMARY
    # --------------------------------------------------------

    passing = sum(
        1 for row in assessment_results
        if row["QUALITY_STATUS"] == "PASS"
    )

    review = (
        len(assessment_results) - passing
    )

    print("\n" + "=" * 60)
    print("FINAL QUALITY ASSESSMENT SUMMARY")
    print("=" * 60)

    print("Eligible market series:", len(selected))

    print("Assessed market series:", len(assessment_results))

    print("Matching source observations:", matching_records)

    print("Monthly observations exported:", len(monthly_results))

    print("Series passing checks:", passing)

    print("Series requiring review:", review)

    print("Invalid dates:", invalid_dates)

    print("Invalid USD prices:", invalid_prices)

    # Summary for each commodity.
    print("\nRESULTS BY COMMODITY")
    print("-" * 60)

    for commodity in sorted(COMMODITIES):

        rows = [
            row for row in assessment_results
            if row["COMMODITY_NAME"] == commodity
        ]

        passes = sum(
            1 for row in rows
            if row["QUALITY_STATUS"] == "PASS"
        )

        print(
            f"{commodity}: "
            f"{len(rows)} assessed, "
            f"{passes} passed, "
            f"{len(rows) - passes} require review"
        )

    # Show 10 lowest-CV complete series.
    ranking = [
        row for row in assessment_results
        if (
            row["QUALITY_STATUS"] == "PASS"
            and row["OBSERVED_MONTHS"] == 36
        )
    ]

    ranking.sort(
        key=lambda row: float(row["PRICE_CV_PERCENT"])
    )

    print("\n10 LOWEST-VARIABILITY COMPLETE SERIES")
    print("-" * 60)

    for index, row in enumerate(ranking[:10], start=1):

        print(
            f"{index}. {row['COMMODITY_NAME']} | "
            f"{row['COUNTRY_ISO3']} | "
            f"{row['MARKET_NAME']} | "
            f"CV: {row['PRICE_CV_PERCENT']}%"
        )

    print("\nQUALITY ASSESSMENT FILE:")
    print(OUTPUT_FILE)

    print("\nMONTHLY PRICE FILE:")
    print(MONTHLY_FILE)

    print("\nMARKET SERIES QUALITY ASSESSMENT COMPLETED")


# ============================================================
# ENTRY POINT
# ============================================================

if __name__ == "__main__":
    main()
