
# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Duplicate Data Audit
# ============================================================

from pathlib import Path
import pandas as pd

# 1. Locate combined dataset
PROJECT_ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    PROJECT_ROOT
    / "data"
    / "processed"
    / "wfp_food_prices_2023_2025_combined.csv"
)

# 2. Read only the columns needed for duplicate analysis
columns = [
    "countryiso3",
    "market_id",
    "commodity_id",
    "date",
    "pricetype",
    "unit",
    "currency",
    "price",
    "usdprice",
    "priceflag"
]

df = pd.read_csv(
    DATA_FILE,
    usecols=columns,
    low_memory=False
)

print("\n========== DUPLICATE DATA AUDIT ==========")

print("Total records:", len(df))

# 3. Define the business duplicate key
business_key = [
    "countryiso3",
    "market_id",
    "commodity_id",
    "date",
    "pricetype",
    "unit"
]

# 4. Identify repeated business keys
duplicate_mask = df.duplicated(
    subset=business_key,
    keep=False
)

duplicate_rows = df[duplicate_mask].copy()

# 5. Group repeated observations
grouped = (
    duplicate_rows
    .groupby(business_key, dropna=False)
    .agg(
        observations=("price", "size"),
        distinct_prices=("price", "nunique"),
        distinct_currencies=("currency", "nunique"),
        distinct_priceflags=("priceflag", "nunique"),
        distinct_usd_prices=("usdprice", "nunique")
    )
    .reset_index()
)

# 6. Separate repeated keys and conflicting values
conflicts = grouped[
    (grouped["distinct_prices"] > 1)
    | (grouped["distinct_currencies"] > 1)
    | (grouped["distinct_priceflags"] > 1)
    | (grouped["distinct_usd_prices"] > 1)
]

# 7. Display results
print("\n========== DUPLICATE SUMMARY ==========")

print(
    "Rows belonging to repeated business keys:",
    len(duplicate_rows)
)

print(
    "Number of repeated business-key groups:",
    len(grouped)
)

print(
    "Additional repeated observations:",
    int((grouped["observations"] - 1).sum())
)

print(
    "Groups with conflicting values:",
    len(conflicts)
)

print("\n========== EXAMPLE REPEATED OBSERVATIONS ==========")

if grouped.empty:

    print("No repeated business keys found.")

else:

    print(grouped.head(20).to_string(index=False))

print("\n========== CONFLICTING OBSERVATIONS ==========")

if conflicts.empty:

    print("No conflicting values found.")

else:

    print(conflicts.head(20).to_string(index=False))

# 8. Display original records for a conflicting group
if not conflicts.empty:

    sample_key = conflicts.iloc[0][business_key]

    condition = pd.Series(True, index=df.index)

    for column in business_key:

        condition &= df[column].eq(
            sample_key[column]
        )

    print("\n========== ORIGINAL CONFLICTING RECORDS ==========")

    print(
        df[condition].to_string(index=False)
    )

print("\nDUPLICATE DATA AUDIT COMPLETED!")
