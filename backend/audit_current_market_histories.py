
import csv
import math
from pathlib import Path
from collections import defaultdict, Counter

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = (
    ROOT / "data" / "processed"
    / "final_forecasting_selected_series_monthly_2023_2026.csv"
)

OUTPUT_FILE = (
    ROOT / "data" / "processed"
    / "current_market_history_audit.csv"
)


def main():

    if not SOURCE_FILE.exists():
        raise FileNotFoundError(SOURCE_FILE)

    series_data = defaultdict(list)
    invalid_prices = 0
    duplicate_months = 0

    with SOURCE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        required = {
            "series_id",
            "countryiso3",
            "market",
            "commodity",
            "observation_month",
            "usd_price",
            "record_status",
            "unit",
            "currency",
            "pricetype"
        }

        missing = required - set(reader.fieldnames or [])

        if missing:
            raise ValueError(
                f"Missing required columns: {sorted(missing)}"
            )

        for row in reader:

            series_id = row["series_id"].strip()

            series_data[series_id].append(row)

    results = []

    print("\nCURRENT MARKET HISTORICAL AUDIT")
    print("=" * 70)

    for series_id, rows in sorted(series_data.items()):

        first = rows[0]

        observed = []
        missing = []
        invalid = []

        seen_months = set()

        yearly_counts = Counter()

        for row in rows:

            month = row["observation_month"].strip()
            status = row["record_status"].strip().upper()

            if month in seen_months:
                duplicate_months += 1
                continue

            seen_months.add(month)

            if status == "MISSING_MONTH":
                missing.append(month)
                continue

            if status != "OBSERVED":
                continue

            try:
                price = float(row["usd_price"])

                if not math.isfinite(price) or price <= 0:
                    raise ValueError()

            except (ValueError, TypeError):
                invalid.append(month)
                invalid_prices += 1
                continue

            observed.append((month, price))

            year = month[:4]
            yearly_counts[year] += 1

        observed.sort(key=lambda item: item[0])

        latest_month = (
            observed[-1][0]
            if observed else "NONE"
        )

        latest_price = (
            observed[-1][1]
            if observed else None
        )

        results.append({

            "SERIES_ID": series_id,
            "COUNTRY_ISO3": first["countryiso3"],
            "MARKET_NAME": first["market"],
            "COMMODITY_NAME": first["commodity"],
            "UNIT": first["unit"],
            "CURRENCY": first["currency"],
            "PRICE_TYPE": first["pricetype"],

            "TOTAL_SOURCE_ROWS": len(rows),
            "VALID_OBSERVATIONS": len(observed),

            "OBSERVATIONS_2023": yearly_counts["2023"],
            "OBSERVATIONS_2024": yearly_counts["2024"],
            "OBSERVATIONS_2025": yearly_counts["2025"],
            "OBSERVATIONS_2026": yearly_counts["2026"],

            "MISSING_MONTHS": len(missing),
            "INVALID_PRICES": len(invalid),

            "LATEST_OBSERVED_MONTH": latest_month,
            "LATEST_USD_PRICE": (
                round(latest_price, 6)
                if latest_price is not None else ""
            )

        })

    # Save full audit.
    with OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=list(results[0].keys())
        )

        writer.writeheader()
        writer.writerows(results)

    print("\nSERIES-BY-SERIES RESULTS")
    print("-" * 70)

    for row in results:

        print(
            row["COUNTRY_ISO3"],
            "|",
            row["COMMODITY_NAME"],
            "|",
            row["MARKET_NAME"],
            "| Valid:",
            row["VALID_OBSERVATIONS"],
            "| 2026:",
            row["OBSERVATIONS_2026"],
            "| Latest:",
            row["LATEST_OBSERVED_MONTH"],
            "| Latest USD:",
            row["LATEST_USD_PRICE"]
        )

    print("\nFINAL AUDIT SUMMARY")
    print("-" * 70)

    print("Total series:", len(results))

    print(
        "Total valid observations:",
        sum(row["VALID_OBSERVATIONS"] for row in results)
    )

    print("Duplicate month records:", duplicate_months)

    print("Invalid prices:", invalid_prices)

    print("\nOUTPUT FILE:")
    print(OUTPUT_FILE)

    print("\nCURRENT MARKET HISTORY AUDIT COMPLETED")


if __name__ == "__main__":
    main()
