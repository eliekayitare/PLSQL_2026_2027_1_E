
# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Refined Duplicate Data Audit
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

# 2. Read required columns
columns = [
    "countryiso3",
    "market_id",
    "commodity_id",
    "date",
    "pricetype",
    "unit",
    "currency",
    "priceflag",
    "price",
    "usdprice"
]

df = pd.read_csv(
    DATA_FILE,
    usecols=columns,
    low_memory=False
)

# 3. Define proposal business key
business_key = [
    "countryiso3",
    "market_id",
    "commodity_id",
    "date",
    "pricetype",
    "unit"
]

# 4. Define refined observation identity
full_key = business_key + [
    "currency",
    "priceflag"
]

print("\n========== REFINED DUPLICATE AUDIT ==========")

print("Total records:", len(df))

# ============================================================
# LEVEL 1: PROPOSAL BUSINESS KEY
# ============================================================

candidate_groups = (
    df.groupby(
        business_key,
        dropna=False
    )
    .agg(
        observations=("price", "size"),
        currencies=("currency", "nunique"),
        price_flags=("priceflag", "nunique")
    )
    .reset_index()
)

candidate_groups = candidate_groups[
    candidate_groups["observations"] > 1
]

print("\n========== BUSINESS KEY RESULTS ==========")

print(
    "Repeated business-key groups:",
    len(candidate_groups)
)

print(
    "Groups with different currencies:",
    (candidate_groups["currencies"] > 1).sum()
)

print(
    "Groups with different price flags:",
    (candidate_groups["price_flags"] > 1).sum()
)

# ============================================================
# LEVEL 2: REFINED OBSERVATION IDENTITY
# ============================================================

identity_groups = (
    df.groupby(
        full_key,
        dropna=False
    )
    .agg(
        observations=("price", "size"),
        distinct_prices=("price", "nunique"),
        distinct_usd_prices=("usdprice", "nunique")
    )
    .reset_index()
)

repeated_identity = identity_groups[
    identity_groups["observations"] > 1
]

conflicting_identity = repeated_identity[
    (repeated_identity["distinct_prices"] > 1)
    | (repeated_identity["distinct_usd_prices"] > 1)
]

# ============================================================
# CHECK EXACT REPEATED RECORDS
# ============================================================

exact_duplicate_count = df.duplicated(
    subset=columns
).sum()

print("\n========== REFINED IDENTITY RESULTS ==========")

print(
    "Repeated refined identity groups:",
    len(repeated_identity)
)

print(
    "Groups with conflicting price values:",
    len(conflicting_identity)
)

print(
    "Exact repeated additional records:",
    exact_duplicate_count
)

# ============================================================
# DISPLAY EXAMPLES
# ============================================================

print("\n========== REPEATED IDENTITY EXAMPLES ==========")

if repeated_identity.empty:

    print("No repeated refined identities found.")

else:

    print(
        repeated_identity.head(20).to_string(
            index=False
        )
    )

print("\n========== CONFLICTING PRICE EXAMPLES ==========")

if conflicting_identity.empty:

    print("No conflicting prices within refined identities.")

else:

    print(
        conflicting_identity.head(20).to_string(
            index=False
        )
    )

print("\n========== FINAL AUDIT OBSERVATION ==========")

print(
    "Records have not been deleted or modified."
)

print("\nREFINED DUPLICATE AUDIT COMPLETED!")
