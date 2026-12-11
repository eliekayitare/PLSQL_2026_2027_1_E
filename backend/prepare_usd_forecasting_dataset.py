
import csv
from pathlib import Path
from collections import Counter

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = ROOT / "data" / "processed" / "forecasting_dataset.csv"
OUTPUT_FILE = ROOT / "data" / "processed" / "forecasting_dataset_usd.csv"

def main():
    if not SOURCE_FILE.exists():
        raise FileNotFoundError(f"Source file not found: {SOURCE_FILE}")

    total_records = 0
    included_records = 0
    excluded_records = 0
    excluded_markets = Counter()

    with SOURCE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as source, OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as destination:

        reader = csv.DictReader(source)

        if not reader.fieldnames or "USD_PRICE" not in reader.fieldnames:
            raise ValueError("USD_PRICE column is missing.")

        writer = csv.DictWriter(
            destination,
            fieldnames=reader.fieldnames
        )

        writer.writeheader()

        for row in reader:
            total_records += 1

            usd_price = (row.get("USD_PRICE") or "").strip()

            if usd_price:
                writer.writerow(row)
                included_records += 1
            else:
                excluded_records += 1

                market = row.get("MARKET_NAME", "UNKNOWN")
                excluded_markets[market] += 1

    print("\nUSD FORECASTING DATASET PREPARATION")
    print("=" * 45)
    print("Original records:", total_records)
    print("Records retained:", included_records)
    print("Records excluded:", excluded_records)

    print("\nExcluded records by market:")
    for market, count in excluded_markets.items():
        print(f"{market}: {count}")

    print("\nOutput file:")
    print(OUTPUT_FILE)

    print("\nPREPARATION COMPLETED")

if __name__ == "__main__":
    main()
