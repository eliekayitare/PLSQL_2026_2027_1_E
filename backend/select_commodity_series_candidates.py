
import csv
from pathlib import Path
from collections import defaultdict

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = ROOT / "data" / "processed" / "usd_series_coverage.csv"

OUTPUT_FILE = (
    ROOT / "data" / "processed"
    / "selected_commodity_series_candidates.csv"
)

SELECTED_COMMODITIES = {
    "Eggs",
    "Oil (vegetable)",
    "Sugar",
    "Maize (white)",
    "Rice (imported)"
}


def main():
    if not SOURCE_FILE.exists():
        raise FileNotFoundError(SOURCE_FILE)

    candidates = defaultdict(list)

    with SOURCE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)
        fields = reader.fieldnames

        for row in reader:
            commodity = row["COMMODITY_NAME"].strip()

            if (
                commodity in SELECTED_COMMODITIES
                and row["FORECAST_CANDIDATE"] == "YES"
            ):
                candidates[commodity].append(row)

    all_results = []

    print("\nSELECTED COMMODITY SERIES ANALYSIS")
    print("=" * 65)

    for commodity in sorted(SELECTED_COMMODITIES):
        rows = candidates[commodity]

        rows.sort(
            key=lambda x: (
                int(x["OBSERVED_MONTHS"]) == 36,
                int(x["OBSERVED_MONTHS"]),
                int(x["TOTAL_OBSERVATIONS"])
            ),
            reverse=True
        )

        complete = sum(
            1 for row in rows
            if int(row["OBSERVED_MONTHS"]) == 36
        )

        print(f"\nCOMMODITY: {commodity}")
        print("-" * 65)
        print("Eligible series:", len(rows))
        print("Complete 36-month series:", complete)

        if not rows:
            print("No eligible series found.")
            continue

        print("\nTOP 3 MARKET SERIES")

        for index, row in enumerate(rows[:3], start=1):
            print(
                f"{index}. {row['COUNTRY_ISO3']} | "
                f"{row['MARKET_NAME']} | "
                f"Unit: {row['UNIT_CODE']} | "
                f"Months: {row['OBSERVED_MONTHS']} | "
                f"Mean USD: {row['MEAN_USD_PRICE']}"
            )

        all_results.extend(rows)

    with OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=fields
        )

        writer.writeheader()
        writer.writerows(all_results)

    print("\n" + "=" * 65)
    print("TOTAL SELECTED MARKET SERIES:", len(all_results))
    print("OUTPUT FILE:")
    print(OUTPUT_FILE)
    print("\nCOMMODITY SERIES SELECTION COMPLETED")


if __name__ == "__main__":
    main()
