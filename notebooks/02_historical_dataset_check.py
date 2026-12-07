
# =====================================================
# GLOBAL COMMODITY PRICE PREDICTION PROJECT
# Historical Dataset Verification
# =====================================================

from pathlib import Path
import pandas as pd

# Locate project folders
PROJECT_ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = PROJECT_ROOT / "data" / "raw"

# Historical datasets
FILES = {
    2023: RAW_DIR / "wfp_food_prices_2023.csv",
    2024: RAW_DIR / "wfp_food_prices_2024.csv",
    2025: RAW_DIR / "wfp_food_prices_2025.csv"
}

expected_columns = None

for year, file_path in FILES.items():

    print("\n" + "=" * 55)
    print(f"VERIFYING WFP DATASET: {year}")
    print("=" * 55)

    if not file_path.exists():
        print("ERROR: File not found:", file_path)
        continue

    # Read column names only
    columns = pd.read_csv(file_path, nrows=0).columns.tolist()

    print("\nNumber of columns:", len(columns))
    print("Columns:", columns)

    # Compare dataset structures
    if expected_columns is None:
        expected_columns = columns
        print("\nThis is our reference structure.")

    elif columns == expected_columns:
        print("\nSUCCESS: Column structure matches.")

    else:
        print("\nWARNING: Column structure differs.")

        print("Missing columns:",
              set(expected_columns) - set(columns))

        print("Additional columns:",
              set(columns) - set(expected_columns))

    # Read a small sample
    sample = pd.read_csv(file_path, nrows=5)

    print("\nFirst five records:")
    print(sample.head())

    # Count records and countries in chunks
    total_rows = 0
    country_counts = {}

    for chunk in pd.read_csv(
        file_path,
        usecols=["countryiso3"],
        chunksize=100000,
        low_memory=False
    ):

        total_rows += len(chunk)

        counts = chunk["countryiso3"].value_counts()

        for country, count in counts.items():
            country_counts[country] = (
                country_counts.get(country, 0) + count
            )

    print("\nTOTAL RECORDS:", total_rows)
    print("NUMBER OF COUNTRIES:", len(country_counts))

    print("\nTARGET COUNTRY RECORDS:")

    for country in ["RWA", "KEN", "TZA"]:

        print(
            country,
            ":",
            country_counts.get(country, 0)
        )

print("\n" + "=" * 55)
print("HISTORICAL DATASET VERIFICATION COMPLETED")
print("=" * 55)
