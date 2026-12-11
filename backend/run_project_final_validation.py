
from pathlib import Path
from collections import Counter
import csv
import math

# ============================================================
# FINAL PROJECT INTEGRATION VALIDATION
# Global Commodity Price Prediction and Early Warning System
# Author: Manzi Kevin
# ============================================================

ROOT = Path(__file__).resolve().parents[1]

DATA_DIR = ROOT / "data" / "processed"
REPORTS_DIR = ROOT / "reports"

RESULTS = []


# ============================================================
# GENERAL FUNCTIONS
# ============================================================

def record(test_name, passed, details):
    result = "PASS" if passed else "FAIL"

    RESULTS.append({
        "test": test_name,
        "result": result,
        "details": details,
    })

    print(f"[{result}] {test_name}: {details}")


def read_csv(filename, directory=DATA_DIR):
    path = directory / filename

    if not path.exists():
        raise FileNotFoundError(
            f"Required file not found: {path}"
        )

    with path.open(
        "r",
        newline="",
        encoding="utf-8-sig"
    ) as file:
        return list(csv.DictReader(file))


def is_valid_number(value):
    try:
        number = float(value)
        return math.isfinite(number)
    except (ValueError, TypeError):
        return False


def write_validation_report():
    report_file = DATA_DIR / "final_project_validation_report.csv"

    with report_file.open(
        "w",
        newline="",
        encoding="utf-8-sig"
    ) as file:
        writer = csv.DictWriter(
            file,
            fieldnames=["test", "result", "details"]
        )

        writer.writeheader()
        writer.writerows(RESULTS)

    return report_file


# ============================================================
# TEST 1: REQUIRED OUTPUT FILES
# ============================================================

def check_required_files():
    required_files = [
        "final_forecasting_selected_series_monthly_2023_2026.csv",
        "current_market_observations_2026.csv",
        "current_market_history_audit.csv",
        "current_market_model_validation_2023_2026.csv",
        "current_market_model_comparison_2023_2026.csv",
        "current_market_selected_models_2023_2026.csv",
        "current_market_forecasts_6_months_2026_2027.csv",
        "current_market_forecast_summary_2026_2027.csv",
        "current_market_early_warning_alerts_2026_2027.csv",
        "current_market_early_warning_summary_2026_2027.csv",
    ]

    missing_files = [
        filename
        for filename in required_files
        if not (DATA_DIR / filename).exists()
    ]

    found = len(required_files) - len(missing_files)

    record(
        "Required data output files",
        len(missing_files) == 0,
        f"{found}/{len(required_files)} files found"
        + (
            f"; missing files: {missing_files}"
            if missing_files else ""
        ),
    )


# ============================================================
# TEST 2: HISTORICAL SOURCE DATA
# ============================================================

def check_source_data():
    rows = read_csv(
        "final_forecasting_selected_series_monthly_2023_2026.csv"
    )

    series_ids = {
        row["series_id"]
        for row in rows
        if row.get("series_id")
    }

    observed_count = sum(
        row["record_status"].strip().upper() == "OBSERVED"
        for row in rows
    )

    missing_count = sum(
        row["record_status"].strip().upper() == "MISSING_MONTH"
        for row in rows
    )

    passed = (
        len(series_ids) == 8
        and observed_count == 339
        and missing_count == 37
    )

    record(
        "Historical source coverage",
        passed,
        f"{len(series_ids)} series; "
        f"{observed_count} observed records; "
        f"{missing_count} missing-month records",
    )

    current_rows = read_csv(
        "current_market_observations_2026.csv"
    )

    record(
        "2026 observed market dataset",
        len(current_rows) == 70,
        f"{len(current_rows)} valid 2026 market observations",
    )


# ============================================================
# TEST 3: HISTORICAL DATA QUALITY AUDIT
# ============================================================

def check_historical_audit():
    # The actual audit CSV uses uppercase column names.
    audit_rows = read_csv(
        "current_market_history_audit.csv"
    )

    valid_total = sum(
        int(row["VALID_OBSERVATIONS"])
        for row in audit_rows
    )

    invalid_total = sum(
        int(row["INVALID_PRICES"])
        for row in audit_rows
    )

    # Independently check duplicate observed months
    # using the original historical source dataset.
    source_rows = read_csv(
        "final_forecasting_selected_series_monthly_2023_2026.csv"
    )

    observed_keys = []

    for row in source_rows:
        if row["record_status"].strip().upper() == "OBSERVED":
            observed_keys.append((
                row["series_id"],
                row["observation_month"][:7]
            ))

    duplicate_total = (
        len(observed_keys) - len(set(observed_keys))
    )

    passed = (
        len(audit_rows) == 8
        and valid_total == 339
        and duplicate_total == 0
        and invalid_total == 0
    )

    record(
        "Historical data-quality audit",
        passed,
        f"{len(audit_rows)} series; "
        f"{valid_total} valid observations; "
        f"{duplicate_total} duplicate months; "
        f"{invalid_total} invalid prices",
    )


# ============================================================
# TEST 4: FORECAST MODEL SELECTION
# ============================================================

def check_model_outputs():
    selected = read_csv(
        "current_market_selected_models_2023_2026.csv"
    )

    comparison = read_csv(
        "current_market_model_comparison_2023_2026.csv"
    )

    validation = read_csv(
        "current_market_model_validation_2023_2026.csv"
    )

    selected_ids = {
        row["series_id"]
        for row in selected
    }

    valid_models = all(
        bool(row.get("selected_model"))
        and is_valid_number(row.get("validation_rmse"))
        and float(row["validation_rmse"]) >= 0
        for row in selected
    )

    passed = (
        len(selected) == 8
        and len(selected_ids) == 8
        and valid_models
        and len(comparison) > 0
        and len(validation) > 0
    )

    record(
        "Forecast model selection",
        passed,
        f"{len(selected)} selected models; "
        f"{len(comparison)} model comparison records; "
        f"{len(validation)} rolling validation predictions",
    )

    return selected_ids


# ============================================================
# TEST 5: SIX-MONTH FORECAST OUTPUT
# ============================================================

def check_forecasts(selected_ids):
    forecasts = read_csv(
        "current_market_forecasts_6_months_2026_2027.csv"
    )

    summaries = read_csv(
        "current_market_forecast_summary_2026_2027.csv"
    )

    forecast_ids = {
        row["series_id"]
        for row in forecasts
    }

    counts_per_series = Counter(
        row["series_id"]
        for row in forecasts
    )

    forecast_keys = [
        (
            row["series_id"],
            row["forecast_month"]
        )
        for row in forecasts
    ]

    unique_months = (
        len(forecast_keys) == len(set(forecast_keys))
    )

    valid_prices = all(
        is_valid_number(row.get("forecast_usd_price"))
        and float(row["forecast_usd_price"]) > 0
        for row in forecasts
    )

    six_forecasts_each = (
        len(forecasts) == 48
        and len(forecast_ids) == 8
        and all(
            count == 6
            for count in counts_per_series.values()
        )
    )

    selected_models_match = all(
        row["series_id"] in selected_ids
        for row in forecasts
    )

    passed = (
        six_forecasts_each
        and unique_months
        and valid_prices
        and selected_models_match
    )

    record(
        "Six-month forecasting output",
        passed,
        f"{len(forecasts)} forecast records; "
        f"{len(forecast_ids)} markets; "
        f"six forecasts per market; "
        f"unique months: {unique_months}",
    )

    record(
        "Forecast summary",
        len(summaries) == 8,
        f"{len(summaries)} market summaries",
    )

    return set(forecast_keys)


# ============================================================
# TEST 6: EARLY-WARNING SYSTEM
# ============================================================

def check_early_warnings(forecast_keys):
    alerts = read_csv(
        "current_market_early_warning_alerts_2026_2027.csv"
    )

    summary = read_csv(
        "current_market_early_warning_summary_2026_2027.csv"
    )

    alert_keys = {
        (
            row["series_id"],
            row["forecast_month"]
        )
        for row in alerts
    }

    valid_statuses = {
        "NORMAL",
        "WATCH",
        "WARNING",
        "CRITICAL",
        "STALE_DATA_REVIEW",
        "GAP_ESTIMATE_NOT_MONITORED",
        "INSUFFICIENT_HISTORY",
    }

    all_statuses_valid = all(
        row["alert_status"] in valid_statuses
        for row in alerts
    )

    all_forecasts_matched = (
        len(alerts) == 48
        and alert_keys == forecast_keys
    )

    record(
        "Early-warning classification",
        all_forecasts_matched and all_statuses_valid,
        f"{len(alerts)} alert records; "
        f"all forecasts matched: {all_forecasts_matched}",
    )

    summary_total = sum(
        int(row["number_of_forecast_records"])
        for row in summary
    )

    record(
        "Early-warning summary totals",
        summary_total == len(alerts),
        f"Summary total: {summary_total}; "
        f"alert records: {len(alerts)}",
    )


# ============================================================
# TEST 7: VISUALIZATION FILES
# ============================================================

def check_visualizations():
    chart_dir = REPORTS_DIR / "current_market_forecasts"

    dashboard_dir = (
        REPORTS_DIR / "current_market_dashboard"
    )

    individual_charts = (
        list(chart_dir.glob("*.png"))
        if chart_dir.exists() else []
    )

    required_dashboards = [
        dashboard_dir / "current_market_forecast_dashboard.png",
        dashboard_dir / "current_market_early_warning_dashboard.png",
    ]

    dashboards_exist = all(
        path.exists() and path.stat().st_size > 0
        for path in required_dashboards
    )

    record(
        "Individual market charts",
        len(individual_charts) == 8,
        f"{len(individual_charts)} individual PNG charts found",
    )

    record(
        "Combined dashboards",
        dashboards_exist,
        f"{sum(path.exists() for path in required_dashboards)}/2 "
        "dashboard images found",
    )


# ============================================================
# MAIN VALIDATION PROCESS
# ============================================================

def main():
    print("\n" + "=" * 72)
    print("FINAL PROJECT INTEGRATION VALIDATION")
    print("=" * 72)

    try:
        check_required_files()
        check_source_data()
        check_historical_audit()

        selected_ids = check_model_outputs()

        forecast_keys = check_forecasts(selected_ids)

        check_early_warnings(forecast_keys)

        check_visualizations()

    except (FileNotFoundError, KeyError, ValueError) as error:
        record(
            "Validation execution",
            False,
            str(error),
        )

    # --------------------------------------------------------
    # FINAL RESULTS
    # --------------------------------------------------------

    passed = sum(
        result["result"] == "PASS"
        for result in RESULTS
    )

    failed = sum(
        result["result"] == "FAIL"
        for result in RESULTS
    )

    print("\n" + "=" * 72)
    print("FINAL VALIDATION SUMMARY")
    print("=" * 72)

    print(f"Total tests: {len(RESULTS)}")
    print(f"Passed: {passed}")
    print(f"Failed: {failed}")

    report_file = write_validation_report()

    print("\nVALIDATION REPORT")
    print("-" * 72)
    print(report_file)

    if failed == 0:
        print("\nFINAL PROJECT INTEGRATION: ALL TESTS PASSED")
    else:
        print("\nFINAL PROJECT INTEGRATION: REVIEW FAILED TESTS")


if __name__ == "__main__":
    main()
