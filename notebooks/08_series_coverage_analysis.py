
# ============================================================
# GLOBAL COMMODITY PRICE PREDICTION AND EARLY WARNING SYSTEM
# Market-Level Historical Series Coverage
# ============================================================

from pathlib import Path
import pandas as pd

PROJECT_ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    PROJECT_ROOT
    / "data"
    / "processed"
    / "wfp_food_prices_2023_2025_combined.csv"
)

REPORT_DIR = PROJECT_ROOT / "reports"
REPORT_DIR.mkdir(parents=True, exist_ok=True)

COUNTRIES = ["RWA", "KEN", "TZA"]

EXPECTED_MONTHS = pd.period_range(
    "2023-01",
    "2025-12",
    freq="M"
)

# 1. Load target-country records
columns = [
    "countryiso3",
    "date",
    "market_id",
    "market",
    "commodity",
    "unit",
    "currency",
    "priceflag",
    "pricetype",
    "price"
]

parts = []

for chunk in pd.read_csv(
    DATA_FILE,
    usecols=columns,
    chunksize=100000,
    low_memory=False
):

    filtered = chunk[
        chunk["countryiso3"].isin(COUNTRIES)
    ].copy()

    if not filtered.empty:
        parts.append(filtered)

df = pd.concat(parts, ignore_index=True)

# 2. Prepare dates and months
df["date"] = pd.to_datetime(
    df["date"],
    format="%Y-%m-%d",
    errors="coerce"
)

df = df.dropna(subset=["date"])

df["month"] = df["date"].dt.to_period("M")

# 3. Define one consistent market-price series
series_keys = [
    "countryiso3",
    "market_id",
    "commodity",
    "unit",
    "currency",
    "priceflag",
    "pricetype"
]

results = []

# 4. Examine every individual market series
for key, group in df.groupby(
    series_keys,
    dropna=False
):

    observed_months = sorted(
        group["month"].unique()
    )

    missing_months = EXPECTED_MONTHS.difference(
        observed_months
    )

    month_counts = (
        group.groupby("month")
        .size()
    )

    row = dict(zip(series_keys, key))

    row.update({
        "market_name": group["market"].iloc[0],
        "records": len(group),
        "months_observed": len(observed_months),
        "coverage_percent": round(
            len(observed_months) / len(EXPECTED_MONTHS) * 100,
            2
        ),
        "missing_months": ", ".join(
            str(month) for month in missing_months
        ),
        "max_records_in_one_month": int(
            month_counts.max()
        ),
        "first_date": group["date"].min(),
        "last_date": group["date"].max()
    })

    results.append(row)

report = pd.DataFrame(results)

# 5. Sort strongest series first
report = report.sort_values(
    ["countryiso3", "months_observed", "records"],
    ascending=[True, False, False]
)

# 6. Save complete report
output_file = (
    REPORT_DIR
    / "target_market_series_coverage_2023_2025.csv"
)

report.to_csv(output_file, index=False)

# 7. Display the best candidates
print("\n========== MARKET SERIES COVERAGE ==========")

for country in COUNTRIES:

    country_report = report[
        report["countryiso3"] == country
    ]

    print("\n" + "=" * 65)
    print("COUNTRY:", country)
    print("=" * 65)

    print("Total market-price series:", len(country_report))

    print(
        "Complete 36-month series:",
        (country_report["months_observed"] == 36).sum()
    )

    print(
        "Series with at least 30 months:",
        (country_report["months_observed"] >= 30).sum()
    )

    print("\nBEST SERIES:")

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
        "missing_months"
    ]

    print(
        country_report[display_columns]
        .head(12)
        .to_string(index=False)
    )

print("\n========== REPORT SAVED ==========")
print(output_file)

print("\nMARKET SERIES COVERAGE ANALYSIS COMPLETED!")
