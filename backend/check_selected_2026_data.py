
import csv
from pathlib import Path
from collections import defaultdict

ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    ROOT / "data" / "processed"
    / "final_forecasting_selected_series_monthly_2023_2026.csv"
)

SELECTED_MARKETS = [
    ("PHL", "Leyte", "egg"),
    ("COL", "Manizales", "maize"),
    ("JOR", "Amman", "oil"),
    ("JOR", "Madaba", "rice"),
    ("GIN", "Dibida", "sugar"),
]


def clean(value):
    return str(value or "").strip()


def main():

    if not DATA_FILE.exists():
        raise FileNotFoundError(DATA_FILE)

    grouped = defaultdict(list)

    with DATA_FILE.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        reader = csv.DictReader(file)

        for row in reader:

            country = clean(row.get("countryiso3")).upper()
            market = clean(row.get("market")).lower()
            commodity = clean(row.get("commodity")).lower()

            series_id = clean(row.get("series_id"))

            for target_country, target_market, target_commodity in SELECTED_MARKETS:

                if (
                    country == target_country
                    and target_market.lower() in market
                    and target_commodity in commodity
                ):
                    grouped[
                        (
                            target_country,
                            target_market,
                            target_commodity,
                            series_id
                        )
                    ].append(row)

    print("\n2026 SELECTED MARKET DATA VERIFICATION")
    print("=" * 65)

    for country, market, commodity in SELECTED_MARKETS:

        matches = [
            (key, rows)
            for key, rows in grouped.items()
            if (
                key[0] == country
                and key[1] == market
                and key[2] == commodity
            )
        ]

        print(f"\n{market} | {country} | {commodity}")

        if not matches:
            print("NO EXACT MARKET MATCH FOUND")
            continue

        for key, rows in matches:

            observed = [
                row for row in rows
                if (
                    clean(row.get("record_status")).upper()
                    == "OBSERVED"
                    and clean(row.get("usd_price")) != ""
                )
            ]

            months_2026 = sorted({
                clean(row.get("observation_month"))
                for row in observed
                if clean(row.get("observation_month")).startswith("2026-")
            })

            missing_2026 = sorted({
                clean(row.get("observation_month"))
                for row in rows
                if (
                    clean(row.get("observation_month")).startswith("2026-")
                    and clean(row.get("record_status")).upper()
                    == "MISSING_MONTH"
                )
            })

            print("Series ID:", key[3])
            print("Total records:", len(rows))
            print("Valid observed records:", len(observed))
            print("2026 observed months:", months_2026)
            print("2026 missing months:", missing_2026)

            if months_2026:
                print("Latest observed month:", months_2026[-1])
            else:
                print("Latest observed month: No 2026 observations")

    print("\n2026 DATA VERIFICATION COMPLETED")


if __name__ == "__main__":
    main()
