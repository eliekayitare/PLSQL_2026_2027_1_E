"""Phase 9: draws the charts of docs/findings.md from the CSV files of
db/09_findings/findings_data.sql (run that first, as URUGO).

    pip install matplotlib
    python docs/findings/make_charts.py

One chart per file, PNG, next to this script. Style: one highlight colour for what the finding
is about, grey for the context, a dashed line for a reference value, values written on the bars
(the colour is never the only way to read a chart)."""
import csv
from pathlib import Path

import matplotlib
matplotlib.use("Agg")                      # draw to files, no window
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent
DATA = HERE / "data"

HIGHLIGHT = "#257de0"                      # what the finding is about
CONTEXT = "#c4c4c4"                        # everything else
TEXT = "#191919"
TEXT_2 = "#666666"
SOURCE = "Source: EICV7 2023/24 (NISR), computed by UHIS"

plt.rcParams.update({
    "font.size": 10, "text.color": TEXT, "axes.labelcolor": TEXT_2,
    "xtick.color": TEXT_2, "ytick.color": TEXT, "axes.edgecolor": "#d0d0d0",
    "axes.spines.top": False, "axes.spines.right": False, "figure.dpi": 150,
})


def read(name):
    """Rows of a CSV written by SQL*Plus (skips its blank first line); numbers become floats."""
    with open(DATA / name, encoding="utf-8") as f:
        rows = list(csv.DictReader(line for line in f if line.strip()))
    for r in rows:
        for k, v in r.items():
            try:
                r[k] = float(v)
            except (TypeError, ValueError):
                pass
    return rows


def fmt(v, unit=""):
    return f"{v:g}{unit}"


def finish(fig, ax, title, subtitle, out, source=SOURCE):
    """Title and subtitle at the top left of the FIGURE (not the axes: long district names push
    the axes right), the source at the bottom; the plot gets the space in between."""
    h = fig.get_figheight()
    head = 0.62 + 0.19 * (subtitle.count("\n") + 1)          # inches for title + subtitle
    fig.text(0.012, 1 - 0.14 / h, title, fontsize=12, fontweight="bold", va="top")
    fig.text(0.012, 1 - 0.46 / h, subtitle, fontsize=9.5, color=TEXT_2, va="top", linespacing=1.4)
    fig.text(0.012, 0.012, source, color=TEXT_2, fontsize=8)
    fig.tight_layout(rect=(0, 0.3 / h, 1, 1 - head / h))
    fig.savefig(HERE / out)
    plt.close(fig)
    print("wrote", out)


def hbars(ax, labels, values, colours, unit="", label_all=True, labelled=(), label_from=0.0):
    """Horizontal bars, first row at the top; values written at the bar ends."""
    y = range(len(labels))
    ax.barh(list(y), values, color=colours, height=0.7)
    ax.set_yticks(list(y), labels)
    ax.invert_yaxis()
    ax.grid(axis="x", color="#ececec", linewidth=0.8)
    ax.set_axisbelow(True)
    top = max(values)
    ax.set_xlim(0, top * 1.14)                                 # room for the value labels
    for i, v in enumerate(values):
        if label_all or i in labelled:
            # label_from: start labels after a reference line, so the line never crosses them
            ax.text(max(v, label_from) + top * 0.012, i, fmt(v, unit), va="center", fontsize=8.5, color=TEXT)


def f1():
    q = read("f1_quintiles.csv")
    t = {r["MEASURE"]: r["PCT"] for r in read("f1_targeting.csv")}
    fig, ax = plt.subplots(figsize=(8, 4.6))
    names = ["Q1\npoorest", "Q2", "Q3", "Q4", "Q5\nrichest"]
    cov = [r["COVERAGE_PCT"] for r in q]
    bars = ax.bar(names, cov, color=HIGHLIGHT, width=0.6)
    for b, v in zip(bars, cov):
        ax.text(b.get_x() + b.get_width() / 2, v + 0.3, fmt(v, " %"), ha="center", fontsize=9)
    ax.set_ylabel("% of households receiving support")
    ax.set_xlabel("consumption quintile (each = one fifth of households)")
    ax.grid(axis="y", color="#ececec", linewidth=0.8)
    ax.set_axisbelow(True)
    finish(fig, ax, "F1. Social protection reaches few of the poor, and barely favours them",
           f"Only {fmt(t['coverage of poor households'])} % of poor households receive VUP or NSDS support "
           f"(exclusion error {fmt(t['exclusion error'])} %);\n"
           f"{fmt(t['inclusion error'])} % of supported households are not poor.",
           "f1_targeting.png")


def f2():
    rows = read("f2_support_vs_need.csv")            # most under-served first
    vals = [r["SUPPORT_TO_NEED"] for r in rows]
    cols = [HIGHLIGHT if v < 1 else CONTEXT for v in vals]
    fig, ax = plt.subplots(figsize=(8, 8.2))
    n = len(rows)
    hbars(ax, [r["DISTRICT"] for r in rows], vals, cols, label_all=False,
          labelled=(0, 1, 2, n - 3, n - 2, n - 1))
    ax.axvline(1, color=TEXT, linestyle="--", linewidth=1)
    ax.text(1.04, -0.9, "fair share: support = need", fontsize=8.5, color=TEXT)
    ax.set_xlabel("share of Rwanda's supported households ÷ share of its poor households")
    under = sum(v < 1 for v in vals)
    ax.legend(handles=[plt.Rectangle((0, 0), 1, 1, color=HIGHLIGHT), plt.Rectangle((0, 0), 1, 1, color=CONTEXT)],
              labels=[f"under-served (below 1): {under} districts", f"at or above its share: {n - under}"],
              loc="upper right", frameon=False, fontsize=9)
    finish(fig, ax, "F2. Support does not follow need between districts",
           f"{rows[0]['DISTRICT']} holds {fmt(rows[0]['NEED_SHARE_PCT'])} % of Rwanda's poor households but gets "
           f"{fmt(rows[0]['SUPPORT_SHARE_PCT'])} % of the support;\n{rows[-1]['DISTRICT']} gets "
           f"{fmt(rows[-1]['SUPPORT_TO_NEED'])} times its share.",
           "f2_support_vs_need.png")


def f3():
    g = read("f3_gaps_rwanda.csv")
    vals = [r["PCT"] for r in g]
    fig, ax = plt.subplots(figsize=(8, 3.8))
    hbars(ax, [r["GAP"] for r in g], vals,
          [HIGHLIGHT if i == 0 else CONTEXT for i in range(len(g))], unit=" %")
    ax.set_xlabel("% of people, Rwanda 2023/24")
    finish(fig, ax, "F3. Basic drinking water is Rwanda's largest household gap",
           f"{fmt(vals[0])} % of people lack basic drinking water (an improved source within 30 minutes),\n"
           "more than the poverty rate and far above the health and sanitation gaps.",
           "f3_gaps_rwanda.png")

    d = read("f3_water_districts.csv")[:10]
    vals = [r["WATER_GAP_PCT"] for r in d]
    fig, ax = plt.subplots(figsize=(8, 4.6))
    hbars(ax, [r["DISTRICT"] for r in d], vals, [HIGHLIGHT] * len(d), unit=" %")
    nat = g[0]["PCT"]
    ax.axvline(nat, color=TEXT, linestyle="--", linewidth=1)
    ax.text(nat + 0.6, -0.75, f"Rwanda {fmt(nat)} %", fontsize=8.5)
    ax.set_xlabel("% of people without basic drinking water")
    finish(fig, ax, "F3. The 10 districts with the largest water gap",
           f"In {d[0]['DISTRICT']} and {d[1]['DISTRICT']}, more than 6 in 10 people lack basic drinking water.",
           "f3_water_districts.png")


def f4():
    rows = read("f4_forecast.csv")                   # slowest first
    vals = [r["FALL_PER_YEAR"] for r in rows]
    warn = [r.get("ALERT") == "WARNING" for r in rows]
    fig, ax = plt.subplots(figsize=(8, 8.2))
    hbars(ax, [r["DISTRICT"] for r in rows], vals, [HIGHLIGHT if w else CONTEXT for w in warn],
          label_all=False, labelled=tuple(i for i, w in enumerate(warn) if w), label_from=0.5)
    ax.axvline(0.5, color=TEXT, linestyle="--", linewidth=1)
    ax.text(0.53, -0.9, "stall limit 0.5", fontsize=8.5)
    ax.set_xlabel("forecast fall of the poverty rate, points per year, 2024 to 2027")
    stalled = [r["DISTRICT"] for r, w in zip(rows, warn) if w]
    ax.legend(handles=[plt.Rectangle((0, 0), 1, 1, color=HIGHLIGHT), plt.Rectangle((0, 0), 1, 1, color=CONTEXT)],
              labels=[f"WARNING, stalling: {len(stalled)} districts", "improving at 0.5 point a year or more"],
              loc="upper right", frameon=False, fontsize=9)
    finish(fig, ax, "F4. Poverty reduction is stalling in five districts",
           "No district is forecast to get poorer, but " + ", ".join(stalled) +
           "\nfall by less than half a point a year (trigger T6 writes a WARNING).",
           "f4_stalling.png",
           source="Source: NISR district poverty rates EICV3-EICV7; forecast by UHIS (RELATIVE_CHANGE method)")

    a = read("f4_accuracy.csv")
    vals = [r["MAE_POINTS"] for r in a]
    fig, ax = plt.subplots(figsize=(8, 3.4))
    hbars(ax, [r["METHOD"] + ("  (selected)" if r["IS_SELECTED"] == "Y" else "") for r in a], vals,
          [CONTEXT if r["METHOD"].startswith("NO_CHANGE") else HIGHLIGHT for r in a], unit=" points")
    ax.set_xlabel("mean absolute error when predicting 2017 (EICV5) from 2011 and 2014, points")
    finish(fig, ax, "F4. Read the forecast as a direction, not a number",
           "Tested on the past, both methods missed by about twice as much as simply assuming no change.",
           "f4_accuracy.png",
           source="Source: NISR district poverty rates EICV3-EICV5 (old poverty line); backtest by UHIS")


if __name__ == "__main__":
    f1()
    f2()
    f3()
    f4()
