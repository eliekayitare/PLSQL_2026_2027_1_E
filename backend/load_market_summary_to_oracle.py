"""Load the eight existing selected-market summaries into Oracle.

Reads only the existing selected-market summary and six-month forecast CSVs.
It does not rerun forecasting, reload historical observations, or modify
MODEL_RUNS, PRICE_PREDICTIONS, PRICE_ALERTS, or historical tables.

Run from the project root with:
    .venv\\Scripts\\python.exe backend\\load_market_summary_to_oracle.py

Connects as COMMODITY_PROJECT, prompts for the password securely, and uses
COMMODITY_ADMIN as the loader actor in SELECTED_MARKET_SUMMARY.LOADED_BY.
"""

from __future__ import annotations

import csv
import getpass
import os
import re
import sys
from collections import defaultdict
from datetime import datetime
from decimal import Decimal, InvalidOperation
from pathlib import Path
from typing import Any

try:
    import oracledb
except ImportError as exc:  # pragma: no cover - environment check
    raise SystemExit(
        "The 'oracledb' package is not installed in this Python environment. "
        "Activate .venv and install it with: python -m pip install oracledb"
    ) from exc


ROOT = Path(__file__).resolve().parents[1]
SUMMARY_CSV = ROOT / "data" / "processed" / "current_market_forecast_summary_2026_2027.csv"
FORECAST_CSV = ROOT / "data" / "processed" / "current_market_forecasts_6_months_2026_2027.csv"

EXPECTED_SERIES = 8
EXPECTED_MONTHS_PER_SERIES = 6
EXPECTED_COUNTRIES = {"KEN", "RWA", "TZA"}
APP_ACTOR = "commodity_admin"
EXPECTED_DB_USER = "COMMODITY_PROJECT"

MONTH_RE = re.compile(r"^\d{4}-(0[1-9]|1[0-2])$")


def read_csv(path: Path) -> list[dict[str, str]]:
    if not path.is_file():
        raise FileNotFoundError(f"Required input file was not found: {path}")
    with path.open("r", encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        if not reader.fieldnames:
            raise ValueError(f"CSV has no header row: {path.name}")
        rows = list(reader)
    if not rows:
        raise ValueError(f"CSV contains no data rows: {path.name}")
    return rows


def normalized_row(row: dict[str, str]) -> dict[str, str]:
    """Make CSV header lookup case/space tolerant without changing values."""
    return {
        str(key).strip().lower().replace(" ", "_"): (value or "").strip()
        for key, value in row.items()
        if key is not None
    }


def get_value(row: dict[str, str], aliases: tuple[str, ...], field: str) -> str:
    for alias in aliases:
        value = row.get(alias)
        if value is not None and value.strip() != "":
            return value.strip()
    raise ValueError(
        f"Missing required CSV value '{field}'. Accepted headers: {', '.join(aliases)}."
    )


def optional_decimal(row: dict[str, str], aliases: tuple[str, ...], field: str) -> Decimal | None:
    raw = ""
    for alias in aliases:
        if row.get(alias, "").strip():
            raw = row[alias].strip()
            break
    if not raw:
        return None
    try:
        value = Decimal(raw)
    except InvalidOperation as exc:
        raise ValueError(f"Invalid decimal for {field}: {raw!r}") from exc
    if not value.is_finite():
        raise ValueError(f"Non-finite decimal for {field}: {raw!r}")
    if value < 0:
        raise ValueError(f"{field} cannot be negative: {raw!r}")
    return value


def required_decimal(row: dict[str, str], aliases: tuple[str, ...], field: str) -> Decimal:
    raw = get_value(row, aliases, field)
    try:
        value = Decimal(raw)
    except InvalidOperation as exc:
        raise ValueError(f"Invalid decimal for {field}: {raw!r}") from exc
    if not value.is_finite() or value <= 0:
        raise ValueError(f"{field} must be a finite positive number: {raw!r}")
    return value


def parse_month(value: str, field: str) -> str:
    value = value.strip()
    if not MONTH_RE.fullmatch(value):
        raise ValueError(f"{field} must use YYYY-MM format; received {value!r}.")
    # Validate calendar month explicitly.
    datetime.strptime(value, "%Y-%m")
    return value


def parse_age(row: dict[str, str]) -> int:
    raw = get_value(
        row,
        ("data_age_months_as_of_2026_12", "data_age_months", "data_age_months_as_of"),
        "data_age_months",
    )
    try:
        number = Decimal(raw)
    except InvalidOperation as exc:
        raise ValueError(f"Invalid data_age_months value: {raw!r}") from exc
    if not number.is_finite() or number < 0 or number != number.to_integral_value():
        raise ValueError(f"data_age_months must be a non-negative integer: {raw!r}")
    return int(number)


def load_source_rows() -> list[dict[str, Any]]:
    summary_source = [normalized_row(row) for row in read_csv(SUMMARY_CSV)]
    forecast_source = [normalized_row(row) for row in read_csv(FORECAST_CSV)]

    if len(summary_source) != EXPECTED_SERIES:
        raise ValueError(
            f"Expected exactly {EXPECTED_SERIES} summary rows; found {len(summary_source)}."
        )

    forecasts_by_series: dict[str, list[str]] = defaultdict(list)
    for row in forecast_source:
        series_id = get_value(row, ("series_id",), "series_id")
        month = parse_month(
            get_value(row, ("forecast_month", "forecast_month_yyyy_mm"), "forecast_month"),
            "forecast_month",
        )
        forecasts_by_series[series_id].append(month)

    if len(forecasts_by_series) != EXPECTED_SERIES:
        raise ValueError(
            f"Expected {EXPECTED_SERIES} forecast series; found {len(forecasts_by_series)}."
        )

    payload: list[dict[str, Any]] = []
    seen_series: set[str] = set()

    for original in summary_source:
        series_id = get_value(original, ("series_id",), "series_id")
        if series_id in seen_series:
            raise ValueError(f"Duplicate SERIES_ID in summary CSV: {series_id}")
        seen_series.add(series_id)

        country_iso3 = series_id.split("_", 1)[0].upper()
        if country_iso3 not in EXPECTED_COUNTRIES:
            raise ValueError(
                f"Unexpected country code '{country_iso3}' parsed from series {series_id!r}."
            )

        forecast_months = sorted(set(forecasts_by_series.get(series_id, [])))
        if len(forecast_months) != EXPECTED_MONTHS_PER_SERIES:
            raise ValueError(
                f"Series {series_id} must have exactly {EXPECTED_MONTHS_PER_SERIES} distinct forecast months; "
                f"found {len(forecast_months)}."
            )

        freshness = get_value(original, ("data_freshness",), "data_freshness").upper()
        if freshness not in {"RECENT", "STALE", "VERY STALE"}:
            raise ValueError(
                f"Unsupported DATA_FRESHNESS {freshness!r} for {series_id}. "
                "Expected RECENT, STALE or VERY STALE."
            )

        payload.append(
            {
                "series_id": series_id,
                "country_iso3": country_iso3,
                "commodity_name": get_value(original, ("commodity", "commodity_name"), "commodity_name"),
                "market_name": get_value(original, ("market", "market_name"), "market_name"),
                "latest_obs_month": parse_month(
                    get_value(original, ("latest_observed_month", "latest_obs_month"), "latest_observed_month"),
                    "latest_observed_month",
                ),
                "latest_obs_usd": required_decimal(
                    original,
                    ("latest_observed_usd_price", "latest_obs_usd", "latest_observed_usd"),
                    "latest_observed_usd_price",
                ),
                "selected_model": get_value(original, ("selected_model",), "selected_model"),
                "validation_rmse": optional_decimal(original, ("validation_rmse",), "validation_rmse"),
                "validation_mape_pct": optional_decimal(
                    original,
                    ("validation_mape_percent", "validation_mape_pct", "validation_mape"),
                    "validation_mape_percent",
                ),
                "data_freshness": freshness,
                "data_age_months": parse_age(original),
                "first_proj_month": forecast_months[0],
                "sixth_proj_month": forecast_months[-1],
            }
        )

    missing_forecast_series = seen_series - set(forecasts_by_series)
    extra_forecast_series = set(forecasts_by_series) - seen_series
    if missing_forecast_series or extra_forecast_series:
        raise ValueError(
            "Summary/forecast series mismatch. "
            f"Missing forecasts={sorted(missing_forecast_series)}; "
            f"extra forecasts={sorted(extra_forecast_series)}."
        )

    return sorted(payload, key=lambda item: item["series_id"])


def main() -> int:
    print("CommodityIQ - Selected-market summary Oracle loader")
    print("This loads existing CSV summaries only; it does not run forecasting.")
    print(f"Project folder: {ROOT}")
    print(f"Summary CSV: {SUMMARY_CSV.name}")
    print(f"Forecast CSV: {FORECAST_CSV.name}")

    rows = load_source_rows()
    print(f"Pre-load validation passed: {len(rows)} selected series.")
    print(
        f"Forecast coverage passed: {len(rows) * EXPECTED_MONTHS_PER_SERIES} "
        "distinct monthly forecast records across eight series."
    )

    dsn = os.environ.get("ORACLE_DSN", "localhost:1521/XEPDB1")
    # Use a dedicated variable so the web assistant's ORACLE_USER=AI_READONLY
    # setting cannot accidentally make this write-capable loader connect read-only.
    db_user = os.environ.get("SUMMARY_ORACLE_USER", EXPECTED_DB_USER).strip().upper()
    if db_user != EXPECTED_DB_USER:
        raise PermissionError(
            f"Connect as {EXPECTED_DB_USER}; current ORACLE_USER is {db_user}."
        )

    password = getpass.getpass(f"Enter the {db_user} Oracle password (input hidden): ")
    if not password:
        raise ValueError("The database password cannot be blank.")

    connection = None
    try:
        connection = oracledb.connect(user=db_user, password=password, dsn=dsn)
        connection.autocommit = False
        cursor = connection.cursor()

        cursor.execute("SELECT USER FROM DUAL")
        connected_user = str(cursor.fetchone()[0]).upper()
        if connected_user != EXPECTED_DB_USER:
            raise PermissionError(
                f"Expected {EXPECTED_DB_USER}; connected as {connected_user}."
            )

        # Confirm the target table/view and the AI read grant exist.
        cursor.execute(
            "SELECT COUNT(*) FROM USER_TABLES WHERE TABLE_NAME = 'SELECTED_MARKET_SUMMARY'"
        )
        if int(cursor.fetchone()[0]) != 1:
            raise RuntimeError("SELECTED_MARKET_SUMMARY does not exist. Execute Script 64 first.")

        cursor.execute(
            "SELECT COUNT(*) FROM USER_VIEWS WHERE VIEW_NAME = 'VW_AI_SELECTED_MARKET_SUMMARY'"
        )
        if int(cursor.fetchone()[0]) != 1:
            raise RuntimeError("VW_AI_SELECTED_MARKET_SUMMARY does not exist. Execute Script 64 first.")

        cursor.execute(
            """SELECT COUNT(*)
                 FROM USER_TAB_PRIVS_MADE
                WHERE TABLE_NAME = 'VW_AI_SELECTED_MARKET_SUMMARY'
                  AND GRANTEE = 'AI_READONLY'
                  AND PRIVILEGE = 'SELECT'"""
        )
        if int(cursor.fetchone()[0]) != 1:
            raise RuntimeError("AI_READONLY does not have SELECT on the approved summary view.")

        # Resolve the active loader actor; never hard-code a user ID.
        cursor.execute(
            """SELECT USER_ID
                 FROM APP_USERS
                WHERE UPPER(USERNAME) = UPPER(:username)
                  AND IS_ACTIVE = 'Y'""",
            {"username": APP_ACTOR},
        )
        actor_rows = cursor.fetchall()
        if len(actor_rows) != 1:
            raise RuntimeError(
                f"Expected exactly one active application user '{APP_ACTOR}'; found {len(actor_rows)}."
            )
        loaded_by = int(actor_rows[0][0])

        # Confirm the existing eight-series table is either empty or already
        # consists only of these same series. MERGE makes reruns idempotent.
        cursor.execute("SELECT SERIES_ID FROM SELECTED_MARKET_SUMMARY")
        existing_series = {str(row[0]) for row in cursor.fetchall()}
        incoming_series = {row["series_id"] for row in rows}
        unexpected_existing = existing_series - incoming_series
        if unexpected_existing:
            raise RuntimeError(
                "The summary table contains series not present in the current CSV: "
                f"{sorted(unexpected_existing)}. No rows were changed."
            )

        merge_sql = """
            MERGE INTO SELECTED_MARKET_SUMMARY target
            USING (
                SELECT
                    :series_id AS SERIES_ID,
                    :country_iso3 AS COUNTRY_ISO3,
                    :commodity_name AS COMMODITY_NAME,
                    :market_name AS MARKET_NAME,
                    :latest_obs_month AS LATEST_OBS_MONTH,
                    :latest_obs_usd AS LATEST_OBS_USD,
                    :selected_model AS SELECTED_MODEL,
                    :validation_rmse AS VALIDATION_RMSE,
                    :validation_mape_pct AS VALIDATION_MAPE_PCT,
                    :data_freshness AS DATA_FRESHNESS,
                    :data_age_months AS DATA_AGE_MONTHS,
                    :first_proj_month AS FIRST_PROJ_MONTH,
                    :sixth_proj_month AS SIXTH_PROJ_MONTH,
                    :loaded_by AS LOADED_BY
                FROM DUAL
            ) source
            ON (target.SERIES_ID = source.SERIES_ID)
            WHEN MATCHED THEN UPDATE SET
                target.COUNTRY_ISO3 = source.COUNTRY_ISO3,
                target.COMMODITY_NAME = source.COMMODITY_NAME,
                target.MARKET_NAME = source.MARKET_NAME,
                target.LATEST_OBS_MONTH = source.LATEST_OBS_MONTH,
                target.LATEST_OBS_USD = source.LATEST_OBS_USD,
                target.SELECTED_MODEL = source.SELECTED_MODEL,
                target.VALIDATION_RMSE = source.VALIDATION_RMSE,
                target.VALIDATION_MAPE_PCT = source.VALIDATION_MAPE_PCT,
                target.DATA_FRESHNESS = source.DATA_FRESHNESS,
                target.DATA_AGE_MONTHS = source.DATA_AGE_MONTHS,
                target.FIRST_PROJ_MONTH = source.FIRST_PROJ_MONTH,
                target.SIXTH_PROJ_MONTH = source.SIXTH_PROJ_MONTH,
                target.LOADED_AT = SYSTIMESTAMP,
                target.LOADED_BY = source.LOADED_BY
            WHEN NOT MATCHED THEN INSERT (
                SERIES_ID, COUNTRY_ISO3, COMMODITY_NAME, MARKET_NAME,
                LATEST_OBS_MONTH, LATEST_OBS_USD, SELECTED_MODEL,
                VALIDATION_RMSE, VALIDATION_MAPE_PCT, DATA_FRESHNESS,
                DATA_AGE_MONTHS, FIRST_PROJ_MONTH, SIXTH_PROJ_MONTH,
                LOADED_AT, LOADED_BY
            ) VALUES (
                source.SERIES_ID, source.COUNTRY_ISO3, source.COMMODITY_NAME,
                source.MARKET_NAME, source.LATEST_OBS_MONTH, source.LATEST_OBS_USD,
                source.SELECTED_MODEL, source.VALIDATION_RMSE,
                source.VALIDATION_MAPE_PCT, source.DATA_FRESHNESS,
                source.DATA_AGE_MONTHS, source.FIRST_PROJ_MONTH,
                source.SIXTH_PROJ_MONTH, SYSTIMESTAMP, source.LOADED_BY
            )
        """

        bind_rows = [{**row, "loaded_by": loaded_by} for row in rows]
        cursor.executemany(merge_sql, bind_rows)

        cursor.execute("SELECT COUNT(*) FROM SELECTED_MARKET_SUMMARY")
        total_rows = int(cursor.fetchone()[0])
        if total_rows != EXPECTED_SERIES:
            raise RuntimeError(
                f"Expected {EXPECTED_SERIES} summary rows after MERGE; found {total_rows}."
            )

        cursor.execute(
            """SELECT COUNT(*)
                 FROM VW_AI_SELECTED_MARKET_SUMMARY"""
        )
        view_rows = int(cursor.fetchone()[0])
        if view_rows != EXPECTED_SERIES:
            raise RuntimeError(
                f"Expected {EXPECTED_SERIES} rows through the AI view; found {view_rows}."
            )

        # Verify the exact series set is exposed through the view.
        cursor.execute(
            "SELECT SERIES_ID FROM VW_AI_SELECTED_MARKET_SUMMARY ORDER BY SERIES_ID"
        )
        visible_series = {str(row[0]) for row in cursor.fetchall()}
        if visible_series != incoming_series:
            raise RuntimeError("The AI view does not expose exactly the eight expected series.")

        connection.commit()

        print("\nSUMMARY IMPORT COMPLETED")
        print(f"Selected-market summary rows: {total_rows}")
        print(f"Rows visible through VW_AI_SELECTED_MARKET_SUMMARY: {view_rows}")
        print("Series loaded:")
        for row in rows:
            print(
                f"  {row['series_id']}: {row['commodity_name']} / {row['market_name']} "
                f"({row['data_freshness']}, {row['data_age_months']} month(s) old)"
            )
        print("No historical observations, model runs, predictions or alerts were modified.")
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
        print("\nCancelled. Any uncommitted changes were rolled back.")
        raise SystemExit(130)
    except Exception as error:
        print(f"\nSUMMARY IMPORT FAILED: {error}", file=sys.stderr)
        print("No partial database changes were committed.", file=sys.stderr)
        raise SystemExit(1)
