
import csv
from pathlib import Path

# ============================================================
# PROJECT PATHS
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

DATA_DIR = ROOT / "data" / "processed"

VALIDATION_FILE = (
    DATA_DIR / "rolling_window_market_validation.csv"
)

MONTHLY_FILE = (
    DATA_DIR / "market_series_monthly_prices.csv"
)

OUTPUT_SERIES = (
    DATA_DIR / "final_market_selection_2023_2025.csv"
)

OUTPUT_MONTHLY = (
    DATA_DIR / "final_market_monthly_prices_2023_2025.csv"
)

KEY_COLUMNS = [
    "COUNTRY_ISO3",
    "MARKET_ID",
    "COMMODITY_NAME",
    "UNIT_CODE",
    "PRICE_TYPE"
]

EXPECTED_MONTHS = [
    f"{year}-{month:02d}"
    for year in range(2023, 2026)
    for month in range(1, 13)
]


# ============================================================
# FINAL MARKET SELECTION
# ============================================================

SELECTED_MARKETS = [

    {
        "SERIES_ID": "EGGS_PHL_2304",
        "SELECTION_RANK": 1,
        "COMMODITY_NAME": "Eggs",
        "COUNTRY_ISO3": "PHL",
        "MARKET_ID": "2304",
        "MARKET_NAME": "Leyte",
        "UNIT_CODE": "Unit",
        "PRICE_TYPE": "Retail",
        "SELECTION_REASON":
            "14 monthly price changes and non-flat test period."
    },

    {
        "SERIES_ID": "MAIZE_COL_577",
        "SELECTION_RANK": 2,
        "COMMODITY_NAME": "Maize (white)",
        "COUNTRY_ISO3": "COL",
        "MARKET_ID": "577",
        "MARKET_NAME": "Manizales",
        "UNIT_CODE": "KG",
        "PRICE_TYPE": "Wholesale",
        "SELECTION_REASON":
            "Best relative validation accuracy among "
            "shortlisted variable maize markets."
    },

    {
        "SERIES_ID": "OIL_JOR_1023",
        "SELECTION_RANK": 3,
        "COMMODITY_NAME": "Oil (vegetable)",
        "COUNTRY_ISO3": "JOR",
        "MARKET_ID": "1023",
        "MARKET_NAME": "Amman",
        "UNIT_CODE": "1.8 L",
        "PRICE_TYPE": "Retail",
        "SELECTION_REASON":
            "Strong validation accuracy and substantial "
            "monthly price variation."
    },

    {
        "SERIES_ID": "RICE_JOR_1026",
        "SELECTION_RANK": 4,
        "COMMODITY_NAME": "Rice (imported)",
        "COUNTRY_ISO3": "JOR",
        "MARKET_ID": "1026",
        "MARKET_NAME": "Madaba",
        "UNIT_CODE": "KG",
        "PRICE_TYPE": "Retail",
        "SELECTION_REASON":
            "Good relative validation accuracy and "
            "variable monthly prices."
    },

    {
        "SERIES_ID": "SUGAR_GIN_689",
        "SELECTION_RANK": 5,
        "COMMODITY_NAME": "Sugar",
        "COUNTRY_ISO3": "GIN",
        "MARKET_ID": "689",
        "MARKET_NAME": "Dibida (Kankan)",
        "UNIT_CODE": "KG",
        "PRICE_TYPE": "Retail",
        "SELECTION_REASON":
            "Good validation accuracy and greater price "
            "variation than the tied Gueckedou candidate."
    }

]


# ============================================================
# HELPER FUNCTIONS
# ============================================================

def normalize_value(value, column):

    value = str(value or "").strip()

    if column == "MARKET_ID":

        try:
            number = float(value)

            if number.is_integer():
                return str(int(number))

        except ValueError:
            pass

    return " ".join(value.upper().split())


def get_key(row):

    return tuple(
        normalize_value(row.get(column), column)
        for column in KEY_COLUMNS
    )


def read_csv(path):

    with path.open(
        "r",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        return list(csv.DictReader(file))


# ============================================================
# MAIN PROCESS
# ============================================================

def main():

    print("\nFINAL MARKET SELECTION")
    print("=" * 60)

    # --------------------------------------------------------
    # STEP 1: CHECK INPUT FILES
    # --------------------------------------------------------

    for path in (VALIDATION_FILE, MONTHLY_FILE):

        if not path.exists():
            raise FileNotFoundError(path)

    # --------------------------------------------------------
    # STEP 2: LOAD VALIDATION RESULTS
    # --------------------------------------------------------

    validation_rows = read_csv(VALIDATION_FILE)

    validation_by_key = {}

    for row in validation_rows:

        key = get_key(row)

        if key in validation_by_key:
            raise ValueError(
                f"Duplicate validation candidate: {key}"
            )

        validation_by_key[key] = row

    print(
        "Available validation candidates:",
        len(validation_rows)
    )

    # --------------------------------------------------------
    # STEP 3: VERIFY SELECTED MARKETS
    # --------------------------------------------------------

    selected_metadata = []

    selected_keys = {}

    for market in SELECTED_MARKETS:

        key = get_key(market)

        if key not in validation_by_key:

            raise ValueError(
                "Selected market not found in validation CSV: "
                + market["MARKET_NAME"]
            )

        validation = validation_by_key[key]

        if validation["SERIES_CLASSIFICATION"] == (
            "INCOMPLETE_DATA"
        ):
            raise ValueError(
                "Selected series is incomplete: "
                + market["MARKET_NAME"]
            )

        combined = {
            **market,
            **validation
        }

        # Preserve the selection metadata.
        combined["SERIES_ID"] = market["SERIES_ID"]
        combined["SELECTION_RANK"] = market["SELECTION_RANK"]
        combined["SELECTION_REASON"] = market["SELECTION_REASON"]

        selected_metadata.append(combined)

        selected_keys[key] = market

    print(
        "Selected market series:",
        len(selected_metadata)
    )

    # --------------------------------------------------------
    # STEP 4: EXTRACT MONTHLY PRICES
    # --------------------------------------------------------

    monthly_rows = read_csv(MONTHLY_FILE)

    extracted = {
        key: {}
        for key in selected_keys
    }

    for row in monthly_rows:

        key = get_key(row)

        if key not in selected_keys:
            continue

        month = row["MONTH"].strip()

        if month not in EXPECTED_MONTHS:
            continue

        if month in extracted[key]:

            raise ValueError(
                f"Duplicate monthly record: "
                f"{selected_keys[key]['MARKET_NAME']} "
                f"{month}"
            )

        try:
            price = float(row["MONTHLY_MEAN_USD"])

            if price <= 0:
                raise ValueError("Non-positive monthly price.")

        except (ValueError, TypeError) as error:

            raise ValueError(
                f"Invalid price for {month}: {error}"
            )

        extracted[key][month] = row

    # --------------------------------------------------------
    # STEP 5: VERIFY ALL 180 OBSERVATIONS
    # --------------------------------------------------------

    final_monthly_rows = []

    for key, market in selected_keys.items():

        available = extracted[key]

        missing = [
            month
            for month in EXPECTED_MONTHS
            if month not in available
        ]

        if missing:

            raise ValueError(
                f"{market['MARKET_NAME']} is missing "
                f"{len(missing)} months: {missing}"
            )

        for month in EXPECTED_MONTHS:

            row = dict(available[month])

            row["SERIES_ID"] = market["SERIES_ID"]

            row["SELECTION_RANK"] = market["SELECTION_RANK"]

            final_monthly_rows.append(row)

    # --------------------------------------------------------
    # STEP 6: SAVE FINAL SELECTED SERIES
    # --------------------------------------------------------

    series_fields = [
        "SERIES_ID",
        "SELECTION_RANK",
        "SELECTION_REASON"
    ] + [
        column for column in validation_rows[0].keys()
        if column not in (
            "SERIES_ID",
            "SELECTION_RANK",
            "SELECTION_REASON"
        )
    ]

    with OUTPUT_SERIES.open(
        "w",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=series_fields
        )

        writer.writeheader()

        for row in selected_metadata:
            writer.writerow(row)

    # --------------------------------------------------------
    # STEP 7: SAVE FINAL MONTHLY PRICES
    # --------------------------------------------------------

    monthly_fields = [
        "SERIES_ID",
        "SELECTION_RANK"
    ] + [
        column for column in final_monthly_rows[0].keys()
        if column not in ("SERIES_ID", "SELECTION_RANK")
    ]

    with OUTPUT_MONTHLY.open(
        "w",
        encoding="utf-8-sig",
        newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=monthly_fields
        )

        writer.writeheader()
        writer.writerows(final_monthly_rows)

    # --------------------------------------------------------
    # STEP 8: DISPLAY SUMMARY
    # --------------------------------------------------------

    print("\nSELECTED MARKETS")
    print("-" * 60)

    for row in selected_metadata:

        print(
            row["COMMODITY_NAME"],
            "|",
            row["COUNTRY_ISO3"],
            "|",
            row["MARKET_NAME"],
            "| MAPE:",
            row["BEST_VALIDATION_MAPE"],
            "%"
        )

    print("\nFINAL DATASET SUMMARY")
    print("-" * 60)

    print("Selected commodities:", len(selected_metadata))

    print("Months per commodity:", len(EXPECTED_MONTHS))

    print("Monthly records:", len(final_monthly_rows))

    print(
        "Expected total:",
        len(SELECTED_MARKETS) * 36
    )

    print("\nOUTPUT FILES")
    print(OUTPUT_SERIES)
    print(OUTPUT_MONTHLY)

    print("\nFINAL MARKET SELECTION COMPLETED")


if __name__ == "__main__":
    main()
