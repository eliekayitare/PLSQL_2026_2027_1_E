
# =====================================================
# GLOBAL COMMODITY PRICE PREDICTION PROJECT
# Task: Initial Dataset Exploration
# =====================================================

import pandas as pd

# 1. Load the original dataset
file_path = "data/raw/wfp_food_prices_2025.csv"

df = pd.read_csv(file_path, low_memory=False)

# 2. Display dataset dimensions
print("\n========== DATASET DIMENSIONS ==========")
print("Total rows:", df.shape[0])
print("Total columns:", df.shape[1])

# 3. Display column names
print("\n========== COLUMN NAMES ==========")
print(df.columns.tolist())

# 4. Display first five records
print("\n========== FIRST FIVE RECORDS ==========")
print(df.head())

# 5. Check missing values
print("\n========== MISSING VALUES ==========")
print(df.isnull().sum())

# 6. Count countries
print("\n========== COUNTRY ANALYSIS ==========")
print("Number of countries:", df["countryiso3"].nunique())

# 7. Check our target countries
target_countries = ["RWA", "KEN", "TZA"]

print("\n========== TARGET COUNTRIES ==========")

for country in target_countries:
    country_data = df[df["countryiso3"] == country]

    print(country, ":", len(country_data), "records")

# 8. Examine date coverage
df["date"] = pd.to_datetime(
    df["date"],
    format="%Y-%m-%d",
    errors="coerce"
)

print("\n========== DATE COVERAGE ==========")
print("Earliest date:", df["date"].min())
print("Latest date:", df["date"].max())

# 9. Examine available commodities
print("\n========== AVAILABLE COMMODITIES ==========")
print(df["commodity"].nunique(), "unique commodities")

print(df["commodity"].value_counts().head(20))

print("\n========== INITIAL EXPLORATION COMPLETED ==========")


# =====================================================
# 10. TARGET COUNTRY COMMODITY ANALYSIS
# =====================================================

print("\n========== TARGET COUNTRY COMMODITIES ==========")

for country in ["RWA", "KEN", "TZA"]:

    country_data = df[df["countryiso3"] == country]

    print(f"\nCOUNTRY: {country}")
    print("Total records:", len(country_data))

    print("\nAvailable commodities:")

    print(
        country_data["commodity"]
        .value_counts()
        .head(30)
    )

# =====================================================
# 11. IDENTIFY OUR MAIN COMMODITIES
# =====================================================

print("\n========== MAIN COMMODITY AVAILABILITY ==========")

main_commodities = ["maize", "rice", "wheat"]

for country in ["RWA", "KEN", "TZA"]:

    country_data = df[df["countryiso3"] == country]

    print(f"\nCOUNTRY: {country}")

    for commodity in main_commodities:

        matches = country_data[
            country_data["commodity"]
            .str.contains(commodity, case=False, na=False)
        ]

        print(
            commodity.title(),
            ":",
            len(matches),
            "records"
        )

# =====================================================
# 12. CHECK OBSERVATION DATES
# =====================================================

print("\n========== DATE FREQUENCY ==========")

print("Unique observation dates:", df["date"].nunique())

print("\nMonthly record counts:")

print(
    df.groupby(df["date"].dt.to_period("M"))
    .size()
)

print("\nTARGET COUNTRY ANALYSIS COMPLETED!")
