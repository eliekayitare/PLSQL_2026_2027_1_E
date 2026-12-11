
import csv
from pathlib import Path
from datetime import datetime
from collections import defaultdict

import matplotlib.pyplot as plt
import matplotlib.dates as mdates

ROOT = Path(__file__).resolve().parents[1]

RANKING_FILE = (
    ROOT / "data" / "processed"
    / "top_market_series_by_commodity.csv"
)

MONTHLY_FILE = (
    ROOT / "data" / "processed"
    / "market_series_monthly_prices.csv"
)

OUTPUT_DIR = (
    ROOT / "reports"
    / "market_series_plots"
)

KEY_COLUMNS = [
    "COUNTRY_ISO3",
    "MARKET_ID",
    "COMMODITY_ID",
    "UNIT_CODE",
    "PRICE_TYPE"
]

COMMODITIES = [
    "Eggs",
    "Oil (vegetable)",
    "Sugar",
    "Maize (white)",
    "Rice (imported)"
]

TOP_N = 3


def get_key(row):
    return tuple(
        (row[column] or "").strip()
        for column in KEY_COLUMNS
    )


def main():

    if not RANKING_FILE.exists():
        raise FileNotFoundError(RANKING_FILE)

    if not MONTHLY_FILE.exists():
        raise FileNotFoundError(MONTHLY_FILE)

    OUTPUT_DIR.mkdir(
        parents=True,
        exist_ok=True
    )

    # Read the ranked market candidates.
    candidates = defaultdict(list)

    with RANKING_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        for row in reader:
            candidates[row["COMMODITY_NAME"]].append(row)

    selected = {}

    for commodity in COMMODITIES:

        rows = candidates[commodity]

        rows.sort(
            key=lambda row: (
                float(row["PRICE_CV_PERCENT"]),
                float(row["CHANGE_STDDEV_PERCENT"]),
                float(
                    row["MAX_ABSOLUTE_MONTHLY_CHANGE_PERCENT"]
                )
            )
        )

        selected[commodity] = rows[:TOP_N]

    # Build keys for all selected markets.
    selected_keys = {}

    for commodity, rows in selected.items():

        for row in rows:
            selected_keys[get_key(row)] = row

    # Load monthly prices.
    monthly_data = defaultdict(list)

    with MONTHLY_FILE.open(
        "r", encoding="utf-8-sig", newline=""
    ) as file:

        reader = csv.DictReader(file)

        for row in reader:

            key = get_key(row)

            if key not in selected_keys:
                continue

            month = datetime.strptime(
                row["MONTH"], "%Y-%m"
            )

            price = float(
                row["MONTHLY_MEAN_USD"]
            )

            monthly_data[key].append(
                (month, price)
            )

    print("\nHISTORICAL PRICE VISUALIZATION")
    print("=" * 55)

    charts_created = 0

    for commodity in COMMODITIES:

        plt.figure(figsize=(12, 6))

        plotted_series = 0

        for row in selected[commodity]:

            key = get_key(row)

            prices = sorted(
                monthly_data[key],
                key=lambda item: item[0]
            )

            if len(prices) != 36:
                print(
                    "Skipping incomplete series:",
                    row["MARKET_NAME"]
                )
                continue

            dates = [
                item[0] for item in prices
            ]

            values = [
                item[1] for item in prices
            ]

            label = (
                f"{row['COUNTRY_ISO3']} - "
                f"{row['MARKET_NAME']}"
            )

            plt.plot(
                dates,
                values,
                marker="o",
                markersize=3,
                linewidth=1.5,
                label=label
            )

            plotted_series += 1

        if plotted_series == 0:
            plt.close()
            continue

        plt.title(
            f"{commodity}: Historical Monthly USD Prices (2023-2025)"
        )

        plt.xlabel("Month")
        plt.ylabel("Average Monthly USD Price")

        plt.gca().xaxis.set_major_locator(
            mdates.MonthLocator(interval=3)
        )

        plt.gca().xaxis.set_major_formatter(
            mdates.DateFormatter("%Y-%m")
        )

        plt.xticks(rotation=45)

        plt.grid(
            True,
            alpha=0.3
        )

        plt.legend(
            loc="best",
            fontsize=9
        )

        plt.tight_layout()

        filename = (
            commodity.lower()
            .replace(" ", "_")
            .replace("(", "")
            .replace(")", "")
            + "_historical_prices.png"
        )

        output_path = OUTPUT_DIR / filename

        plt.savefig(
            output_path,
            dpi=200,
            bbox_inches="tight"
        )

        plt.close()

        charts_created += 1

        print(
            f"{commodity}: {plotted_series} series plotted"
        )

        print(output_path)

    print("\nCharts successfully created:", charts_created)

    print("\nOUTPUT DIRECTORY:")
    print(OUTPUT_DIR)

    print("\nHISTORICAL PRICE VISUALIZATION COMPLETED")


if __name__ == "__main__":
    main()
