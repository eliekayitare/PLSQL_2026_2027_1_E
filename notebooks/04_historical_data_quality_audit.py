
# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Historical Data Quality Audit
# ============================================================

from pathlib import Path
from collections import Counter
import pandas as pd

# 1. Locate the combined dataset
PROJECT_ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    PROJECT_ROOT
    / "data"
    / "processed"
    / "wfp_food_prices_2023_2025_combined.csv"
)

# 2. Initialize audit variables
total_records = 0

missing_counts = Counter()
year_records = Counter()
year_countries = {2023: set(), 2024: set(), 2025: set()}

country_records = {
    "RWA": Counter(),
    "KEN": Counter(),
    "TZA": Counter()
}

commodity_counts = {
    "RWA": Counter(),
    "KEN": Counter(),
    "TZA": Counter()
}

currency_counts = Counter()
unit_counts = Counter()
monthly_counts = Counter()

invalid_dates = 0
year_mismatches = 0
invalid_prices = 0
non_positive_prices = 0
missing_usd_prices = 0

earliest_date = None
latest_date = None

# 3. Check dataset existence
if not DATA_FILE.exists():
    raise FileNotFoundError(DATA_FILE)

print("\n========== HISTORICAL DATA QUALITY AUDIT ==========")

# 4. Read data in chunks
for chunk in pd.read_csv(
    DATA_FILE,
    chunksize=100000,
    low_memory=False
):

    total_records += len(chunk)

    # Missing values
    missing_counts.update(
        chunk.isnull().sum().to_dict()
    )

    # Price validation checks
    prices = pd.to_numeric(
        chunk["price"],
        errors="coerce"
    )

    invalid_prices += (
        chunk["price"].notna() & prices.isna()
    ).sum()

    non_positive_prices += (
        prices.notna() & (prices <= 0)
    ).sum()

    # USD price availability
    usd_prices = pd.to_numeric(
        chunk["usdprice"],
        errors="coerce"
    )

    missing_usd_prices += usd_prices.isna().sum()

    # Date validation
    dates = pd.to_datetime(
        chunk["date"],
        format="%Y-%m-%d",
        errors="coerce"
    )

    invalid_dates += dates.isna().sum()

    mismatches = (
        dates.notna()
        & (dates.dt.year != chunk["source_year"])
    )

    year_mismatches += mismatches.sum()

    valid_dates = dates.dropna()

    if not valid_dates.empty:

        chunk_min = valid_dates.min()
        chunk_max = valid_dates.max()

        earliest_date = (
            chunk_min if earliest_date is None
            else min(earliest_date, chunk_min)
        )

        latest_date = (
            chunk_max if latest_date is None
            else max(latest_date, chunk_max)
        )

        monthly_counts.update(
            valid_dates.dt.to_period("M")
            .astype(str)
            .value_counts()
            .to_dict()
        )

    # Year and country analysis
    for year in [2023, 2024, 2025]:

        year_data = chunk[
            chunk["source_year"] == year
        ]

        year_records[year] += len(year_data)

        year_countries[year].update(
            year_data["countryiso3"].dropna().unique()
        )

        # Target country analysis
        for country in ["RWA", "KEN", "TZA"]:

            country_data = year_data[
                year_data["countryiso3"] == country
            ]

            country_records[country][year] += len(
                country_data
            )

            commodity_counts[country].update(
                country_data["commodity"]
                .dropna()
                .value_counts()
                .to_dict()
            )

    # Currency and unit analysis
    currency_counts.update(
        chunk["currency"].dropna().value_counts().to_dict()
    )

    unit_counts.update(
        chunk["unit"].dropna().value_counts().to_dict()
    )

# 5. Display audit results
print("\n========== DATASET SUMMARY ==========")
print("Total records:", total_records)
print("Earliest date:", earliest_date)
print("Latest date:", latest_date)

print("\n========== MISSING VALUES ==========")

for column, count in missing_counts.items():
    print(f"{column}: {count}")

print("\n========== PRICE VALIDATION ==========")
print("Non-numeric prices:", invalid_prices)
print("Zero or negative prices:", non_positive_prices)
print("Missing or unreadable USD prices:", missing_usd_prices)

print("\n========== DATE VALIDATION ==========")
print("Invalid dates:", invalid_dates)
print("Year mismatches:", year_mismatches)

print("\n========== YEAR COVERAGE ==========")

for year in [2023, 2024, 2025]:

    print(
        year,
        "- Records:", year_records[year],
        "| Countries:", len(year_countries[year])
    )

print("\n========== COUNTRY RECORDS BY YEAR ==========")

for country in ["RWA", "KEN", "TZA"]:

    print("\n", country)

    for year in [2023, 2024, 2025]:

        print(
            year,
            ":",
            country_records[country][year]
        )

print("\n========== TOP COMMODITIES BY COUNTRY ==========")

for country in ["RWA", "KEN", "TZA"]:

    print("\nCOUNTRY:", country)

    for commodity, count in commodity_counts[
        country
    ].most_common(15):

        print(f"{commodity}: {count}")

print("\n========== TOP CURRENCIES ==========")

for currency, count in currency_counts.most_common(15):
    print(currency, ":", count)

print("\n========== MEASUREMENT UNITS ==========")

for unit, count in unit_counts.most_common(15):
    print(unit, ":", count)

print("\n========== MONTHLY DATA COVERAGE ==========")

for month in sorted(monthly_counts):

    print(month, ":", monthly_counts[month])

print("\n========== DATA QUALITY AUDIT COMPLETED ==========")
