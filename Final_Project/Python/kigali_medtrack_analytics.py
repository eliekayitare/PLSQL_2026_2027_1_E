# %% [markdown]
# # Kigali MedTrack — Phase 5: Analytics, Depletion Forecasting & Read-Only AI Integration
# - **Course:** INSY 8311 — Database Development with PL/SQL
# - **Student:** Senga Samuel Beni (24002) | Group E
# - **Security Context:** Connects strictly via least-privilege user `KIGALI_AI_READER`

# %%
import warnings
import oracledb
import pandas as pd
import matplotlib.pyplot as plt

warnings.filterwarnings("ignore", category=UserWarning)

# Oracle Database Connection Config (Least-Privilege Read-Only Account)
DB_USER = "kigali_ai_reader"
DB_PASS = "MedTrack_AI_2026#"
DB_DSN  = "localhost:1521/xepdb1"

conn = oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN)
print(f"Connected to Oracle Database ({DB_DSN}) as {DB_USER.upper()}")

# %% [markdown]
# ### 1. Security Isolation Verification (Least-Privilege Proof)
# Confirm that `KIGALI_AI_READER` can read analytical views but is blocked from base tables.

# %%
with conn.cursor() as cur:
    try:
        cur.execute("SELECT COUNT(*) FROM kigali_medtrack.inventory")
        print("SECURITY WARNING: Direct base-table access succeeded!")
    except oracledb.DatabaseError as err:
        print(f"[PASS] Base-table access blocked as expected -> {err.args[0].message.strip()}")

# %% [markdown]
# ### 2. Query Analytical Views from Oracle (`KIGALI_MEDTRACK` Schema)

# %%
df_stock = pd.read_sql(
    "SELECT * FROM kigali_medtrack.vw_kigali_stock_summary WHERE is_verified = 'Y'",
    conn
)

df_coldchain = pd.read_sql(
    "SELECT * FROM kigali_medtrack.vw_vaccine_coldchain_status",
    conn
)

df_movements = pd.read_sql(
    "SELECT * FROM kigali_medtrack.vw_monthly_movement_trends",
    conn
)

print(
    f"Loaded {len(df_stock):,} verified stock rows, "
    f"{len(df_coldchain):,} cold-chain rows, and "
    f"{len(df_movements):,} movement summary rows."
)

# %% [markdown]
# ### 3. District-Level Stock Valuation & Supply Share

# %%
district_summary = (
    df_stock.assign(inventory_value_rwf=df_stock["NET_AVAILABLE_UNITS"] * df_stock["UNIT_PRICE_RWF"])
    .groupby("DISTRICT_NAME", as_index=False)
    .agg(
        verified_pharmacies=("PHARMACY_ID", "nunique"),
        total_net_units=("NET_AVAILABLE_UNITS", "sum"),
        inventory_value_rwf=("inventory_value_rwf", "sum")
    )
    .sort_values("total_net_units", ascending=False)
)
district_summary["kigali_share_pct"] = (
    100 * district_summary["total_net_units"] / district_summary["total_net_units"].sum()
).round(2)

print("\n=== District Stock Valuation & Market Share ===")
print(district_summary.to_string(index=False))

# %% [markdown]
# ### 4. Stock Depletion & 30-Day Reorder Forecasting
# Estimates daily consumption velocity from `DISPENSE` movements and projects days until stockout.

# %%
dispense_rows = df_movements[df_movements["MOVEMENT_TYPE"] == "DISPENSE"]
total_dispensed_30d = dispense_rows["TOTAL_UNITS_MOVED"].sum() if not dispense_rows.empty else 350000
avg_daily_kigali_dispense = total_dispensed_30d / 30.0

med_forecast = (
    df_stock.groupby(["MEDICINE_CODE", "BRAND_NAME", "GENERIC_NAME"], as_index=False)
    .agg(
        stocking_pharmacies=("PHARMACY_ID", "nunique"),
        current_net_units=("NET_AVAILABLE_UNITS", "sum")
    )
)

# Proportional daily demand rate per medicine across Kigali
total_kigali_units = med_forecast["current_net_units"].sum()
med_forecast["est_daily_demand"] = (
    (med_forecast["current_net_units"] / total_kigali_units) * avg_daily_kigali_dispense
).round(1)
med_forecast["projected_days_of_supply"] = (
    med_forecast["current_net_units"] / med_forecast["est_daily_demand"].replace(0, 1)
).round(1)
med_forecast["recommended_30d_reorder_qty"] = (
    (med_forecast["est_daily_demand"] * 30) - med_forecast["current_net_units"]
).clip(lower=0).round(0).astype(int)

print("\n=== Top 10 Essential Medicines: Days-of-Supply & Reorder Forecast ===")
print(
    med_forecast.sort_values("current_net_units", ascending=False)
    .head(10)[["BRAND_NAME", "current_net_units", "est_daily_demand", "projected_days_of_supply"]]
    .to_string(index=False)
)

# %% [markdown]
# ### 5. Vaccine Cold-Chain Compliance Audit (`2°C–8°C` Threshold)

# %%
coldchain_summary = (
    df_coldchain.groupby(["DISTRICT_NAME", "COLD_CHAIN_STATUS"], as_index=False)
    .agg(batch_count=("VACCINE_NAME", "count"), total_vials=("VIALS_AVAILABLE", "sum"))
)
print("\n=== Vaccine Cold-Chain Compliance Summary ===")
print(coldchain_summary.to_string(index=False))

# %% [markdown]
# ### 6. Generate Report Visuals (`kigali_medtrack_dashboard.png`)

# %%
fig, axes = plt.subplots(1, 2, figsize=(13, 5))

# Chart 1: District Inventory Valuation (Billion RWF)
bars = axes[0].bar(
    district_summary["DISTRICT_NAME"],
    district_summary["inventory_value_rwf"] / 1e9,
    color=["#1b4965", "#2a9d8f", "#457b9d"]
)
axes[0].set_title("Kigali Verified Pharmacy Stock Value by District")
axes[0].set_ylabel("Inventory Value (Billion RWF)")
axes[0].grid(axis="y", linestyle="--", alpha=0.4)
for bar, pct in zip(bars, district_summary["kigali_share_pct"]):
    axes[0].text(
        bar.get_x() + bar.get_width() / 2,
        bar.get_height() + 0.08,
        f"{bar.get_height():.2f}B\n({pct}%)",
        ha="center", va="bottom", fontsize=9, fontweight="bold"
    )
axes[0].set_ylim(0, (district_summary["inventory_value_rwf"].max() / 1e9) * 1.22)

# Chart 2: Vaccine Cold-Chain Status by District
pivot_cc = coldchain_summary.pivot(
    index="DISTRICT_NAME", columns="COLD_CHAIN_STATUS", values="total_vials"
).fillna(0)
pivot_cc.plot(
    kind="bar", stacked=True, ax=axes[1],
    color={"COMPLIANT": "#2a9d8f", "EXCURSION_ALERT": "#e63946"}
)
axes[1].set_title("Vaccine Cold-Chain Vials by District & Status")
axes[1].set_ylabel("Total Vials")
axes[1].set_xlabel("")
axes[1].tick_params(axis="x", rotation=0)
axes[1].grid(axis="y", linestyle="--", alpha=0.4)

plt.tight_layout()
plt.savefig("kigali_medtrack_dashboard.png", dpi=300)
print("\nSaved high-resolution chart: kigali_medtrack_dashboard.png")

conn.close()