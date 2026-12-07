
# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Target Commodity Historical Coverage Analysis
# ============================================================

from pathlib import Path
import pandas as pd

# 1. Locate combined historical dataset
PROJECT_ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    PROJECT_ROOT
    / "data"
    / "processed"
    / "wfp_food_prices_2023_2025_combined.csv"
)

TARGET_COUNTRIES = ["RWA", "KEN", "TZA"]

# 2. Read relevant columns
required_columns = [
    "countryiso3",
    "date",
    "market_id",
    "commodity",
    "unit",
    "currency",
    "priceflag",
    "pricetype",
    "price",
    "usdprice"
]

target_data = []

for chunk in pd.read_csv(
    DATA_FILE,
    usecols=required_columns,
    chunksize=100000,
    low_memory=False
):

    filtered = chunk[
        chunk["countryiso3"].isin(TARGET_COUNTRIES)
    ].copy()

    if not filtered.empty:
        target_data.append(filtered)

df = pd.concat(target_data, ignore_index=True)

# 3. Prepare dates
df["date"] = pd.to_datetime(
    df["date"],
    format="%Y-%m-%d",
    errors="coerce"
)

df["month"] = df["date"].dt.to_period("M")

print("\n========== TARGET COMMODITY ANALYSIS ==========")

print("Total target-country records:", len(df))

# 4. Identify maize, rice and wheat labels
pattern = r"maize|rice|wheat"

selected = df[
    df["commodity"].str.contains(
        pattern,
        case=False,
        na=False
    )
].copy()

# 5. Country-level commodity coverage
summary = (
    selected
    .groupby(
        [
            "countryiso3",
            "commodity",
            "unit",
            "currency",
            "priceflag",
            "pricetype"
        ]
    )
    .agg(
        records=("date", "size"),
        months=("month", "nunique"),
        markets=("market_id", "nunique"),
        first_date=("date", "min"),
        last_date=("date", "max")
    )
    .reset_index()
)

# 6. Display country results
for country in TARGET_COUNTRIES:

    print("\n" + "=" * 60)
    print("COUNTRY:", country)
    print("=" * 60)

    country_summary = summary[
        summary["countryiso3"] == country
    ]

    for commodity in ["maize", "rice", "wheat"]:

        matches = country_summary[
            country_summary["commodity"].str.contains(
                commodity,
                case=False,
                na=False
            )
        ]

        print(f"\n{commodity.upper()} SERIES")
        print("Number of commodity combinations:", len(matches))

        if matches.empty:
            print("No matching records found.")
            continue

        print(
            matches.sort_values(
                ["months", "records"],
                ascending=False
            ).head(15).to_string(index=False)
        )

# 7. Examine individual market coverage
market_summary = (
    selected
    .groupby(
        [
            "countryiso3",
            "market_id",
            "commodity",
            "unit",
            "currency",
            "priceflag",
            "pricetype"
        ]
    )
    .agg(
        records=("date", "size"),
        months=("month", "nunique"),
        first_date=("date", "min"),
        last_date=("date", "max")
    )
    .reset_index()
)

print("\n========== BEST MARKET SERIES ==========")

for country in TARGET_COUNTRIES:

    print("\nCOUNTRY:", country)

    country_markets = market_summary[
        market_summary["countryiso3"] == country
    ]

    print(
        country_markets.sort_values(
            ["months", "records"],
            ascending=False
        ).head(15).to_string(index=False)
    )

print("\nTARGET COMMODITY ANALYSIS COMPLETED!")
