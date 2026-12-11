"""Orchestrate the WFP extract, transform, and Oracle load steps."""

import argparse
import logging
import time
from datetime import date, datetime

import pandas as pd
import oracledb

from .config import get_connection
from .load import load_transformed_data
from .transform import transform_wfp_csv

logger = logging.getLogger("agrifin_etl")
_REQUIRED_TABLES = {
    "provinces",
    "districts",
    "markets",
    "commodity_categories",
    "commodities",
    "wfp_raw_prices",
    "wfp_raw_markets",
    "food_prices",
    "price_outliers_log",
    "transform_errors",
}


def get_max_loaded_date(connection: oracledb.Connection) -> date | None:
    """Return the latest WFP observation date currently loaded in Oracle."""
    with connection.cursor() as cursor:
        cursor.execute("SELECT MAX(price_date) FROM food_prices")
        row = cursor.fetchone()
    if row is None or row[0] is None:
        return None
    max_date = row[0]
    return max_date.date() if isinstance(max_date, datetime) else max_date


def _filter_newer_rows(
    tables: dict[str, pd.DataFrame], max_loaded_date: date
) -> dict[str, pd.DataFrame]:
    """Keep only observations newer than Oracle's latest date and their flags."""
    filtered = tables.copy()
    prices = tables["food_prices"]
    new_prices = prices.loc[
        prices["price_date"].map(
            lambda value: (value.date() if isinstance(value, datetime) else value)
            > max_loaded_date
        )
    ].copy()
    filtered["food_prices"] = new_prices

    new_source_row_ids = set(new_prices["source_row_id"])
    flags = tables["price_outliers_log"]
    filtered["price_outliers_log"] = flags.loc[
        flags["source_row_id"].isin(new_source_row_ids)
    ].copy()
    return filtered


def _validate_tables(tables: dict[str, pd.DataFrame]) -> None:
    missing = _REQUIRED_TABLES - set(tables)
    if missing:
        raise RuntimeError(
            f"Transformation output is missing required tables: {sorted(missing)}"
        )
    if tables["wfp_raw_prices"].empty:
        raise ValueError("The transformed WFP data contains no raw source rows.")
    if tables["food_prices"].empty and tables["transform_errors"].empty:
        raise ValueError(
            "The transformed WFP data contains neither valid prices nor "
            "row-level transformation errors."
        )


def _database_totals(
    connection: oracledb.Connection,
) -> tuple[int, int, int, int, int]:
    with connection.cursor() as cursor:
        cursor.execute("SELECT COUNT(*) FROM wfp_raw_prices")
        raw_count = int(cursor.fetchone()[0])
        cursor.execute("SELECT COUNT(*) FROM wfp_raw_markets")
        raw_market_count = int(cursor.fetchone()[0])
        cursor.execute("SELECT COUNT(*) FROM food_prices")
        price_count = int(cursor.fetchone()[0])
        cursor.execute("SELECT COUNT(*) FROM price_outliers_log")
        flag_count = int(cursor.fetchone()[0])
        cursor.execute("SELECT COUNT(*) FROM wfp_transform_errors")
        transform_error_count = int(cursor.fetchone()[0])
    return raw_count, raw_market_count, price_count, flag_count, transform_error_count


def run_pipeline(*, incremental: bool = True) -> dict[str, int]:
    """Run a full initial load or append rows with dates newer than Oracle's max."""
    started_at = time.perf_counter()
    connection = None
    try:
        logger.info("Starting Agrifin WFP ETL pipeline (incremental=%s)", incremental)
        connection = get_connection()
        max_loaded_date = (
            get_max_loaded_date(connection) if incremental else None
        )

        logger.info("Transforming WFP source data")
        tables = transform_wfp_csv()
        _validate_tables(tables)

        if max_loaded_date is not None:
            logger.info("Latest loaded price_date is %s", max_loaded_date.isoformat())
            logger.warning(
                "Date-watermark mode skips new or corrected source rows on or "
                "before the latest loaded date."
            )
            tables = _filter_newer_rows(tables, max_loaded_date)

        price_rows = len(tables["food_prices"])
        if price_rows == 0:
            logger.info("No price rows are newer than the latest loaded date.")
        logger.info(
            "Loading %s raw price rows, %s raw market rows, %s price rows, "
            "%s screening flags, and %s transform rejections",
            f"{len(tables['wfp_raw_prices']):,}",
            f"{len(tables['wfp_raw_markets']):,}",
            f"{price_rows:,}",
            f"{len(tables['price_outliers_log']):,}",
            f"{len(tables['transform_errors']):,}",
        )
        load_result = load_transformed_data(
            connection,
            tables,
            allow_incremental=max_loaded_date is not None,
        )

        (
            total_raw_rows,
            total_raw_market_rows,
            total_prices,
            total_flags,
            total_transform_errors,
        ) = _database_totals(connection)
        elapsed_seconds = time.perf_counter() - started_at
        summary = {
            "raw_rows_loaded": load_result["raw_rows"],
            "raw_market_rows_loaded": load_result["raw_market_rows"],
            "price_rows_loaded": load_result["price_rows"],
            "screening_flags_logged": load_result["screening_flags"],
            "database_rejections": load_result["database_rejections"],
            "transform_errors_logged": load_result["transform_errors"],
            "total_raw_rows": total_raw_rows,
            "total_raw_market_rows": total_raw_market_rows,
            "total_price_rows": total_prices,
            "total_screening_flags": total_flags,
            "total_transform_errors": total_transform_errors,
        }
        logger.info(
            "Pipeline completed: raw_prices_loaded=%s, raw_markets_loaded=%s, "
            "prices_loaded=%s, flags=%s, db_rejections=%s, total_raw_prices=%s, "
            "transform_errors=%s, total_raw_markets=%s, total_prices=%s, "
            "total_flags=%s, total_transform_errors=%s, elapsed=%.1fs",
            f"{summary['raw_rows_loaded']:,}",
            f"{summary['raw_market_rows_loaded']:,}",
            f"{summary['price_rows_loaded']:,}",
            f"{summary['screening_flags_logged']:,}",
            f"{summary['database_rejections']:,}",
            f"{summary['transform_errors_logged']:,}",
            f"{total_raw_rows:,}",
            f"{total_raw_market_rows:,}",
            f"{total_prices:,}",
            f"{total_flags:,}",
            f"{total_transform_errors:,}",
            elapsed_seconds,
        )
        return summary
    except Exception:
        logger.exception("Agrifin WFP ETL pipeline failed")
        raise
    finally:
        if connection is not None:
            connection.close()


def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s [%(levelname)s] %(message)s",
    )
    parser = argparse.ArgumentParser(description="Run the Agrifin WFP ETL pipeline.")
    parser.add_argument(
        "--full",
        action="store_true",
        help=(
            "Load the full CSV; this is only accepted when food_prices is empty. "
            "Otherwise, the loader refuses to duplicate existing rows."
        ),
    )
    args = parser.parse_args()
    run_pipeline(incremental=not args.full)


if __name__ == "__main__":
    main()
