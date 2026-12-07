
# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Task: Combine Historical WFP Datasets (2023-2025)
# ============================================================

from pathlib import Path
import pandas as pd

# 1. Locate project directories
PROJECT_ROOT = Path(__file__).resolve().parents[1]

RAW_DIR = PROJECT_ROOT / "data" / "raw"
PROCESSED_DIR = PROJECT_ROOT / "data" / "processed"

PROCESSED_DIR.mkdir(parents=True, exist_ok=True)

# 2. Define original datasets
FILES = {
    2023: RAW_DIR / "wfp_food_prices_2023.csv",
    2024: RAW_DIR / "wfp_food_prices_2024.csv",
    2025: RAW_DIR / "wfp_food_prices_2025.csv"
}

OUTPUT_FILE = (
    PROCESSED_DIR / "wfp_food_prices_2023_2025_combined.csv"
)

# 3. Define tracking variables
expected_columns = None
total_records = 0
country_records = {}
all_countries = set()

overall_earliest = None
overall_latest = None
invalid_dates = 0
year_mismatches = 0

# 4. Process the datasets
print("\n========== HISTORICAL DATA COMBINATION ==========")

for year, file_path in FILES.items():

    print(f"\nProcessing {year}...")

    # Check file existence
    if not file_path.exists():
        raise FileNotFoundError(
            f"Dataset not found: {file_path}"
        )

    # Verify column structure
    columns = pd.read_csv(
        file_path,
        nrows=0
    ).columns.tolist()

    if expected_columns is None:
        expected_columns = columns

    elif columns != expected_columns:
        raise ValueError(
            f"Column structure mismatch in {year}"
        )

    year_records = 0
    year_countries = set()
    year_earliest = None
    year_latest = None

    # Read large datasets in manageable chunks
    for chunk in pd.read_csv(
        file_path,
        chunksize=100000,
        low_memory=False
    ):

        # Check dates without modifying original values
        dates = pd.to_datetime(
            chunk["date"],
            format="%Y-%m-%d",
            errors="coerce"
        )

        invalid_dates += dates.isna().sum()

        mismatches = (
            dates.notna() & (dates.dt.year != year)
        )

        year_mismatches += mismatches.sum()

        # Track date coverage
        valid_dates = dates.dropna()

        if not valid_dates.empty:

            chunk_min = valid_dates.min()
            chunk_max = valid_dates.max()

            year_earliest = (
                chunk_min if year_earliest is None
                else min(year_earliest, chunk_min)
            )

            year_latest = (
                chunk_max if year_latest is None
                else max(year_latest, chunk_max)
            )

            overall_earliest = (
                chunk_min if overall_earliest is None
                else min(overall_earliest, chunk_min)
            )

            overall_latest = (
                chunk_max if overall_latest is None
                else max(overall_latest, chunk_max)
            )

        # Count country records
        counts = chunk["countryiso3"].value_counts()

        for country, count in counts.items():

            country_records[country] = (
                country_records.get(country, 0) + count
            )

        countries = set(
            chunk["countryiso3"].dropna().unique()
        )

        year_countries.update(countries)
        all_countries.update(countries)

        # Track original source year
        chunk["source_year"] = year

        # Append records to combined CSV
        chunk.to_csv(
            OUTPUT_FILE,
            mode="w" if total_records == 0 else "a",
            index=False,
            header=(total_records == 0)
        )

        year_records += len(chunk)
        total_records += len(chunk)

    print("Records:", year_records)
    print("Countries:", len(year_countries))
    print("Earliest date:", year_earliest)
    print("Latest date:", year_latest)

# 5. Final verification
print("\n========== COMBINATION SUMMARY ==========")

print("Total records:", total_records)
print("Total countries:", len(all_countries))

print("\nTarget country records:")

for country in ["RWA", "KEN", "TZA"]:

    print(
        country,
        ":",
        country_records.get(country, 0)
    )

print("\nEarliest date:", overall_earliest)
print("Latest date:", overall_latest)

print("Invalid dates:", invalid_dates)
print("Year mismatches:", year_mismatches)

print("\nCombined dataset saved at:")
print(OUTPUT_FILE)

print("\nHISTORICAL DATA COMBINATION COMPLETED!")
