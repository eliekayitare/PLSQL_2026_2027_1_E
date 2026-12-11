
import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

QUALITY_FILE = (
    ROOT / "data" / "processed"
    / "market_series_quality_assessment.csv"
)

MONTHLY_FILE = (
    ROOT / "data" / "processed"
    / "market_series_monthly_prices.csv"
)

OUTPUT_DIR = ROOT / "data" / "processed"

SELECTED_FILE = (
    OUTPUT_DIR / "final_selected_forecasting_series.csv"
)

SELECTED_MONTHLY_FILE = (
    OUTPUT_DIR / "final_selected_monthly_prices.csv"
)

KEY_COLUMNS = [
    "COUNTRY_ISO3",
    "MARKET_ID",
    "COMMODITY_ID",
    "UNIT_CODE",
    "PRICE_TYPE"
]


def get_key(row):
    return tuple(
        row[column].strip()
        for column in KEY_COLUMNS
    )


def main():

    # Read quality assessment.
    with QUALITY_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)
        quality_rows = list(reader)
        quality_fields = reader.fieldnames

    # Choose the lowest-CV complete series per commodity.
    selected = []

    commodities = sorted({
        row["COMMODITY_NAME"]
        for row in quality_rows
    })

    for commodity in commodities:

        candidates = [
            row for row in quality_rows
            if (
                row["COMMODITY_NAME"] == commodity
                and row["QUALITY_STATUS"] == "PASS"
                and int(row["OBSERVED_MONTHS"]) == 36
                and int(row["MISSING_MONTH_COUNT"]) == 0
                and int(row["DUPLICATE_MONTH_COUNT"]) == 0
            )
        ]

        if not candidates:
            print("No qualifying series:", commodity)
            continue

        candidates.sort(
            key=lambda row: float(row["PRICE_CV_PERCENT"])
        )

        selected.append(candidates[0])

    if not selected:
        raise ValueError("No qualifying forecasting series found.")

    # Save the five selected series.
    with SELECTED_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=quality_fields
        )

        writer.writeheader()
        writer.writerows(selected)

    selected_keys = {
        get_key(row) for row in selected
    }

    # Extract corresponding monthly prices.
    monthly_count = 0

    with MONTHLY_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as source:

        reader = csv.DictReader(source)
        monthly_fields = reader.fieldnames

        with SELECTED_MONTHLY_FILE.open(
            "w", encoding="utf-8-sig", newline=""
        ) as destination:

            writer = csv.DictWriter(
                destination,
                fieldnames=monthly_fields
            )

            writer.writeheader()

            for row in reader:

                if get_key(row) in selected_keys:
                    writer.writerow(row)
                    monthly_count += 1

    print("\nFINAL FORECASTING SERIES SELECTION")
    print("=" * 55)

    for row in selected:

        print(
            row["COMMODITY_NAME"],
            "|",
            row["COUNTRY_ISO3"],
            "|",
            row["MARKET_NAME"],
            "| CV:",
            row["PRICE_CV_PERCENT"],
            "| Months:",
            row["OBSERVED_MONTHS"]
        )

    print("\nSelected series:", len(selected))
    print("Monthly observations exported:", monthly_count)

    print("\nSelected series file:")
    print(SELECTED_FILE)

    print("\nSelected monthly prices file:")
    print(SELECTED_MONTHLY_FILE)

    print("\nFINAL SELECTION COMPLETED")


if __name__ == "__main__":
    main()
