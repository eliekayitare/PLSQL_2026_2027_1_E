
# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Forecasting Candidate Selection
# ============================================================

from pathlib import Path
import pandas as pd

PROJECT_ROOT = Path(__file__).resolve().parents[1]

REPORT_FILE = (
    PROJECT_ROOT
    / "reports"
    / "target_market_series_coverage_2023_2025.csv"
)

OUTPUT_FILE = (
    PROJECT_ROOT
    / "reports"
    / "forecasting_candidate_series.csv"
)

# Load previous market coverage report
df = pd.read_csv(REPORT_FILE)

# Keep only our focus countries
df = df[
    df["countryiso3"].isin(["RWA", "KEN", "TZA"])
].copy()

# Require at least 30 observed months
df = df[df["months_observed"] >= 30].copy()

# Identify commodity families
df["commodity_family"] = ""

df.loc[
    df["commodity"].str.contains(
        "maize", case=False, na=False
    ),
    "commodity_family"
] = "MAIZE"

df.loc[
    df["commodity"].str.contains(
        "rice", case=False, na=False
    ),
    "commodity_family"
] = "RICE"

df.loc[
    df["commodity"].str.contains(
        "wheat", case=False, na=False
    ),
    "commodity_family"
] = "WHEAT"

# Keep relevant commodity families
df = df[
    df["commodity_family"].isin(
        ["MAIZE", "RICE", "WHEAT"]
    )
].copy()

# Identify potentially specialized market names
special_terms = [
    "camp", "dadaab", "kakuma", "ifo"
]

df["market_context_to_review"] = df[
    "market_name"
].str.contains(
    "|".join(special_terms),
    case=False,
    na=False
)

# Sort strongest series first
df = df.sort_values(
    [
        "countryiso3",
        "commodity_family",
        "months_observed",
        "records"
    ],
    ascending=[True, True, False, False]
)

# Show candidates
print("\n========== FORECASTING CANDIDATES ==========")

for country in ["RWA", "KEN", "TZA"]:

    for family in ["MAIZE", "RICE", "WHEAT"]:

        subset = df[
            (df["countryiso3"] == country)
            & (df["commodity_family"] == family)
        ]

        print("\n" + "=" * 65)
        print(f"COUNTRY: {country} | COMMODITY: {family}")
        print("=" * 65)

        if subset.empty:
            print("No candidate with 30 or more observed months.")
            continue

        display_columns = [
            "market_id",
            "market_name",
            "commodity",
            "unit",
            "currency",
            "priceflag",
            "pricetype",
            "records",
            "months_observed",
            "coverage_percent",
            "missing_months",
            "market_context_to_review"
        ]

        print(
            subset[display_columns]
            .head(10)
            .to_string(index=False)
        )

# Save the full candidate list
df.to_csv(OUTPUT_FILE, index=False)

print("\n========== CANDIDATE REPORT SAVED ==========")
print(OUTPUT_FILE)

print("\nFORECASTING CANDIDATE SELECTION COMPLETED!")
