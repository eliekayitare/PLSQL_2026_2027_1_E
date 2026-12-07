
from pathlib import Path
import pandas as pd

PROJECT_ROOT = Path(__file__).resolve().parents[1]

DATA_FILE = (
    PROJECT_ROOT / "data" / "processed"
    / "wfp_food_prices_2023_2025_combined.csv"
)

REPORT_DIR = PROJECT_ROOT / "reports"
REPORT_DIR.mkdir(parents=True, exist_ok=True)

# Proposed candidates for detailed validation.
# These are candidates, not final model selections.

candidates = [
    ("RWA", 2359, "Maize", "KG", "RWF",
     "actual,aggregate", "Retail"),

    ("RWA", 2359, "Maize flour", "KG", "RWF",
     "actual,aggregate", "Retail"),

    ("RWA", 2359, "Rice (imported, Tanzanian)",
     "KG", "RWF", "aggregate", "Retail"),

    ("KEN", 3255, "Maize", "KG", "KES",
     "aggregate", "Retail"),

    ("KEN", 3255, "Maize flour", "KG", "KES",
     "aggregate", "Retail"),

    ("KEN", 3255, "Rice", "KG", "KES",
     "aggregate", "Retail"),

    ("TZA", 80, "Maize", "100 KG", "TZS",
     "actual", "Wholesale"),

    ("TZA", 80, "Rice", "100 KG", "TZS",
     "actual", "Wholesale"),

    ("TZA", 82, "Wheat", "100 KG", "TZS",
     "actual", "Wholesale")
]

columns = [
    "countryiso3", "date", "market_id", "market",
    "commodity", "unit", "currency", "priceflag",
    "pricetype", "price", "usdprice"
]

# Read only the selected countries and markets.
market_ids = [c[1] for c in candidates]

parts = []

for chunk in pd.read_csv(
    DATA_FILE,
    usecols=columns,
    chunksize=100000,
    low_memory=False
):

    filtered = chunk[
        chunk["market_id"].isin(market_ids)
        & chunk["countryiso3"].isin(["RWA", "KEN", "TZA"])
    ].copy()

    if not filtered.empty:
        parts.append(filtered)

df = pd.concat(parts, ignore_index=True)

df["date"] = pd.to_datetime(
    df["date"],
    format="%Y-%m-%d",
    errors="coerce"
)

df["price"] = pd.to_numeric(
    df["price"], errors="coerce"
)

df["usdprice"] = pd.to_numeric(
    df["usdprice"], errors="coerce"
)

df["month"] = df["date"].dt.to_period("M")

expected_months = pd.period_range(
    "2023-01", "2025-12", freq="M"
)

results = []

print("\n========== FORECASTING SERIES VALIDATION ==========")

for candidate in candidates:

    (
        country, market_id, commodity, unit,
        currency, priceflag, pricetype
    ) = candidate

    series = df[
        (df["countryiso3"] == country)
        & (df["market_id"] == market_id)
        & (df["commodity"] == commodity)
        & (df["unit"] == unit)
        & (df["currency"] == currency)
        & (df["priceflag"] == priceflag)
        & (df["pricetype"] == pricetype)
    ].copy()

    series = series.sort_values("date")

    observed_months = pd.PeriodIndex(
        series["month"].dropna().unique(),
        freq="M"
    )

    missing_months = expected_months.difference(
        observed_months
    )

    monthly_counts = series.groupby("month").size()

    result = {
        "country": country,
        "market_id": market_id,
        "commodity": commodity,
        "unit": unit,
        "currency": currency,
        "priceflag": priceflag,
        "pricetype": pricetype,
        "records": len(series),
        "months_observed": len(observed_months),
        "missing_months": ", ".join(
            str(m) for m in missing_months
        ),
        "months_with_multiple_records": int(
            (monthly_counts > 1).sum()
        ),
        "missing_usd_prices": int(
            series["usdprice"].isna().sum()
        ),
        "minimum_price": series["price"].min(),
        "maximum_price": series["price"].max(),
        "average_price": series["price"].mean(),
        "median_price": series["price"].median()
    }

    results.append(result)

    print("\n---------------------------------------------")
    print(f"{country} | {commodity} | Market {market_id}")
    print("---------------------------------------------")
    print("Market:", 
          series["market"].iloc[0] if not series.empty
          else "NOT FOUND")
    print("Records:", len(series))
    print("Observed months:", len(observed_months))
    print("Missing months:", list(missing_months))

    if not series.empty:
        print("Minimum price:", series["price"].min())
        print("Maximum price:", series["price"].max())
        print("Average price:", series["price"].mean())
        print("Median price:", series["price"].median())

        print("\nMonthly record counts:")
        print(monthly_counts.to_string())

    else:
        print("WARNING: Candidate combination not found.")

# Save validation report
report = pd.DataFrame(results)

output_file = (
    REPORT_DIR / "forecasting_series_validation.csv"
)

report.to_csv(output_file, index=False)

print("\n========== VALIDATION COMPLETED ==========")
print("Report saved at:", output_file)
