"""
09_analysis.py - answers the questions with charts and findings, straight from Oracle.

Setup (once):   pip install oracledb pandas matplotlib
Run (Windows PowerShell):
    $env:ORACLE_PASSWORD = "your sllpas password"
    python 09_analysis.py
Run (Mac/Linux):
    ORACLE_PASSWORD="your sllpas password" python 09_analysis.py

It reads ONLY the views from 08_analysis.sql (no business rules live here) and writes
charts/*.png and findings.md next to this file. The password is read from the environment,
never stored in the file.
"""
import os
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.ticker
import pandas as pd

OUT = Path(__file__).resolve().parent / "output"
ACCENT = "#2B6CB0"      # one accent colour, used for what the chart is about
GREY = "#A0AEC0"
INK = "#1A202C"

VIEWS = {
    "airports": "SELECT * FROM v_q1_airports",
    "airlines": "SELECT * FROM v_q1_airlines",
    "items": "SELECT * FROM v_q2_items",
    "status": "SELECT * FROM v_q2_status",
    "trend": "SELECT * FROM v_q3_monthly ORDER BY month_start",
    "moy": "SELECT * FROM v_q3_month_of_year ORDER BY month_no",
    "dow": "SELECT * FROM v_q3_weekday ORDER BY iso_dow",
    "pay_items": "SELECT * FROM v_q4_items",
    "pay_airlines": "SELECT * FROM v_q4_airlines",
    "pay_airports": "SELECT * FROM v_q4_airports",
}


def get_frames():
    """Read every view from Oracle into a DataFrame (column names in lower case)."""
    import oracledb  # imported here so the chart code can be tested without a database

    password = os.environ.get("ORACLE_PASSWORD")
    if not password:
        sys.exit("Set the ORACLE_PASSWORD environment variable first (see the top of this file).")
    conn = oracledb.connect(
        user=os.environ.get("ORACLE_USER", "sllpas"),
        password=password,
        dsn=os.environ.get("ORACLE_DSN", "localhost:1521/XEPDB1"),
    )
    frames = {}
    with conn.cursor() as cur:
        for name, sql in VIEWS.items():
            cur.execute(sql)
            cols = [d[0].lower() for d in cur.description]
            frames[name] = pd.DataFrame(cur.fetchall(), columns=cols)
    conn.close()
    return frames


# ---------------------------------------------------------------- charts
def style(ax, title, subtitle=None):
    ax.set_title(title, loc="left", fontsize=13, fontweight="bold", color=INK, pad=22 if subtitle else 12)
    if subtitle:
        ax.text(0, 1.02, subtitle, transform=ax.transAxes, fontsize=9.5, color="#4A5568")
    for side in ("top", "right"):
        ax.spines[side].set_visible(False)
    ax.spines["left"].set_color(GREY)
    ax.spines["bottom"].set_color(GREY)
    ax.tick_params(colors="#4A5568", labelsize=9)


def save(fig, name):
    fig.tight_layout()
    fig.savefig(OUT / f"{name}.png", dpi=150, facecolor="white")
    plt.close(fig)


def chart_top_airports(f):
    d = f["airports"].sort_values("claims", ascending=False).head(10).iloc[::-1]
    share = f["airports"].sort_values("claims", ascending=False).head(10)["claims"].sum() / f["airports"]["claims"].sum() * 100
    fig, ax = plt.subplots(figsize=(8, 5))
    ax.barh(d["airport_code"], d["claims"], color=ACCENT)
    for y, v in enumerate(d["claims"]):
        ax.text(v + d["claims"].max() * 0.01, y, f"{v:,.0f}", va="center", fontsize=9, color=INK)
    style(ax, "Ten airports account for a third of all claims",
          f"Top 10 of {len(f['airports'])} airports = {share:.0f}% of claims, 2002-2015")
    ax.set_xlabel("Number of claims")
    ax.set_xlim(0, d["claims"].max() * 1.12)
    save(fig, "q1_top_airports")


def chart_trend(f):
    t = f["trend"].copy()
    t["month_start"] = pd.to_datetime(t["month_start"])
    y = t.groupby(t["month_start"].dt.year)["claims"].sum()
    y = y[(y.index >= 2003) & (y.index <= 2015)]       # 2002 starts mid-year, so it is left out
    fig, ax = plt.subplots(figsize=(8, 4.5))
    ax.plot(y.index, y.values, color=ACCENT, lw=2.5, marker="o")
    peak = y.idxmax()
    ax.annotate(f"Peak {peak}: {y.max():,.0f}", (peak, y.max()), xytext=(8, 6), textcoords="offset points", fontsize=9, color=INK)
    ax.annotate(f"2015: {y.iloc[-1]:,.0f}", (y.index[-1], y.iloc[-1]), xytext=(-10, 10), textcoords="offset points", fontsize=9, color=INK, ha="right")
    style(ax, "Yearly claims fell by about two thirds after 2004", "Claims received per year, 2003-2015")
    ax.set_ylim(0, y.max() * 1.15)
    ax.yaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:,.0f}"))
    ax.set_ylabel("Claims received")
    ax.set_xticks(list(y.index))
    ax.tick_params(axis="x", labelrotation=45)
    save(fig, "q3_yearly_trend")


def chart_month_of_year(f):
    m = f["moy"].sort_values("month_no")
    names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    colors = [ACCENT if v == m["avg_claims"].max() else GREY for v in m["avg_claims"]]
    fig, ax = plt.subplots(figsize=(8, 4.5))
    ax.bar([names[i - 1] for i in m["month_no"]], m["avg_claims"], color=colors)
    for x, v in enumerate(m["avg_claims"]):
        ax.text(x, v + m["avg_claims"].max() * 0.01, f"{v:,.0f}", ha="center", fontsize=8.5, color=INK)
    low = m.loc[m["avg_claims"].idxmin()]
    high = m.loc[m["avg_claims"].idxmax()]
    style(ax, f"{names[int(high.month_no) - 1]} is the busiest month, {names[int(low.month_no) - 1]} the quietest",
          "Average claims received in each calendar month, 2004-2014")
    ax.set_ylabel("Average claims per month")
    save(fig, "q3_month_of_year")


def chart_weekday(f):
    d = f["dow"].sort_values("iso_dow")
    colors = [ACCENT if v == d["claims"].max() else GREY for v in d["claims"]]
    fig, ax = plt.subplots(figsize=(8, 4.5))
    ax.bar([s[:3] for s in d["day_name"]], d["claims"], color=colors)
    for x, v in enumerate(d["claims"]):
        ax.text(x, v + d["claims"].max() * 0.01, f"{v:,.0f}", ha="center", fontsize=8.5, color=INK)
    top = d.loc[d["claims"].idxmax(), "day_name"].strip()
    style(ax, f"Most incidents happen on a {top}", "Claims by weekday of the incident")
    ax.set_ylabel("Claims")
    save(fig, "q3_weekday")


def chart_items(f):
    d = f["items"].sort_values("claims", ascending=False).head(10).iloc[::-1]
    d = d.assign(label=d["item_name"].map(lambda s: s if len(s) <= 30 else s[:29].rstrip() + "…"))
    fig, ax = plt.subplots(figsize=(9, 5))
    ax.barh(d["label"], d["claims"], color=ACCENT)
    for y, v in enumerate(d["claims"]):
        ax.text(v + d["claims"].max() * 0.01, y, f"{v:,.0f}", va="center", fontsize=9, color=INK)
    style(ax, "What passengers claim for most", "Top 10 item categories by number of claims")
    ax.set_xlim(0, d["claims"].max() * 1.12)
    ax.set_xlabel("Number of claims")
    save(fig, "q2_top_items")


def chart_outcomes(f):
    s = f["status"].set_index("status_name")["claims"]
    decided = s[[k for k in ("Approved", "Settled", "Denied") if k in s.index]]
    pct = decided / decided.sum() * 100
    fig, ax = plt.subplots(figsize=(8, 3.2))
    left = 0
    colors = {"Approved": ACCENT, "Settled": "#63B3ED", "Denied": GREY}
    for k, v in pct.items():
        ax.barh([0], [v], left=left, color=colors[k])
        ax.text(left + v / 2, 0, f"{k}\n{v:.0f}%", ha="center", va="center", fontsize=10, color="white" if k != "Denied" else INK)
        left += v
    ax.axis("off")
    ax.set_title(f"More than half of decided claims are denied  (n = {decided.sum():,.0f})", loc="left", fontsize=13, fontweight="bold", color=INK)
    save(fig, "q2_outcomes")


def chart_payout(f, key, name, min_n, title, subtitle, fname, top_each=8):
    d = f[key][f[key]["n"] >= min_n].sort_values("paid_pct")
    if len(d) > 2 * top_each:
        d = pd.concat([d.head(top_each), d.tail(top_each)])
    d = d.assign(label=d["name"].astype(str).map(lambda s: s if len(s) <= 30 else s[:29].rstrip() + "…"))
    overall = f["pay_airports"]["paid"].sum() / f["pay_airports"]["claimed"].sum() * 100
    fig, ax = plt.subplots(figsize=(9, 0.38 * len(d) + 1.8))
    ax.barh(d["label"], d["paid_pct"], color=ACCENT)
    ax.axvline(overall, color=INK, lw=1, ls="--")
    ax.text(overall + 0.5, len(d) - 0.4, f"all claims: {overall:.1f}%", fontsize=8.5, color=INK)
    for y, v in enumerate(d["paid_pct"]):
        ax.text(v + 0.5, y, f"{v:.1f}%", va="center", fontsize=8.5, color=INK)
    style(ax, title, subtitle)
    ax.set_xlabel("Paid as % of the amount claimed")
    ax.set_xlim(0, d["paid_pct"].max() * 1.15)
    save(fig, fname)


# ---------------------------------------------------------------- findings
def findings(f):
    lines = []
    ap = f["airports"].sort_values("claims", ascending=False)
    total = ap["claims"].sum()
    top10 = ap.head(10)["claims"].sum() / total * 100
    lines.append(f"**1. Claims are concentrated in a few airports.** {ap.iloc[0].airport_code} has the most claims "
                 f"({ap.iloc[0].claims:,.0f}), followed by {ap.iloc[1].airport_code} ({ap.iloc[1].claims:,.0f}). "
                 f"The top 10 airports hold {top10:.0f}% of all {total:,.0f} claims, out of {len(ap)} airports.")

    t = f["trend"].copy()
    t["month_start"] = pd.to_datetime(t["month_start"])
    y = t.groupby(t["month_start"].dt.year)["claims"].sum()
    y = y[(y.index >= 2003) & (y.index <= 2015)]
    drop = (1 - y.iloc[-1] / y.max()) * 100
    lines.append(f"**2. Claims fell sharply over time.** Yearly claims peaked in {y.idxmax()} at {y.max():,.0f} and were "
                 f"{y.iloc[-1]:,.0f} in {y.index[-1]}, a drop of {drop:.0f}%.")

    s = f["status"].set_index("status_name")["claims"]
    dec = s[[k for k in ("Approved", "Settled", "Denied") if k in s.index]]
    pa = f["pay_airports"]
    paid_share = pa["paid"].sum() / pa["claimed"].sum() * 100
    lines.append(f"**3. Passengers recover little of what they claim.** Of {dec.sum():,.0f} decided claims, "
                 f"{dec.get('Denied', 0) / dec.sum() * 100:.0f}% were denied. Across {pa['n'].sum():,.0f} decided claims with known "
                 f"amounts, only {paid_share:.1f}% of the claimed money was paid.")

    pi = f["pay_items"][f["pay_items"]["n"] >= 500].sort_values("paid_pct")
    lines.append(f"**4. The item decides the outcome.** For items with at least 500 decided claims with known amounts, the paid share ranges from "
                 f"{pi.iloc[0].paid_pct:.1f}% ({pi.iloc[0]['name']}) to {pi.iloc[-1].paid_pct:.1f}% ({pi.iloc[-1]['name']}).")

    pl = f["pay_airlines"][f["pay_airlines"]["n"] >= 1000].sort_values("paid_pct")
    lines.append(f"**5. Airlines differ too.** Among airlines with at least 1,000 decided claims with known amounts, the paid share ranges from "
                 f"{pl.iloc[0].paid_pct:.1f}% ({pl.iloc[0]['name']}) to {pl.iloc[-1].paid_pct:.1f}% ({pl.iloc[-1]['name']}).")

    m = f["moy"].set_index("month_no")["avg_claims"]
    names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    d = f["dow"].sort_values("claims", ascending=False)
    lines.append(f"**6. There is a seasonal pattern.** {names[int(m.idxmax()) - 1]} is the busiest month "
                 f"(about {m.max():,.0f} claims on average) and {names[int(m.idxmin()) - 1]} the quietest ({m.min():,.0f}). "
                 f"By weekday, {d.iloc[0].day_name.strip()} incidents are the most common ({d.iloc[0].claims:,.0f}).")

    known = ap["claims_with_amount"].sum()
    lines.append(f"**Data note.** {(1 - known / total) * 100:.0f}% of claims have no recorded amount, so they are counted in claim "
                 f"numbers but left out of every money calculation.")
    return lines


def make_outputs(f):
    OUT.mkdir(exist_ok=True)
    chart_top_airports(f)
    chart_trend(f)
    chart_month_of_year(f)
    chart_weekday(f)
    chart_items(f)
    chart_outcomes(f)
    chart_payout(f, "pay_items", "item", 500, "Paid share depends heavily on the item",
                 "Lowest and highest paid share, items with 500+ decided claims", "q4_paid_by_item")
    chart_payout(f, "pay_airlines", "airline", 1000, "Paid share by airline",
                 "Airlines with 1,000+ decided claims", "q4_paid_by_airline", top_each=12)
    text = "# Findings from the SLLPAS data\n\n" + "\n\n".join(findings(f)) + "\n"
    (OUT / "findings.md").write_text(text, encoding="utf-8")
    return text


if __name__ == "__main__":
    print(make_outputs(get_frames()))
    print(f"\nCharts and findings.md saved in: {OUT}")
