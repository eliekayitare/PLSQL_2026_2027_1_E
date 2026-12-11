
import csv
from pathlib import Path
from collections import defaultdict

ROOT = Path(__file__).resolve().parents[1]

SOURCE_FILE = ROOT / "data" / "processed" / "usd_series_coverage.csv"
OUTPUT_FILE = ROOT / "data" / "processed" / "usd_commodity_candidate_ranking.csv"


def main():
    if not SOURCE_FILE.exists():
        raise FileNotFoundError(SOURCE_FILE)

    commodities = defaultdict(lambda: {
        "name": "",
        "eligible_series": 0,
        "complete_series": 0,
        "countries": set(),
        "total_months": 0
    })

    with SOURCE_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        for row in reader:
            if row["FORECAST_CANDIDATE"] != "YES":
                continue

            commodity_id = row["COMMODITY_ID"]
            item = commodities[commodity_id]

            item["name"] = row["COMMODITY_NAME"]
            item["eligible_series"] += 1
            item["total_months"] += int(row["OBSERVED_MONTHS"])

            item["countries"].add(row["COUNTRY_ISO3"])

            if int(row["OBSERVED_MONTHS"]) == 36:
                item["complete_series"] += 1

    results = []

    for commodity_id, item in commodities.items():
        results.append({
            "COMMODITY_ID": commodity_id,
            "COMMODITY_NAME": item["name"],
            "ELIGIBLE_SERIES": item["eligible_series"],
            "COMPLETE_36_MONTH_SERIES": item["complete_series"],
            "COUNTRIES_COVERED": len(item["countries"]),
            "AVERAGE_OBSERVED_MONTHS": round(
                item["total_months"] / item["eligible_series"], 2
            )
        })

    results.sort(
        key=lambda x: (
            -x["ELIGIBLE_SERIES"],
            -x["COUNTRIES_COVERED"],
            -x["COMPLETE_36_MONTH_SERIES"]
        )
    )

    fields = list(results[0].keys()) if results else []

    with OUTPUT_FILE.open(
        "w", encoding="utf-8-sig", newline=""
    ) as file:

        writer = csv.DictWriter(file, fieldnames=fields)
        writer.writeheader()
        writer.writerows(results)

    print("\nCOMMODITY FORECASTING CANDIDATE RANKING")
    print("=" * 65)

    print("Total eligible commodities:", len(results))

    print("\nTOP 20 COMMODITIES")
    print("-" * 65)

    for index, item in enumerate(results[:20], start=1):
        print(
            f"{index}. {item['COMMODITY_NAME']} | "
            f"Eligible series: {item['ELIGIBLE_SERIES']} | "
            f"Countries: {item['COUNTRIES_COVERED']} | "
            f"Complete series: {item['COMPLETE_36_MONTH_SERIES']}"
        )

    print("\nRanking saved to:")
    print(OUTPUT_FILE)

    print("\nCOMMODITY RANKING COMPLETED")


if __name__ == "__main__":
    main()
