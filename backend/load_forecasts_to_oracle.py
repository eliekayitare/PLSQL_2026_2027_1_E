"""Load the existing CommodityIQ forecasts and actionable warnings into Oracle.

Reads the three existing CSV outputs; does not rerun forecasting or reload history.
Connects as COMMODITY_PROJECT (schema owner), prompts for the password securely,
uses existing identity columns, and commits everything in one transaction.
"""

from __future__ import annotations

import csv
import getpass
import os
import sys
from collections import Counter, defaultdict
from datetime import date, datetime, time
from decimal import Decimal, InvalidOperation
from pathlib import Path
from typing import Any

try:
    import oracledb
except ImportError as exc:  # pragma: no cover - environment check
    raise SystemExit(
        "The 'oracledb' package is not installed in this Python environment. "
        "Activate the project .venv and install it with: python -m pip install oracledb"
    ) from exc


ROOT = Path(__file__).resolve().parents[1]
SELECTED_CSV = ROOT / "data" / "processed" / "final_forecasting_selected_series_monthly_2023_2026.csv"
FORECAST_CSV = ROOT / "data" / "processed" / "current_market_forecasts_6_months_2026_2027.csv"
WARNING_CSV = ROOT / "data" / "processed" / "current_market_early_warning_alerts_2026_2027.csv"

EXPECTED_SERIES = 8
EXPECTED_FORECASTS = 48
EXPECTED_HORIZON = 6
APP_ACTOR = "commodity_admin"
MODEL_NAME = "CommodityIQ Current Market Forecast"
MODEL_VERSION = "2026.12"

REQUIRED_TRIGGERS = {
    "TRG_PRICE_ALERT_REVIEW_TIMESTAMP",
    "TRG_MODEL_RUNS_AUDIT",
    "TRG_PRICE_PREDICTIONS_AUDIT",
    "TRG_PRICE_ALERTS_AUDIT",
    "TRG_AUTO_COMPLETE_MODEL_RUN",
}

ACTIONABLE_SEVERITY = {
    "WATCH": "LOW",
    "WARNING": "MEDIUM",
    "CRITICAL": "CRITICAL",
}


def read_csv(path: Path) -> list[dict[str, str]]:
    if not path.is_file():
        raise FileNotFoundError(f"Required input file was not found: {path}")
    with path.open("r", encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle))
    if not rows:
        raise ValueError(f"Input CSV is empty: {path.name}")
    return rows


def as_decimal(value: str | None, field: str, *, allow_blank: bool = False) -> Decimal | None:
    if value is None or not value.strip():
        if allow_blank:
            return None
        raise ValueError(f"Missing required numeric value: {field}")
    try:
        result = Decimal(value.strip())
    except (InvalidOperation, AttributeError) as exc:
        raise ValueError(f"Invalid numeric value for {field}: {value!r}") from exc
    if not result.is_finite():
        raise ValueError(f"Non-finite numeric value for {field}: {value!r}")
    return result


def parse_date(value: str, field: str) -> date:
    try:
        return datetime.strptime(value.strip()[:10], "%Y-%m-%d").date()
    except (ValueError, AttributeError) as exc:
        raise ValueError(f"Invalid date for {field}: {value!r}") from exc


def as_oracle_date(value: date) -> datetime:
    return datetime.combine(value, time.min)


def normalize_unit(value: str) -> str:
    unit = " ".join(value.strip().upper().split())
    if unit in {"100KG", "100 KG"}:
        return "100 KG"
    return unit


def fetch_one(cursor: Any, sql: str, binds: dict[str, Any], description: str) -> Any:
    cursor.execute(sql, binds)
    rows = cursor.fetchall()
    if len(rows) != 1:
        raise ValueError(f"Expected exactly one {description}; found {len(rows)}.")
    return rows[0][0]


def main() -> int:
    print("CommodityIQ - Oracle forecast and warning import")
    print("This uses existing CSV outputs. It will not run the forecasting pipeline.")
    print(f"Project folder: {ROOT}")

    selected_rows = read_csv(SELECTED_CSV)
    forecast_rows = read_csv(FORECAST_CSV)
    warning_rows = read_csv(WARNING_CSV)

    if len(forecast_rows) != EXPECTED_FORECASTS:
        raise ValueError(
            f"Expected {EXPECTED_FORECASTS} forecast rows, found {len(forecast_rows)}."
        )
    if len({row["series_id"] for row in forecast_rows}) != EXPECTED_SERIES:
        raise ValueError("The forecast CSV does not contain exactly eight selected series.")

    forecasts_by_series: dict[str, list[dict[str, str]]] = defaultdict(list)
    for row in forecast_rows:
        forecasts_by_series[row["series_id"]].append(row)
    for series_id, rows in forecasts_by_series.items():
        if len(rows) != EXPECTED_HORIZON:
            raise ValueError(
                f"Series {series_id} has {len(rows)} forecast rows, not six."
            )

    history_by_series: dict[str, list[dict[str, str]]] = defaultdict(list)
    for row in selected_rows:
        history_by_series[row["series_id"]].append(row)

    warning_by_key: dict[tuple[str, str], dict[str, str]] = {}
    for row in warning_rows:
        key = (row["series_id"], row["forecast_month"])
        if key in warning_by_key:
            raise ValueError(f"Duplicate early-warning record for {key}.")
        warning_by_key[key] = row
    if len(warning_rows) != EXPECTED_FORECASTS:
        raise ValueError(
            f"Expected {EXPECTED_FORECASTS} early-warning rows, found {len(warning_rows)}."
        )

    actionable = [
        row for row in warning_rows
        if row.get("alert_status", "").strip().upper() in ACTIONABLE_SEVERITY
    ]

    forecast_series = set(forecasts_by_series)
    if set(history_by_series) != forecast_series:
        missing = sorted(forecast_series - set(history_by_series))
        extra = sorted(set(history_by_series) - forecast_series)
        raise ValueError(f"Selected-history and forecast series differ. Missing={missing}; extra={extra}")

    dsn = os.environ.get("ORACLE_DSN", "localhost:1521/XEPDB1")
    db_user = os.environ.get("ORACLE_USER", "COMMODITY_PROJECT").strip().upper()
    password = getpass.getpass(f"Enter the {db_user} Oracle password (input hidden): ")
    if not password:
        raise ValueError("The database password cannot be blank.")

    connection = None
    try:
        connection = oracledb.connect(user=db_user, password=password, dsn=dsn)
        connection.autocommit = False
        cursor = connection.cursor()

        cursor.execute("SELECT USER FROM DUAL")
        connected_user = cursor.fetchone()[0].upper()
        if connected_user != "COMMODITY_PROJECT":
            raise PermissionError(
                "Connect using the COMMODITY_PROJECT schema owner. "
                f"The current database user is {connected_user}. Do not use AI_READONLY."
            )

        # Confirm the existing active application user and its permission.
        app_user_id = fetch_one(
            cursor,
            """SELECT USER_ID FROM APP_USERS
                 WHERE UPPER(USERNAME) = UPPER(:username)
                   AND IS_ACTIVE = 'Y'""",
            {"username": APP_ACTOR},
            f"active application user '{APP_ACTOR}'",
        )
        cursor.callproc(
            "COMMODITY_PROJECT.SECURITY_PKG.REQUIRE_PERMISSION",
            [app_user_id, "MANAGE_ALERT_THRESHOLDS"],
        )
        cursor.execute("BEGIN DBMS_SESSION.SET_IDENTIFIER(:actor); END;", {"actor": APP_ACTOR})

        # Require the three new audit triggers and the existing review-timestamp trigger.
        cursor.execute(
            """SELECT TRIGGER_NAME FROM USER_TRIGGERS
                 WHERE STATUS = 'ENABLED'
                   AND TRIGGER_NAME IN (
                       'TRG_PRICE_ALERT_REVIEW_TIMESTAMP',
                       'TRG_MODEL_RUNS_AUDIT',
                       'TRG_PRICE_PREDICTIONS_AUDIT',
                       'TRG_PRICE_ALERTS_AUDIT'
                   )"""
        )
        enabled_triggers = {row[0] for row in cursor.fetchall()}
        missing_triggers = REQUIRED_TRIGGERS - enabled_triggers
        if missing_triggers:
            raise RuntimeError(
                "Required triggers are not all enabled. Run the supplied SQL trigger script first. "
                f"Missing: {', '.join(sorted(missing_triggers))}"
            )

        # Prevent accidental duplicate imports. Initial inspection showed these tables empty.
        counts: dict[str, int] = {}
        for table in ("MODEL_RUNS", "PRICE_PREDICTIONS", "PRICE_ALERTS"):
            cursor.execute(f"SELECT COUNT(*) FROM {table}")
            counts[table] = int(cursor.fetchone()[0])
        if any(counts.values()):
            raise RuntimeError(
                "Import stopped to prevent duplicates. Expected empty target tables, "
                f"but found: {counts}. No changes were committed."
            )

        currency_code = fetch_one(
            cursor,
            "SELECT CURRENCY_CODE FROM CURRENCIES WHERE CURRENCY_CODE = :code",
            {"code": "USD"},
            "USD currency row",
        )

        # Resolve the verified WFP-to-Oracle market/commodity IDs and unit IDs.
        oracle_refs: dict[str, dict[str, Any]] = {}
        for series_id, rows in forecasts_by_series.items():
            parts = series_id.split("_")
            if len(parts) != 3:
                raise ValueError(f"Unexpected series_id format: {series_id}")
            _country, wfp_market_id, wfp_commodity_id = parts
            market_id = fetch_one(
                cursor,
                "SELECT MARKET_ID FROM MARKETS WHERE WFP_MARKET_ID = :id",
                {"id": int(wfp_market_id)},
                f"Oracle market for {series_id}",
            )
            commodity_id = fetch_one(
                cursor,
                "SELECT COMMODITY_ID FROM COMMODITIES WHERE WFP_COMMODITY_ID = :id",
                {"id": int(wfp_commodity_id)},
                f"Oracle commodity for {series_id}",
            )
            unit_code = normalize_unit(rows[0]["unit"])
            unit_id = fetch_one(
                cursor,
                "SELECT UNIT_ID FROM UNITS WHERE UPPER(TRIM(UNIT_CODE)) = :code",
                {"code": unit_code},
                f"unit '{unit_code}' for {series_id}",
            )

            history = history_by_series[series_id]
            valid_history: list[dict[str, str]] = []
            for item in history:
                if item.get("record_status", "").strip().upper() != "OBSERVED":
                    continue
                usd_value = as_decimal(item.get("usd_price"), "usd_price", allow_blank=True)
                if usd_value is None or usd_value <= 0:
                    continue
                valid_history.append(item)
            if not valid_history:
                raise ValueError(f"No valid observed USD history was found for {series_id}.")

            flags = [r.get("priceflag", "").strip() for r in history if r.get("priceflag", "").strip()]
            if not flags:
                raise ValueError(f"No source priceflag was found for {series_id}.")
            selected_price_flag = Counter(flags).most_common(1)[0][0]

            oracle_refs[series_id] = {
                "market_id": market_id,
                "commodity_id": commodity_id,
                "unit_id": unit_id,
                "currency_code": currency_code,
                "price_flag": selected_price_flag,
                "price_type": rows[0]["price_type"].strip(),
                "training_start_date": min(parse_date(r["observation_date"], "observation_date") for r in valid_history),
                "training_end_date": max(parse_date(r["observation_date"], "observation_date") for r in valid_history),
                "algorithm_name": rows[0]["selected_model"].strip(),
                "rmse": as_decimal(rows[0].get("validation_rmse"), "validation_rmse"),
            }
            # Each series must have consistent model and unit metadata across its six forecasts.
            for item in rows:
                if item["selected_model"].strip() != oracle_refs[series_id]["algorithm_name"]:
                    raise ValueError(f"Inconsistent selected model within {series_id}.")
                if normalize_unit(item["unit"]) != unit_code:
                    raise ValueError(f"Inconsistent unit within {series_id}.")

        run_date = date.today()
        run_timestamp = datetime.now()
        prediction_date = as_oracle_date(run_date)
        model_run_ids: dict[str, int] = {}
        prediction_ids: dict[tuple[str, str], int] = {}

        model_run_sql = """
            INSERT INTO MODEL_RUNS (
                MARKET_ID, COMMODITY_ID, UNIT_ID, CURRENCY_CODE,
                PRICE_FLAG, PRICE_TYPE, MODEL_NAME, MODEL_VERSION,
                ALGORITHM_NAME, TRAINING_START_DATE, TRAINING_END_DATE,
                TEST_START_DATE, TEST_END_DATE, FORECAST_HORIZON_MONTHS,
                MAE, RMSE, STATUS, EXECUTED_AT, EXECUTED_BY
            ) VALUES (
                :market_id, :commodity_id, :unit_id, :currency_code,
                :price_flag, :price_type, :model_name, :model_version,
                :algorithm_name, :training_start_date, :training_end_date,
                NULL, NULL, :forecast_horizon_months,
                NULL, :rmse, 'RUNNING', :executed_at, :executed_by
            ) RETURNING MODEL_RUN_ID INTO :out_id
        """

        prediction_sql = """
            INSERT INTO PRICE_PREDICTIONS (
                MODEL_RUN_ID, PREDICTION_DATE, FORECAST_DATE,
                PREDICTED_PRICE, LOWER_BOUND, UPPER_BOUND, GENERATED_AT
            ) VALUES (
                :model_run_id, :prediction_date, :forecast_date,
                :predicted_price, :lower_bound, :upper_bound, :generated_at
            ) RETURNING PREDICTION_ID INTO :out_id
        """

        alert_sql = """
            INSERT INTO PRICE_ALERTS (
                PRICE_OBSERVATION_ID, PREDICTION_ID, REVIEWED_BY,
                ALERT_TYPE, SEVERITY, THRESHOLD_PERCENT, ALERT_MESSAGE,
                STATUS, CREATED_AT, REVIEWED_AT, ALERT_CONFIG_ID
            ) VALUES (
                NULL, :prediction_id, NULL,
                :alert_type, :severity, :threshold_percent, :alert_message,
                'OPEN', :created_at, NULL, NULL
            ) RETURNING ALERT_ID INTO :out_id
        """

        print("\nPre-load validation passed.")
        print(f"Selected series: {len(oracle_refs)}")
        print(f"Forecast records to insert: {len(forecast_rows)}")
        print(f"Actionable warning records to insert: {len(actionable)}")
        print("Target tables must be empty; this one-time import guard prevents duplicate loads.")
        print("New model runs start as RUNNING and are completed by the database trigger.")
        print("Audit triggers are enabled; each inserted row will be recorded by AUDIT_PKG.")
        confirmation = input("Type LOAD to insert these records in one transaction: ").strip()
        if confirmation != "LOAD":
            print("Cancelled. No rows were inserted or committed.")
            connection.rollback()
            return 0

        # Insert each model run as RUNNING. The database trigger marks it COMPLETED
        # after all EXPECTED_HORIZON predictions have been inserted.
        for series_id in sorted(oracle_refs):
            meta = oracle_refs[series_id]
            out_id = cursor.var(oracledb.NUMBER)
            cursor.execute(
                model_run_sql,
                {
                    **meta,
                    "model_name": MODEL_NAME,
                    "model_version": MODEL_VERSION,
                    "forecast_horizon_months": EXPECTED_HORIZON,
                    "executed_at": run_timestamp,
                    "executed_by": app_user_id,
                    "out_id": out_id,
                },
            )
            model_run_ids[series_id] = int(out_id.getvalue()[0])

        # Insert the 48 forecast rows, retaining their six-month model-run relationship.
        for row in forecast_rows:
            series_id = row["series_id"]
            forecast_month = row["forecast_month"].strip()
            try:
                forecast_day = datetime.strptime(forecast_month + "-01", "%Y-%m-%d").date()
            except ValueError as exc:
                raise ValueError(f"Invalid forecast_month: {forecast_month!r}") from exc

            out_id = cursor.var(oracledb.NUMBER)
            cursor.execute(
                prediction_sql,
                {
                    "model_run_id": model_run_ids[series_id],
                    "prediction_date": prediction_date,
                    "forecast_date": as_oracle_date(forecast_day),
                    "predicted_price": as_decimal(row["forecast_usd_price"], "forecast_usd_price"),
                    "lower_bound": as_decimal(row.get("indicative_lower"), "indicative_lower", allow_blank=True),
                    "upper_bound": as_decimal(row.get("indicative_upper"), "indicative_upper", allow_blank=True),
                    "generated_at": run_timestamp,
                    "out_id": out_id,
                },
            )
            prediction_ids[(series_id, forecast_month)] = int(out_id.getvalue()[0])

        # Only actionable classifications become PRICE_ALERTS.
        # NORMAL, STALE_DATA_REVIEW and GAP_ESTIMATE_NOT_MONITORED remain classifications,
        # not open price alerts.
        alert_ids: list[int] = []
        for row in actionable:
            status = row["alert_status"].strip().upper()
            key = (row["series_id"], row["forecast_month"].strip())
            if key not in prediction_ids:
                raise ValueError(f"No inserted prediction exists for early-warning row {key}.")
            change = as_decimal(row.get("projected_change_percent"), "projected_change_percent", allow_blank=True)
            threshold = change if change is not None and change >= 0 else None
            message = (
                f"{status} forecast classification for {row.get('commodity', 'commodity')} "
                f"at {row.get('market', 'market')} ({row.get('country', '')}) "
                f"for {key[1]}. Projected price change: "
                f"{change if change is not None else 'not available'}%. "
                f"{row.get('explanation', '').strip()}"
            )[:1000]
            out_id = cursor.var(oracledb.NUMBER)
            cursor.execute(
                alert_sql,
                {
                    "prediction_id": prediction_ids[key],
                    "alert_type": "PREDICTION_PRICE_CHANGE",
                    "severity": ACTIONABLE_SEVERITY[status],
                    "threshold_percent": threshold,
                    "alert_message": message,
                    "created_at": run_timestamp,
                    "out_id": out_id,
                },
            )
            alert_ids.append(int(out_id.getvalue()[0]))

        # One commit makes all model runs, forecasts, alerts and trigger audit rows atomic.
        connection.commit()

        print("\nIMPORT COMPLETED")
        print(f"Model runs inserted: {len(model_run_ids)}")
        print(f"Forecast records inserted: {len(prediction_ids)}")
        print(f"Actionable price alerts inserted: {len(alert_ids)}")
        print("Generated model-run IDs:", ", ".join(map(str, model_run_ids.values())))
        print("Generated alert IDs:", ", ".join(map(str, alert_ids)) if alert_ids else "None")

        # Verify persisted counts and AI views after commit.
        print("\nPOST-LOAD VERIFICATION")
        for table in ("MODEL_RUNS", "PRICE_PREDICTIONS", "PRICE_ALERTS", "AUDIT_LOG"):
            cursor.execute(f"SELECT COUNT(*) FROM {table}")
            print(f"{table}: {int(cursor.fetchone()[0])}")
        for view in ("VW_AI_FORECAST_RESULTS", "VW_AI_PRICE_ALERTS"):
            cursor.execute(f"SELECT COUNT(*) FROM {view}")
            print(f"{view}: {int(cursor.fetchone()[0])}")

        return 0

    except Exception:
        if connection is not None:
            connection.rollback()
        raise
    finally:
        if connection is not None:
            connection.close()


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        print("\nImport cancelled by user. Any uncommitted changes were rolled back.")
        raise SystemExit(130)
    except Exception as error:
        print(f"\nIMPORT FAILED: {error}", file=sys.stderr)
        print("No partial database changes were committed.", file=sys.stderr)
        raise SystemExit(1)
