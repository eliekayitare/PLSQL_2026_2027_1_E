"""
AgriFin — Answers & Charts
5 SQL queries answering proposal questions + matplotlib/plotly charts.
Run: python answers_and_charts.py
Exports PNG files to ./charts/
"""
import os
import oracledb
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.ticker as mticker

# ── Connection ────────────────────────────────────────────────────────────────
conn = oracledb.connect(
    user="agrifin", password="agrifin123",
    dsn=oracledb.makedsn("localhost", 1521, service_name="XEPDB1")
)
os.makedirs("charts", exist_ok=True)


def query(sql: str, **params) -> pd.DataFrame:
    return pd.read_sql(sql, conn, params=params)


# ── Q1: Which districts have the highest average credit score? ────────────────
print("\n=== Q1: Average Credit Score by District ===")
df1 = query("""
    SELECT district,
           ROUND(AVG(credit_score), 1) AS avg_score,
           COUNT(*) AS farmer_count
    FROM farmers
    WHERE status = 'ACTIVE'
    GROUP BY district
    ORDER BY avg_score DESC
""")
print(df1.to_string(index=False))

fig, ax = plt.subplots(figsize=(10, 5))
bars = ax.barh(df1["DISTRICT"], df1["AVG_SCORE"], color="#2ecc71")
ax.set_xlabel("Average Credit Score")
ax.set_title("Q1 — Average Credit Score by District (Active Farmers)")
ax.bar_label(bars, fmt="%.1f", padding=3)
ax.set_xlim(0, 100)
plt.tight_layout()
plt.savefig("charts/q1_credit_score_by_district.png", dpi=150)
plt.close()
print("  → charts/q1_credit_score_by_district.png")


# ── Q2: What is the loan approval rate per commodity? ────────────────────────
print("\n=== Q2: Loan Approval Rate by Commodity ===")
df2 = query("""
    SELECT h.commodity,
           COUNT(l.loan_id)                                          AS total_apps,
           SUM(CASE WHEN l.status = 'APPROVED' THEN 1 ELSE 0 END)   AS approved,
           ROUND(
               SUM(CASE WHEN l.status = 'APPROVED' THEN 1 ELSE 0 END)
               / NULLIF(COUNT(l.loan_id), 0) * 100, 1
           )                                                         AS approval_pct
    FROM harvests h
    JOIN loans l ON h.harvest_id = l.harvest_id
    GROUP BY h.commodity
    ORDER BY approval_pct DESC
""")
print(df2.to_string(index=False))

fig, ax = plt.subplots(figsize=(10, 5))
ax.bar(df2["COMMODITY"], df2["APPROVAL_PCT"], color="#3498db")
ax.set_ylabel("Approval Rate (%)")
ax.set_title("Q2 — Loan Approval Rate by Commodity")
ax.set_ylim(0, 110)
for i, v in enumerate(df2["APPROVAL_PCT"]):
    ax.text(i, v + 1, f"{v}%", ha="center", fontsize=9)
plt.xticks(rotation=30, ha="right")
plt.tight_layout()
plt.savefig("charts/q2_loan_approval_by_commodity.png", dpi=150)
plt.close()
print("  → charts/q2_loan_approval_by_commodity.png")


# ── Q3: How many price deviation alerts were triggered per market? ────────────
print("\n=== Q3: Price Deviation Alerts by Market ===")
df3 = query("""
    SELECT h.market_name,
           COUNT(*)                                                       AS alerts,
           ROUND(AVG(a.deviation_pct), 1)                                AS avg_deviation,
           SUM(CASE WHEN a.resolution = 'PENDING' THEN 1 ELSE 0 END)    AS unresolved
    FROM price_deviation_alerts a
    JOIN harvests h ON a.harvest_id = h.harvest_id
    GROUP BY h.market_name
    ORDER BY alerts DESC
    FETCH FIRST 15 ROWS ONLY
""")
print(df3.to_string(index=False))

fig, ax = plt.subplots(figsize=(11, 5))
x = range(len(df3))
ax.bar(x, df3["ALERTS"], label="Total Alerts", color="#e74c3c", alpha=0.8)
ax.bar(x, df3["UNRESOLVED"], label="Unresolved", color="#c0392b", alpha=0.6)
ax.set_xticks(list(x))
ax.set_xticklabels(df3["MARKET_NAME"], rotation=35, ha="right")
ax.set_ylabel("Alert Count")
ax.set_title("Q3 — Price Deviation Alerts by Market (Top 15)")
ax.legend()
plt.tight_layout()
plt.savefig("charts/q3_price_alerts_by_market.png", dpi=150)
plt.close()
print("  → charts/q3_price_alerts_by_market.png")


# ── Q4: Monthly loan disbursement trend ──────────────────────────────────────
print("\n=== Q4: Monthly Loan Disbursement Trend ===")
df4 = query("""
    SELECT TO_CHAR(applied_at, 'YYYY-MM') AS month,
           COUNT(*)                        AS applications,
           SUM(NVL(amount_approved, 0))    AS total_disbursed
    FROM loans
    GROUP BY TO_CHAR(applied_at, 'YYYY-MM')
    ORDER BY month
""")
print(df4.to_string(index=False))

fig, ax1 = plt.subplots(figsize=(12, 5))
ax2 = ax1.twinx()
ax1.bar(df4["MONTH"], df4["APPLICATIONS"], color="#9b59b6", alpha=0.7, label="Applications")
ax2.plot(df4["MONTH"], df4["TOTAL_DISBURSED"], color="#e67e22", marker="o", label="Disbursed (RWF)")
ax1.set_xlabel("Month")
ax1.set_ylabel("Applications", color="#9b59b6")
ax2.set_ylabel("Total Disbursed (RWF)", color="#e67e22")
ax2.yaxis.set_major_formatter(mticker.FuncFormatter(lambda x, _: f"{x:,.0f}"))
ax1.set_title("Q4 — Monthly Loan Applications & Disbursements")
plt.xticks(rotation=45, ha="right")
fig.legend(loc="upper left", bbox_to_anchor=(0.1, 0.9))
plt.tight_layout()
plt.savefig("charts/q4_monthly_loan_trend.png", dpi=150)
plt.close()
print("  → charts/q4_monthly_loan_trend.png")


# ── Q5: Top 10 commodities by total harvest value ────────────────────────────
print("\n=== Q5: Top 10 Commodities by Harvest Value ===")
df5 = query("""
    SELECT commodity,
           COUNT(*)                                    AS harvest_count,
           ROUND(SUM(quantity_kg * price_per_kg), 0)  AS total_value_rwf,
           ROUND(AVG(price_per_kg), 2)                AS avg_price_kg
    FROM harvests
    WHERE status = 'VERIFIED'
    GROUP BY commodity
    ORDER BY total_value_rwf DESC
    FETCH FIRST 10 ROWS ONLY
""")
print(df5.to_string(index=False))

fig, ax = plt.subplots(figsize=(10, 6))
bars = ax.barh(df5["COMMODITY"][::-1], df5["TOTAL_VALUE_RWF"][::-1], color="#1abc9c")
ax.xaxis.set_major_formatter(mticker.FuncFormatter(lambda x, _: f"{x/1e6:.1f}M"))
ax.set_xlabel("Total Harvest Value (RWF Millions)")
ax.set_title("Q5 — Top 10 Commodities by Verified Harvest Value")
plt.tight_layout()
plt.savefig("charts/q5_top_commodities_by_value.png", dpi=150)
plt.close()
print("  → charts/q5_top_commodities_by_value.png")

conn.close()
print("\n✅ All 5 charts exported to ./charts/")
