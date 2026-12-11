
import csv
from pathlib import Path
from collections import Counter
from datetime import datetime

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = ROOT / "data" / "processed" / "forecasting_dataset.csv"
OUTPUT_FILE = ROOT / "data" / "processed" / "missing_usd_price_records.csv"


def get_year(value):
    value = (value or "").strip().upper()

    for fmt in ("%d-%b-%y", "%Y-%m-%d"):
        try:
            return str(datetime.strptime(value, fmt).year)
        except ValueError:
            pass

    return "UNKNOWN"


def main():
    missing_rows = []

    by_year = Counter()
    by_currency = Counter()
    by_country = Counter()
    by_commodity = Counter()

    with SOURCE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)
        columns = reader.fieldnames

        if not columns or "USD_PRICE" not in columns:
            raise ValueError("USD_PRICE column not found.")

        for row in reader:
            usd_price = (row.get("USD_PRICE") or "").strip()

            if not usd_price:
                missing_rows.append(row)

                by_year[get_year(row.get("OBSERVATION_DATE"))] += 1
                by_currency[row.get("CURRENCY_CODE", "UNKNOWN")] += 1
                by_country[row.get("COUNTRY_ISO3", "UNKNOWN")] += 1
                by_commodity[row.get("COMMODITY_NAME", "UNKNOWN")] += 1

    OUTPUT_FILE.parent.mkdir(parents=True, exist_ok=True)

    with OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(file, fieldnames=columns)
        writer.writeheader()
        writer.writerows(missing_rows)

    print("\nMISSING USD PRICE INVESTIGATION")
    print("=" * 45)

    print("Missing USD records:", len(missing_rows))

    print("\nMISSING RECORDS BY YEAR")
    for key, count in sorted(by_year.items()):
        print(key, ":", count)

    print("\nMISSING RECORDS BY CURRENCY")
    for key, count in by_currency.most_common():
        print(key, ":", count)

    print("\nMISSING RECORDS BY COUNTRY")
    for key, count in by_country.most_common(15):
        print(key, ":", count)

    print("\nTOP 15 AFFECTED COMMODITIES")
    for key, count in by_commodity.most_common(15):
        print(key, ":", count)

    print("\nDetailed records saved to:")
    print(OUTPUT_FILE)

    print("\nINVESTIGATION COMPLETED")


if __name__ == "__main__":
    main()
