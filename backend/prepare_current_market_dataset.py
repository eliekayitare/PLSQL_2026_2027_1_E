
import csv
import math
from pathlib import Path
from collections import defaultdict

# ============================================================
# PROJECT PATHS
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

DATA_DIR = ROOT / "data" / "processed"

SOURCE_FILE = (
    DATA_DIR /
    "final_forecasting_selected_series_monthly_2023_2026.csv"
)

CURRENT_OUTPUT = (
    DATA_DIR / "current_market_observations_2026.csv"
)

SUMMARY_OUTPUT = (
    DATA_DIR / "current_market_coverage_summary_2026.csv"
)

EXPECTED_2026_MONTHS = [
    f"2026-{month:02d}"
    for month in range(1, 12)
]


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def read_source():

    if not SOURCE_FILE.exists():
        raise FileNotFoundError(SOURCE_FILE)

    with SOURCE_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        required_columns = [
            "series_id",
            "countryiso3",
            "market_id",
            "market",
            "commodity_id",
            "commodity",
            "observation_month",
            "usd_price",
            "record_status"
        ]

        missing = [
            column
            for column in required_columns
            if column not in (reader.fieldnames or [])
        ]

        if missing:
            raise ValueError(
                f"Missing source columns: {missing}"
            )

        return list(reader)


def write_csv(path, rows):

    if not rows:
        raise ValueError(
            f"No records available for {path.name}"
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


# ============================================================
# MAIN PROCESS
# ============================================================

def main():

    print("\nCURRENT MARKET DATA PREPARATION")
    print("=" * 70)

    # --------------------------------------------------------
    # STEP 1: READ SOURCE DATA
    # --------------------------------------------------------

    rows = read_source()

    print("Source records:", len(rows))

    grouped = defaultdict(list)

    for row in rows:

        series_id = (
            row.get("series_id") or ""
        ).strip()

        if not series_id:
            raise ValueError(
                "A source record has no series ID."
            )

        grouped[series_id].append(row)

    print("Market series:", len(grouped))

    # --------------------------------------------------------
    # STEP 2: EXTRACT VALID 2026 OBSERVATIONS
    # --------------------------------------------------------

    current_records = []

    summary_records = []

    total_missing = 0
    total_invalid = 0

    for series_id, series_rows in sorted(grouped.items()):

        first = series_rows[0]

        observed_2026 = []

        observed_months = set()

        missing_2026 = []

        seen_months = set()

        full_history_observed = 0

        for row in series_rows:

            status = (
                row.get("record_status") or ""
            ).strip().upper()

            month = (
                row.get("observation_month") or ""
            ).strip()

            if status == "OBSERVED":

                full_history_observed += 1

            if not month.startswith("2026-"):
                continue

            if status == "MISSING_MONTH":

                missing_2026.append(month)
                continue

            if status != "OBSERVED":
                continue

            # Check the date format.
            if len(month) != 7:
                total_invalid += 1
                continue

            try:

                year, month_number = map(
                    int, month.split("-")
                )

                if (
                    year != 2026
                    or month_number < 1
                    or month_number > 12
                ):
                    raise ValueError("Invalid month.")

                price = float(
                    row.get("usd_price") or ""
                )

                if not math.isfinite(price) or price <= 0:
                    raise ValueError("Invalid USD price.")

            except (ValueError, TypeError):

                total_invalid += 1
                continue

            if month in seen_months:

                raise ValueError(
                    f"Duplicate monthly record: "
                    f"{series_id}, {month}"
                )

            seen_months.add(month)
            observed_months.add(month)

            observed_2026.append(row)

        total_missing += len(missing_2026)

        # ----------------------------------------------------
        # STEP 3: PREPARE CURRENT DATASET
        # ----------------------------------------------------

        for row in observed_2026:

            current_records.append({

                "SERIES_ID": series_id,

                "COUNTRY_ISO3": row["countryiso3"],

                "MARKET_ID": row["market_id"],

                "MARKET_NAME": row["market"],

                "COMMODITY_ID": row["commodity_id"],

                "COMMODITY_NAME": row["commodity"],

                "PRIORITY_GROUP": row["priority_group"],

                "OBSERVATION_MONTH": row["observation_month"],

                "LOCAL_PRICE": row["local_price"],

                "USD_PRICE": row["usd_price"],

                "CURRENCY_CODE": row["currency"],

                "UNIT": row["unit"],

                "PRICE_FLAG": row["priceflag"],

                "PRICE_TYPE": row["pricetype"],

                "RECORD_STATUS": row["record_status"],

                "SOURCE_YEAR": row["source_year"]

            })

        # ----------------------------------------------------
        # STEP 4: CALCULATE COVERAGE
        # ----------------------------------------------------

        months_observed = sorted(observed_months)

        missing_months = [
            month
            for month in EXPECTED_2026_MONTHS
            if month not in observed_months
        ]

        latest_month = (
            months_observed[-1]
            if months_observed else "NONE"
        )

        if months_observed:

            data_status = "AVAILABLE"

        else:

            data_status = "NO_VALID_2026_DATA"

        summary_records.append({

            "SERIES_ID": series_id,

            "COUNTRY_ISO3": first["countryiso3"],

            "MARKET_NAME": first["market"],

            "COMMODITY_NAME": first["commodity"],

            "UNIT": first["unit"],

            "PRICE_TYPE": first["pricetype"],

            "TOTAL_HISTORICAL_OBSERVATIONS": (
                full_history_observed
            ),

            "VALID_2026_MONTHS": len(months_observed),

            "OBSERVED_2026_MONTHS": (
                ", ".join(months_observed)
            ),

            "MISSING_2026_MONTHS": (
                ", ".join(missing_months)
            ),

            "MISSING_MONTH_RECORDS": len(missing_2026),

            "LATEST_OBSERVED_MONTH": latest_month,

            "DATA_STATUS": data_status

        })

    # --------------------------------------------------------
    # STEP 5: SORT DATA
    # --------------------------------------------------------

    current_records.sort(
        key=lambda row: (
            row["COUNTRY_ISO3"],
            row["COMMODITY_NAME"],
            row["MARKET_NAME"],
            row["OBSERVATION_MONTH"]
        )
    )

    summary_records.sort(
        key=lambda row: (
            row["COUNTRY_ISO3"],
            row["COMMODITY_NAME"],
            row["MARKET_NAME"]
        )
    )

    if not current_records:
        raise ValueError(
            "No valid 2026 market observations found."
        )

    # --------------------------------------------------------
    # STEP 6: SAVE OUTPUT FILES
    # --------------------------------------------------------

    write_csv(
        CURRENT_OUTPUT,
        current_records
    )

    write_csv(
        SUMMARY_OUTPUT,
        summary_records
    )

    # --------------------------------------------------------
    # STEP 7: DISPLAY RESULTS
    # --------------------------------------------------------

    print("\nCURRENT MARKET COVERAGE")
    print("-" * 70)

    for row in summary_records:

        print(
            row["COUNTRY_ISO3"],
            "|",
            row["COMMODITY_NAME"],
            "|",
            row["MARKET_NAME"],
            "| Months:",
            row["VALID_2026_MONTHS"],
            "| Latest:",
            row["LATEST_OBSERVED_MONTH"]
        )

    print("\nFINAL SUMMARY")
    print("-" * 70)

    print("Historical market series:", len(grouped))

    print("Valid 2026 observations:", len(current_records))

    print("Missing-month source records:", total_missing)

    print("Invalid records skipped:", total_invalid)

    print("\nOUTPUT FILES")

    print(CURRENT_OUTPUT)
    print(SUMMARY_OUTPUT)

    print("\nCURRENT MARKET DATA PREPARATION COMPLETED")


if __name__ == "__main__":
    main()
