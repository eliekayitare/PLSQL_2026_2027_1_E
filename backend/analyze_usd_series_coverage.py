
import csv
from pathlib import Path
from collections import defaultdict, Counter
from datetime import datetime

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = ROOT / "data" / "processed" / "forecasting_dataset_usd.csv"
OUTPUT_FILE = ROOT / "data" / "processed" / "usd_series_coverage.csv"

START_MONTH = "2023-01"
END_MONTH = "2025-12"
EXPECTED_MONTHS = 36


def parse_date(value):
    value = (value or "").strip()

    for fmt in ("%d-%b-%y", "%Y-%m-%d"):
        try:
            return datetime.strptime(value, fmt).date()
        except ValueError:
            continue

    return None


def main():
    if not SOURCE_FILE.exists():
        raise FileNotFoundError(SOURCE_FILE)

    series = defaultdict(lambda: {
        "metadata": None,
        "months": Counter(),
        "total": 0,
        "sum_price": 0.0,
        "min_price": None,
        "max_price": None
    })

    total_records = 0
    invalid_dates = 0

    print("ANALYZING USD COMMODITY SERIES...")

    with SOURCE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        required = {
            "COUNTRY_ISO3",
            "MARKET_ID",
            "MARKET_NAME",
            "COMMODITY_ID",
            "COMMODITY_NAME",
            "UNIT_CODE",
            "PRICE_TYPE",
            "OBSERVATION_DATE",
            "USD_PRICE"
        }

        if not reader.fieldnames or not required.issubset(reader.fieldnames):
            raise ValueError("Required CSV columns are missing.")

        for row in reader:
            total_records += 1

            obs_date = parse_date(row["OBSERVATION_DATE"])

            if obs_date is None:
                invalid_dates += 1
                continue

            month = obs_date.strftime("%Y-%m")

            if not START_MONTH <= month <= END_MONTH:
                continue

            key = (
                row["COUNTRY_ISO3"].strip(),
                row["MARKET_ID"].strip(),
                row["COMMODITY_ID"].strip(),
                row["UNIT_CODE"].strip(),
                row["PRICE_TYPE"].strip()
            )

            item = series[key]

            if item["metadata"] is None:
                item["metadata"] = row

            item["months"][month] += 1

            price = float(row["USD_PRICE"])

            item["total"] += 1
            item["sum_price"] += price

            if item["min_price"] is None or price < item["min_price"]:
                item["min_price"] = price

            if item["max_price"] is None or price > item["max_price"]:
                item["max_price"] = price

    results = []

    for key, item in series.items():
        metadata = item["metadata"]
        months = sorted(item["months"])

        observed = len(months)
        duplicates = sum(
            1 for count in item["months"].values() if count > 1
        )

        candidate = observed >= 30 and duplicates == 0

        results.append({
            "COUNTRY_ISO3": key[0],
            "MARKET_ID": key[1],
            "MARKET_NAME": metadata["MARKET_NAME"],
            "COMMODITY_ID": key[2],
            "COMMODITY_NAME": metadata["COMMODITY_NAME"],
            "UNIT_CODE": key[3],
            "PRICE_TYPE": key[4],
            "TOTAL_OBSERVATIONS": item["total"],
            "OBSERVED_MONTHS": observed,
            "MISSING_MONTHS": EXPECTED_MONTHS - observed,
            "DUPLICATE_MONTHS": duplicates,
            "FIRST_MONTH": months[0] if months else "",
            "LAST_MONTH": months[-1] if months else "",
            "MEAN_USD_PRICE": round(
                item["sum_price"] / item["total"], 6
            ),
            "MIN_USD_PRICE": item["min_price"],
            "MAX_USD_PRICE": item["max_price"],
            "FORECAST_CANDIDATE": "YES" if candidate else "NO"
        })

    results.sort(
        key=lambda x: (
            -x["OBSERVED_MONTHS"],
            x["COUNTRY_ISO3"],
            x["COMMODITY_NAME"]
        )
    )

    fields = list(results[0].keys()) if results else []

    with OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(file, fieldnames=fields)
        writer.writeheader()
        writer.writerows(results)

    complete = sum(
        1 for item in results
        if item["OBSERVED_MONTHS"] == 36
        and item["DUPLICATE_MONTHS"] == 0
    )

    candidates = sum(
        1 for item in results
        if item["FORECAST_CANDIDATE"] == "YES"
    )

    duplicate_series = sum(
        1 for item in results
        if item["DUPLICATE_MONTHS"] > 0
    )

    countries = Counter(
        item["COUNTRY_ISO3"] for item in results
    )

    print("\nUSD SERIES COVERAGE RESULTS")
    print("=" * 50)

    print("Total USD observations:", total_records)
    print("Invalid dates:", invalid_dates)
    print("Total market-commodity series:", len(results))
    print("Complete 36-month series:", complete)
    print("Series with at least 30 months:", candidates)
    print("Series containing duplicate months:", duplicate_series)

    print("\nTOP 10 COUNTRIES BY SERIES COUNT")
    for country, count in countries.most_common(10):
        print(country, ":", count)

    print("\nTOP 15 FORECASTING CANDIDATES")

    selected = [
        item for item in results
        if item["FORECAST_CANDIDATE"] == "YES"
    ][:15]

    for item in selected:
        print(
            item["COUNTRY_ISO3"],
            "|",
            item["COMMODITY_NAME"],
            "|",
            item["MARKET_NAME"],
            "| Months:",
            item["OBSERVED_MONTHS"]
        )

    print("\nCoverage file saved to:")
    print(OUTPUT_FILE)

    print("\nSERIES COVERAGE ANALYSIS COMPLETED")


if __name__ == "__main__":
    main()
