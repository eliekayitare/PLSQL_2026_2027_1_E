
from pathlib import Path
from collections import defaultdict
from datetime import datetime
import csv

import matplotlib.pyplot as plt
import matplotlib.dates as mdates

# ============================================================
# CURRENT MARKET FORECAST DASHBOARD
# ============================================================

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT / "data" / "processed"

HISTORY_FILE = (
    DATA_DIR
    / "final_forecasting_selected_series_monthly_2023_2026.csv"
)

FORECAST_FILE = (
    DATA_DIR
    / "current_market_forecasts_6_months_2026_2027.csv"
)

ALERT_FILE = (
    DATA_DIR
    / "current_market_early_warning_summary_2026_2027.csv"
)

CHART_DIR = ROOT / "reports" / "current_market_forecasts"
CHART_DIR.mkdir(parents=True, exist_ok=True)

DASHBOARD_DIR = ROOT / "reports" / "current_market_dashboard"
DASHBOARD_DIR.mkdir(parents=True, exist_ok=True)


def read_csv(path):
    if not path.exists():
        raise FileNotFoundError(f"File not found: {path}")

    with path.open(
        "r", newline="", encoding="utf-8-sig"
    ) as file:
        return list(csv.DictReader(file))


def parse_month(value):
    return datetime.strptime(value[:7], "%Y-%m")


def safe_filename(value):
    return (
        value.lower()
        .replace(" ", "_")
        .replace("/", "_")
        .replace("(", "")
        .replace(")", "")
        .replace(",", "")
    )


def load_historical_data():
    rows = read_csv(HISTORY_FILE)
    grouped = defaultdict(list)

    for row in rows:
        if row["record_status"].strip().upper() != "OBSERVED":
            continue

        try:
            price = float(row["usd_price"])
            month = parse_month(row["observation_month"])

            if price <= 0:
                continue

            grouped[row["series_id"]].append({
                "date": month,
                "price": price,
                "commodity": row["commodity"],
                "market": row["market"],
                "country": row["countryiso3"],
                "unit": row["unit"],
            })

        except (ValueError, TypeError):
            continue

    for series_id in grouped:
        grouped[series_id].sort(key=lambda item: item["date"])

    return grouped


def load_forecasts():
    rows = read_csv(FORECAST_FILE)
    grouped = defaultdict(list)

    for row in rows:
        try:
            grouped[row["series_id"]].append({
                "date": parse_month(row["forecast_month"]),
                "price": float(row["forecast_usd_price"]),
                "forecast_type": row["forecast_type"],
                "model": row["selected_model"],
                "freshness": row["data_freshness"],
            })
        except (ValueError, TypeError):
            continue

    for series_id in grouped:
        grouped[series_id].sort(key=lambda item: item["date"])

    return grouped


def make_series_chart(series_id, historical, forecasts):
    if not historical:
        return

    latest = historical[-1]

    fig, ax = plt.subplots(figsize=(11, 6))

    history_dates = [item["date"] for item in historical]
    history_prices = [item["price"] for item in historical]

    ax.plot(
        history_dates,
        history_prices,
        marker="o",
        markersize=3,
        linewidth=1.8,
        label="Observed historical prices",
    )

    if forecasts:
        # Include the last observed point so that the projection
        # begins from the actual historical series.
        forecast_dates = [latest["date"]]
        forecast_prices = [latest["price"]]

        for item in forecasts:
            forecast_dates.append(item["date"])
            forecast_prices.append(item["price"])

        ax.plot(
            forecast_dates,
            forecast_prices,
            linestyle="--",
            marker="o",
            linewidth=1.8,
            label="Model projections",
        )

        gap_items = [
            item for item in forecasts
            if item["forecast_type"]
            == "GAP_PROJECTION_NOT_OBSERVED"
        ]

        future_items = [
            item for item in forecasts
            if item["forecast_type"] == "FUTURE_FORECAST"
        ]

        if gap_items:
            ax.scatter(
                [item["date"] for item in gap_items],
                [item["price"] for item in gap_items],
                marker="x",
                s=70,
                label="Unobserved-month estimates",
            )

        if future_items:
            ax.scatter(
                [item["date"] for item in future_items],
                [item["price"] for item in future_items],
                marker="^",
                s=65,
                label="Future forecast",
            )

    ax.axvline(
        latest["date"],
        linestyle=":",
        linewidth=1.3,
        label="Latest actual observation",
    )

    title = (
        f"{latest['commodity']} - {latest['market']} "
        f"({latest['country']})"
    )

    ax.set_title(title, fontsize=13, fontweight="bold")
    ax.set_xlabel("Month")
    ax.set_ylabel(f"USD price per {latest['unit']}")
    ax.grid(True, alpha=0.3)
    ax.legend(fontsize=8)

    ax.xaxis.set_major_locator(mdates.MonthLocator(interval=6))
    ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y-%m"))

    plt.xticks(rotation=45)
    plt.tight_layout()

    filename = (
        safe_filename(series_id) + "_forecast.png"
    )

    output = CHART_DIR / filename
    plt.savefig(output, dpi=160)
    plt.close(fig)

    print(f"Created: {output.name}")


def make_combined_dashboard(history, forecasts):
    series_ids = sorted(
        set(history.keys()) & set(forecasts.keys())
    )

    if not series_ids:
        raise ValueError("No matching historical and forecast series.")

    fig, axes = plt.subplots(
        4, 2,
        figsize=(17, 18)
    )

    axes = axes.flatten()

    for index, series_id in enumerate(series_ids):
        ax = axes[index]

        hist = history[series_id]
        pred = forecasts[series_id]

        latest = hist[-1]

        history_dates = [item["date"] for item in hist]
        history_prices = [item["price"] for item in hist]

        ax.plot(
            history_dates,
            history_prices,
            linewidth=1.5,
            label="Observed",
        )

        prediction_dates = [latest["date"]]
        prediction_prices = [latest["price"]]

        for item in pred:
            prediction_dates.append(item["date"])
            prediction_prices.append(item["price"])

        ax.plot(
            prediction_dates,
            prediction_prices,
            linestyle="--",
            marker="o",
            markersize=3,
            label="Projected",
        )

        gap_items = [
            item for item in pred
            if item["forecast_type"]
            == "GAP_PROJECTION_NOT_OBSERVED"
        ]

        if gap_items:
            ax.scatter(
                [item["date"] for item in gap_items],
                [item["price"] for item in gap_items],
                marker="x",
                label="Unobserved estimate",
            )

        ax.set_title(
            f"{latest['country']} - {latest['commodity']}\n"
            f"{latest['market']}",
            fontsize=9,
        )

        ax.set_ylabel("USD")
        ax.grid(True, alpha=0.3)
        ax.xaxis.set_major_locator(
            mdates.MonthLocator(interval=12)
        )
        ax.xaxis.set_major_formatter(
            mdates.DateFormatter("%Y-%m")
        )

    handles, labels = axes[0].get_legend_handles_labels()

    fig.legend(
        handles,
        labels,
        loc="upper center",
        ncol=3,
    )

    fig.suptitle(
        "Global Commodity Price Prediction\n"
        "Historical Prices and Six-Month Projections",
        fontsize=17,
        fontweight="bold",
    )

    plt.tight_layout(rect=[0, 0, 1, 0.96])

    output = DASHBOARD_DIR / "current_market_forecast_dashboard.png"
    plt.savefig(output, dpi=170)
    plt.close(fig)

    print(f"\nCreated combined dashboard: {output}")


def make_alert_chart():
    rows = read_csv(ALERT_FILE)

    required_statuses = [
        "NORMAL",
        "WATCH",
        "WARNING",
        "CRITICAL",
        "STALE_DATA_REVIEW",
        "GAP_ESTIMATE_NOT_MONITORED",
        "INSUFFICIENT_HISTORY",
    ]

    counts = {
        row["alert_status"]: int(row["number_of_forecast_records"])
        for row in rows
    }

    values = [counts.get(status, 0) for status in required_statuses]

    fig, ax = plt.subplots(figsize=(12, 6))

    bars = ax.bar(required_statuses, values)

    ax.set_title(
        "Current Market Early-Warning Results",
        fontsize=14,
        fontweight="bold",
    )
    ax.set_xlabel("Alert classification")
    ax.set_ylabel("Number of forecast records")
    ax.grid(axis="y", alpha=0.3)

    ax.bar_label(bars, padding=3)

    plt.xticks(rotation=30, ha="right")
    plt.tight_layout()

    output = DASHBOARD_DIR / "current_market_early_warning_dashboard.png"
    plt.savefig(output, dpi=170)
    plt.close(fig)

    print(f"Created alert dashboard: {output}")


def main():
    print("\nCURRENT MARKET VISUALIZATION")
    print("=" * 65)

    history = load_historical_data()
    forecasts = load_forecasts()

    matching_series = sorted(
        set(history.keys()) & set(forecasts.keys())
    )

    print(f"Historical series: {len(history)}")
    print(f"Forecast series: {len(forecasts)}")
    print(f"Matching series: {len(matching_series)}")

    for series_id in matching_series:
        make_series_chart(
            series_id,
            history[series_id],
            forecasts[series_id],
        )

    make_combined_dashboard(history, forecasts)
    make_alert_chart()

    print("\nVISUALIZATION COMPLETED")
    print(f"Individual charts: {CHART_DIR}")
    print(f"Dashboard charts: {DASHBOARD_DIR}")


if __name__ == "__main__":
    main()
