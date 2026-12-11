
import csv
import math
from pathlib import Path
from collections import defaultdict, Counter

ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    ROOT / "data" / "processed"
    / "final_forecasting_selected_series_monthly_2023_2026.csv"
)


def main():

    if not DATA_FILE.exists():
        raise FileNotFoundError(DATA_FILE)

    series = defaultdict(list)
    countries = Counter()
    statuses = Counter()

    with DATA_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        for row in reader:

            country = (
                row.get("countryiso3") or ""
            ).strip().upper()

            series_id = (
                row.get("series_id") or ""
            ).strip()

            status = (
                row.get("record_status") or ""
            ).strip().upper()

            countries[country] += 1
            statuses[status] += 1

            series[series_id].append(row)

    print("\nCOMPLETE 2026 DATASET INSPECTION")
    print("=" * 75)

    print("Total market series:", len(series))
    print("Total countries:", len(countries))

    print("\nRECORD STATUS")
    print("-" * 75)

    for status, count in statuses.items():
        print(status, ":", count)

    print("\nCOUNTRIES AVAILABLE")
    print("-" * 75)

    for country, count in countries.most_common():
        print(country, ":", count, "records")

    print("\nALL MARKET SERIES")
    print("=" * 100)

    results = []

    for series_id, rows in series.items():

        first = rows[0]

        observed = [
            row for row in rows
            if (
                (row.get("record_status") or "").strip().upper()
                == "OBSERVED"
                and (row.get("usd_price") or "").strip() != ""
            )
        ]

        observed_2026 = []

        for row in observed:

            month = (
                row.get("observation_month") or ""
            ).strip()

            try:
                price = float(row["usd_price"])
            except (ValueError, TypeError):
                continue

            if (
                month.startswith("2026-")
                and math.isfinite(price)
                and price > 0
            ):
                observed_2026.append((month, price))

        latest_month = (
            max(item[0] for item in observed_2026)
            if observed_2026 else "NONE"
        )

        results.append({

            "SERIES_ID": series_id,
            "COUNTRY": first.get("countryiso3", ""),
            "COMMODITY": first.get("commodity", ""),
            "MARKET": first.get("market", ""),
            "UNIT": first.get("unit", ""),
            "PRICE_TYPE": first.get("pricetype", ""),
            "TOTAL_OBSERVED": len(observed),
            "OBSERVED_2026_MONTHS": len(observed_2026),
            "LATEST_2026": latest_month

        })

    results.sort(
        key=lambda row: (
            row["COMMODITY"],
            row["COUNTRY"],
            row["MARKET"]
        )
    )

    for row in results:

        print(
            row["SERIES_ID"],
            "|",
            row["COUNTRY"],
            "|",
            row["COMMODITY"],
            "|",
            row["MARKET"],
            "| Unit:",
            row["UNIT"],
            "| Type:",
            row["PRICE_TYPE"],
            "| Observed:",
            row["TOTAL_OBSERVED"],
            "| 2026 months:",
            row["OBSERVED_2026_MONTHS"],
            "| Latest:",
            row["LATEST_2026"]
        )

    # Save a reusable inventory.
    output_file = (
        ROOT / "data" / "processed"
        / "complete_market_inventory_2026.csv"
    )

    with output_file.open(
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

    print("\nINVENTORY SAVED TO:")
    print(output_file)

    print("\n2026 DATA INSPECTION COMPLETED")


if __name__ == "__main__":
    main()
