
import csv
from pathlib import Path
from collections import defaultdict

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = (
    ROOT / "data" / "processed"
    / "market_series_quality_assessment.csv"
)

OUTPUT_FILE = (
    ROOT / "data" / "processed"
    / "top_market_series_by_commodity.csv"
)

COMMODITIES = {
    "Eggs",
    "Oil (vegetable)",
    "Sugar",
    "Maize (white)",
    "Rice (imported)"
}

TOP_N = 10


def main():

    if not SOURCE_FILE.exists():
        raise FileNotFoundError(SOURCE_FILE)

    grouped = defaultdict(list)

    with SOURCE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        required = {
            "COMMODITY_NAME",
            "COUNTRY_ISO3",
            "MARKET_NAME",
            "OBSERVED_MONTHS",
            "MISSING_MONTH_COUNT",
            "DUPLICATE_MONTH_COUNT",
            "AVERAGE_MONTHLY_USD",
            "PRICE_CV_PERCENT",
            "CHANGE_STDDEV_PERCENT",
            "MAX_ABSOLUTE_MONTHLY_CHANGE_PERCENT",
            "QUALITY_STATUS"
        }

        if not reader.fieldnames or not required.issubset(
            reader.fieldnames
        ):
            raise ValueError(
                "Required columns are missing from assessment file."
            )

        output_fields = reader.fieldnames

        for row in reader:

            commodity = row["COMMODITY_NAME"]

            if commodity not in COMMODITIES:
                continue

            if (
                row["QUALITY_STATUS"] == "PASS"
                and int(row["OBSERVED_MONTHS"]) == 36
                and int(row["MISSING_MONTH_COUNT"]) == 0
                and int(row["DUPLICATE_MONTH_COUNT"]) == 0
            ):
                grouped[commodity].append(row)

    results = []

    print("\nCOMPLETE MARKET SERIES RANKING")
    print("=" * 65)

    for commodity in sorted(COMMODITIES):

        rows = grouped[commodity]

        rows.sort(
            key=lambda row: (
                float(row["PRICE_CV_PERCENT"]),
                float(row["CHANGE_STDDEV_PERCENT"]),
                float(
                    row["MAX_ABSOLUTE_MONTHLY_CHANGE_PERCENT"]
                )
            )
        )

        print(f"\nCOMMODITY: {commodity}")
        print("-" * 65)
        print("Complete eligible markets:", len(rows))

        print(f"\nTOP {TOP_N} MARKET CANDIDATES")

        for index, row in enumerate(rows[:TOP_N], start=1):

            print(
                f"{index}. {row['COUNTRY_ISO3']} | "
                f"{row['MARKET_NAME']} | "
                f"CV: {row['PRICE_CV_PERCENT']}% | "
                f"Change variability: "
                f"{row['CHANGE_STDDEV_PERCENT']}% | "
                f"Maximum change: "
                f"{row['MAX_ABSOLUTE_MONTHLY_CHANGE_PERCENT']}%"
            )

        results.extend(rows[:TOP_N])

    if not results:
        raise ValueError("No complete market series found.")

    with OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=output_fields
        )

        writer.writeheader()
        writer.writerows(results)

    print("\n" + "=" * 65)
    print("TOTAL RANKED MARKET SERIES:", len(results))

    print("\nOUTPUT FILE:")
    print(OUTPUT_FILE)

    print("\nCOMPLETE MARKET SERIES RANKING FINISHED")


if __name__ == "__main__":
    main()
