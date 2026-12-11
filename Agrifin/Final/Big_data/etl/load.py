import json
from collections.abc import Callable
from datetime import date, datetime
from decimal import Decimal

import oracledb
import pandas as pd

from .config import get_connection
from .transform import transform_wfp_csv

DEFAULT_BATCH_SIZE = 1000

_BULK_INSERT_PRICE_BLOCK = r"""
DECLARE
    e_bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

    TYPE t_number_tab IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    TYPE t_date_tab IS TABLE OF DATE INDEX BY PLS_INTEGER;
    TYPE t_price_flag_tab IS TABLE OF VARCHAR2(30) INDEX BY PLS_INTEGER;
    TYPE t_price_type_tab IS TABLE OF VARCHAR2(20) INDEX BY PLS_INTEGER;

    l_source_row_ids t_number_tab;
    l_market_ids t_number_tab;
    l_commodity_ids t_number_tab;
    l_price_dates t_date_tab;
    l_price_rwf_values t_number_tab;
    l_price_usd_values t_number_tab;
    l_price_flags t_price_flag_tab;
    l_price_types t_price_type_tab;
    l_error_index PLS_INTEGER;
    l_error_code PLS_INTEGER;
    l_error_message VARCHAR2(500);
    l_rejected_count PLS_INTEGER := 0;
BEGIN
    SELECT
        j.source_row_id,
        j.market_id,
        j.commodity_id,
        TO_DATE(j.price_date_text, 'YYYY-MM-DD'),
        TO_NUMBER(
            j.price_rwf_text,
            '999999999999D999999',
            'NLS_NUMERIC_CHARACTERS=''.,'''
        ),
        CASE
            WHEN j.price_usd_text IS NULL THEN NULL
            ELSE TO_NUMBER(
                j.price_usd_text,
                '999999999999D999999',
                'NLS_NUMERIC_CHARACTERS=''.,'''
            )
        END,
        j.price_flag,
        j.price_type
    BULK COLLECT INTO
        l_source_row_ids,
        l_market_ids,
        l_commodity_ids,
        l_price_dates,
        l_price_rwf_values,
        l_price_usd_values,
        l_price_flags,
        l_price_types
    FROM JSON_TABLE(
        :payload,
        '$[*]' COLUMNS (
            source_row_id NUMBER PATH '$.source_row_id',
            market_id NUMBER PATH '$.market_id',
            commodity_id NUMBER PATH '$.commodity_id',
            price_date_text VARCHAR2(10) PATH '$.price_date',
            price_rwf_text VARCHAR2(40) PATH '$.price_rwf',
            price_usd_text VARCHAR2(40) PATH '$.price_usd',
            price_flag VARCHAR2(30) PATH '$.price_flag',
            price_type VARCHAR2(20) PATH '$.price_type'
        )
    ) j;

    IF l_market_ids.COUNT > 0 THEN
        FORALL i IN 1 .. l_market_ids.COUNT SAVE EXCEPTIONS
            INSERT INTO food_prices (
                market_id,
                commodity_id,
                price_date,
                price_rwf,
                price_usd,
                price_flag,
                price_type
            )
            VALUES (
                l_market_ids(i),
                l_commodity_ids(i),
                l_price_dates(i),
                l_price_rwf_values(i),
                l_price_usd_values(i),
                l_price_flags(i),
                l_price_types(i)
            );
    END IF;

    :rejected_count := l_rejected_count;
EXCEPTION
    WHEN e_bulk_errors THEN
        FOR error_number IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
            l_error_index := SQL%BULK_EXCEPTIONS(error_number).ERROR_INDEX;
            l_error_code := SQL%BULK_EXCEPTIONS(error_number).ERROR_CODE;
            l_error_message := SQLERRM(-l_error_code);
            INSERT INTO price_outliers_log (
                price_id,
                source_row_id,
                flag_reason
            )
            VALUES (
                NULL,
                l_source_row_ids(l_error_index),
                'Database rejected price row: '
                    || SUBSTR(l_error_message, 1, 470)
            );
            l_rejected_count := l_rejected_count + 1;
        END LOOP;
        :rejected_count := l_rejected_count;
END;
"""

_MERGE_PROVINCES = """
MERGE INTO provinces target
USING (SELECT :province_name AS province_name FROM dual) source
ON (target.province_name = source.province_name)
WHEN NOT MATCHED THEN
    INSERT (province_name) VALUES (source.province_name)
"""

_MERGE_DISTRICTS = """
MERGE INTO districts target
USING (
    SELECT :district_name AS district_name, :province_id AS province_id
    FROM dual
) source
ON (
    target.district_name = source.district_name
    AND target.province_id = source.province_id
)
WHEN NOT MATCHED THEN
    INSERT (district_name, province_id)
    VALUES (source.district_name, source.province_id)
"""

_MERGE_MARKETS = """
MERGE INTO markets target
USING (
    SELECT
        :market_id AS market_id,
        :market_name AS market_name,
        :district_id AS district_id,
        :latitude AS latitude,
        :longitude AS longitude
    FROM dual
) source
ON (target.market_id = source.market_id)
WHEN MATCHED THEN UPDATE SET
    target.market_name = source.market_name,
    target.district_id = source.district_id,
    target.latitude = source.latitude,
    target.longitude = source.longitude
WHEN NOT MATCHED THEN
    INSERT (market_id, market_name, district_id, latitude, longitude)
    VALUES (
        source.market_id,
        source.market_name,
        source.district_id,
        source.latitude,
        source.longitude
    )
"""

_MERGE_CATEGORIES = """
MERGE INTO commodity_categories target
USING (SELECT :category_name AS category_name FROM dual) source
ON (target.category_name = source.category_name)
WHEN NOT MATCHED THEN
    INSERT (category_name) VALUES (source.category_name)
"""

_MERGE_COMMODITIES = """
MERGE INTO commodities target
USING (
    SELECT
        :commodity_id AS commodity_id,
        :commodity_name AS commodity_name,
        :category_id AS category_id,
        :unit AS unit,
        :unit_type AS unit_type,
        :is_non_comparable AS is_non_comparable
    FROM dual
) source
ON (target.commodity_id = source.commodity_id)
WHEN MATCHED THEN UPDATE SET
    target.commodity_name = source.commodity_name,
    target.category_id = source.category_id,
    target.unit = source.unit,
    target.unit_type = source.unit_type,
    target.is_non_comparable = source.is_non_comparable
WHEN NOT MATCHED THEN
    INSERT (
        commodity_id,
        commodity_name,
        category_id,
        unit,
        unit_type,
        is_non_comparable
    )
    VALUES (
        source.commodity_id,
        source.commodity_name,
        source.category_id,
        source.unit,
        source.unit_type,
        source.is_non_comparable
    )
"""

_INSERT_SCREENING_FLAG = """
INSERT INTO price_outliers_log (price_id, source_row_id, flag_reason)
VALUES (:price_id, :source_row_id, :flag_reason)
"""

_MERGE_RAW_WFP_PRICE = """
MERGE INTO wfp_raw_prices target
USING (
    SELECT
        :source_file_name AS source_file_name,
        :source_file_hash AS source_file_hash,
        :source_row_id AS source_row_id,
        :raw_date AS raw_date,
        :raw_admin1 AS raw_admin1,
        :raw_admin2 AS raw_admin2,
        :raw_market AS raw_market,
        :raw_market_id AS raw_market_id,
        :raw_latitude AS raw_latitude,
        :raw_longitude AS raw_longitude,
        :raw_category AS raw_category,
        :raw_commodity AS raw_commodity,
        :raw_commodity_id AS raw_commodity_id,
        :raw_unit AS raw_unit,
        :raw_priceflag AS raw_priceflag,
        :raw_pricetype AS raw_pricetype,
        :raw_currency AS raw_currency,
        :raw_price AS raw_price,
        :raw_usdprice AS raw_usdprice
    FROM dual
) source
ON (
    target.source_file_name = source.source_file_name
    AND target.source_file_hash = source.source_file_hash
    AND target.source_row_id = source.source_row_id
)
WHEN NOT MATCHED THEN
    INSERT (
        source_file_name,
        source_file_hash,
        source_row_id,
        raw_date,
        raw_admin1,
        raw_admin2,
        raw_market,
        raw_market_id,
        raw_latitude,
        raw_longitude,
        raw_category,
        raw_commodity,
        raw_commodity_id,
        raw_unit,
        raw_priceflag,
        raw_pricetype,
        raw_currency,
        raw_price,
        raw_usdprice
    )
    VALUES (
        source.source_file_name,
        source.source_file_hash,
        source.source_row_id,
        source.raw_date,
        source.raw_admin1,
        source.raw_admin2,
        source.raw_market,
        source.raw_market_id,
        source.raw_latitude,
        source.raw_longitude,
        source.raw_category,
        source.raw_commodity,
        source.raw_commodity_id,
        source.raw_unit,
        source.raw_priceflag,
        source.raw_pricetype,
        source.raw_currency,
        source.raw_price,
        source.raw_usdprice
    )
"""

_RAW_WFP_COLUMNS = (
    "source_file_name",
    "source_file_hash",
    "source_row_id",
    "raw_date",
    "raw_admin1",
    "raw_admin2",
    "raw_market",
    "raw_market_id",
    "raw_latitude",
    "raw_longitude",
    "raw_category",
    "raw_commodity",
    "raw_commodity_id",
    "raw_unit",
    "raw_priceflag",
    "raw_pricetype",
    "raw_currency",
    "raw_price",
    "raw_usdprice",
)

_MERGE_RAW_WFP_MARKET = """
MERGE INTO wfp_raw_markets target
USING (
    SELECT
        :source_file_name AS source_file_name,
        :source_file_hash AS source_file_hash,
        :source_row_id AS source_row_id,
        :raw_market_id AS raw_market_id,
        :raw_market AS raw_market,
        :raw_countryiso3 AS raw_countryiso3,
        :raw_admin1 AS raw_admin1,
        :raw_admin2 AS raw_admin2,
        :raw_latitude AS raw_latitude,
        :raw_longitude AS raw_longitude
    FROM dual
) source
ON (
    target.source_file_name = source.source_file_name
    AND target.source_file_hash = source.source_file_hash
    AND target.source_row_id = source.source_row_id
)
WHEN NOT MATCHED THEN
    INSERT (
        source_file_name,
        source_file_hash,
        source_row_id,
        raw_market_id,
        raw_market,
        raw_countryiso3,
        raw_admin1,
        raw_admin2,
        raw_latitude,
        raw_longitude
    )
    VALUES (
        source.source_file_name,
        source.source_file_hash,
        source.source_row_id,
        source.raw_market_id,
        source.raw_market,
        source.raw_countryiso3,
        source.raw_admin1,
        source.raw_admin2,
        source.raw_latitude,
        source.raw_longitude
    )
"""

_MERGE_TRANSFORM_ERROR = """
MERGE INTO wfp_transform_errors target
USING (
    SELECT
        :source_type AS source_type,
        :source_file_name AS source_file_name,
        :source_file_hash AS source_file_hash,
        :source_row_id AS source_row_id,
        :error_reason AS error_reason
    FROM dual
) source
ON (
    target.source_type = source.source_type
    AND target.source_file_name = source.source_file_name
    AND target.source_file_hash = source.source_file_hash
    AND target.source_row_id = source.source_row_id
)
WHEN MATCHED THEN UPDATE SET
    target.error_reason = source.error_reason,
    target.logged_at = SYSTIMESTAMP
WHEN NOT MATCHED THEN INSERT (
    source_type, source_file_name, source_file_hash, source_row_id,
    error_reason, logged_at
) VALUES (
    source.source_type, source.source_file_name, source.source_file_hash,
    source.source_row_id, source.error_reason, SYSTIMESTAMP
)
"""

_RAW_WFP_MARKET_COLUMNS = (
    "source_file_name",
    "source_file_hash",
    "source_row_id",
    "raw_market_id",
    "raw_market",
    "raw_countryiso3",
    "raw_admin1",
    "raw_admin2",
    "raw_latitude",
    "raw_longitude",
)


def _batches(frame: pd.DataFrame, batch_size: int):
    for start in range(0, len(frame), batch_size):
        yield frame.iloc[start : start + batch_size]


def _merge_dimensions(cursor: oracledb.Cursor, tables: dict[str, pd.DataFrame]) -> None:
    provinces = [
        {"province_name": str(name)}
        for name in tables["provinces"]["province_name"]
    ]
    if provinces:
        cursor.executemany(_MERGE_PROVINCES, provinces)

    cursor.execute("SELECT province_id, province_name FROM provinces")
    province_ids = {name: int(province_id) for province_id, name in cursor.fetchall()}

    districts = []
    for district_name, province_name in tables["districts"][
        ["district_name", "province_name"]
    ].itertuples(index=False, name=None):
        if province_name not in province_ids:
            raise RuntimeError(f"Province was not available after merge: {province_name}")
        districts.append(
            {
                "district_name": str(district_name),
                "province_id": province_ids[province_name],
            }
        )
    if districts:
        cursor.executemany(_MERGE_DISTRICTS, districts)

    cursor.execute(
        """
        SELECT d.district_id, d.district_name, p.province_name
        FROM districts d
        JOIN provinces p ON p.province_id = d.province_id
        """
    )
    district_ids = {
        (district_name, province_name): int(district_id)
        for district_id, district_name, province_name in cursor.fetchall()
    }

    markets = []
    for market_id, market_name, district_name, province_name, latitude, longitude in (
        tables["markets"].itertuples(index=False, name=None)
    ):
        district_key = (district_name, province_name)
        if district_key not in district_ids:
            raise RuntimeError(f"District was not available after merge: {district_key}")
        markets.append(
            {
                "market_id": int(market_id),
                "market_name": str(market_name),
                "district_id": district_ids[district_key],
                "latitude": None if pd.isna(latitude) else float(latitude),
                "longitude": None if pd.isna(longitude) else float(longitude),
            }
        )
    if markets:
        cursor.executemany(_MERGE_MARKETS, markets)

    categories = [
        {"category_name": str(name)}
        for name in tables["commodity_categories"]["category_name"]
    ]
    if categories:
        cursor.executemany(_MERGE_CATEGORIES, categories)

    cursor.execute(
        "SELECT category_id, category_name FROM commodity_categories"
    )
    category_ids = {
        name: int(category_id) for category_id, name in cursor.fetchall()
    }

    commodities = []
    for (
        commodity_id,
        commodity_name,
        category_name,
        unit,
        unit_type,
        is_non_comparable,
    ) in tables["commodities"].itertuples(index=False, name=None):
        if category_name not in category_ids:
            raise RuntimeError(
                f"Commodity category was not available after merge: {category_name}"
            )
        commodities.append(
            {
                "commodity_id": int(commodity_id),
                "commodity_name": str(commodity_name),
                "category_id": category_ids[category_name],
                "unit": str(unit),
                "unit_type": str(unit_type),
                "is_non_comparable": str(is_non_comparable),
            }
        )
    if commodities:
        cursor.executemany(_MERGE_COMMODITIES, commodities)


def _serialize_price_batch(batch: pd.DataFrame) -> str:
    payload_rows = []
    columns = [
        "source_row_id",
        "market_id",
        "commodity_id",
        "price_date",
        "price_rwf",
        "price_usd",
        "price_flag",
        "price_type",
    ]
    for (
        source_row_id,
        market_id,
        commodity_id,
        price_date,
        price_rwf,
        price_usd,
        price_flag,
        price_type,
    ) in batch[columns].itertuples(index=False, name=None):
        if isinstance(price_date, datetime):
            price_date = price_date.date()
        if not isinstance(price_date, date):
            raise TypeError("Transformed price_date values must be Python dates.")
        if not isinstance(price_rwf, Decimal):
            raise TypeError("Transformed price_rwf values must be Decimal.")
        if price_usd is not None and not isinstance(price_usd, Decimal):
            raise TypeError("Transformed price_usd values must be Decimal or None.")

        payload_rows.append(
            {
                "source_row_id": int(source_row_id),
                "market_id": int(market_id),
                "commodity_id": int(commodity_id),
                "price_date": price_date.isoformat(),
                "price_rwf": format(price_rwf, "f"),
                "price_usd": (
                    None if price_usd is None else format(price_usd, "f")
                ),
                "price_flag": str(price_flag),
                "price_type": str(price_type),
            }
        )
    return json.dumps(payload_rows, separators=(",", ":"))


def _serialize_raw_batch(batch: pd.DataFrame) -> list[dict[str, object]]:
    missing_columns = set(_RAW_WFP_COLUMNS) - set(batch.columns)
    if missing_columns:
        raise ValueError(
            f"Raw WFP rows are missing columns: {', '.join(sorted(missing_columns))}"
        )

    records = []
    for row in batch[list(_RAW_WFP_COLUMNS)].itertuples(index=False, name=None):
        record = {}
        for column, value in zip(_RAW_WFP_COLUMNS, row):
            if column == "source_row_id":
                record[column] = int(value)
            else:
                record[column] = None if pd.isna(value) else str(value)
        records.append(record)
    return records


def _serialize_raw_market_batch(
    batch: pd.DataFrame,
) -> list[dict[str, object]]:
    missing_columns = set(_RAW_WFP_MARKET_COLUMNS) - set(batch.columns)
    if missing_columns:
        raise ValueError(
            "Raw WFP market rows are missing columns: "
            + ", ".join(sorted(missing_columns))
        )

    records = []
    for row in batch[list(_RAW_WFP_MARKET_COLUMNS)].itertuples(
        index=False, name=None
    ):
        record = {}
        for column, value in zip(_RAW_WFP_MARKET_COLUMNS, row):
            if column == "source_row_id":
                record[column] = int(value)
            else:
                record[column] = None if pd.isna(value) else str(value)
        records.append(record)
    return records


def _merge_raw_snapshot(
    cursor: oracledb.Cursor,
    rows: pd.DataFrame,
    batch_size: int,
    *,
    table_name: str,
    merge_sql: str,
    serializer: Callable[[pd.DataFrame], list[dict[str, object]]],
) -> int:
    if rows.empty:
        return 0

    file_names = rows["source_file_name"].drop_duplicates().tolist()
    file_hashes = rows["source_file_hash"].drop_duplicates().tolist()
    if len(file_names) != 1 or len(file_hashes) != 1:
        raise ValueError("A raw WFP load must contain exactly one source file snapshot.")

    source_file_name = str(file_names[0])
    source_file_hash = str(file_hashes[0])
    expected_count = len(rows)
    cursor.execute(
        f"""
        SELECT COUNT(*)
        FROM {table_name}
        WHERE source_file_name = :source_file_name
          AND source_file_hash = :source_file_hash
        """,
        {
            "source_file_name": source_file_name,
            "source_file_hash": source_file_hash,
        },
    )
    existing_count = int(cursor.fetchone()[0])
    if existing_count > expected_count:
        raise RuntimeError(
            f"Raw WFP snapshot row count in {table_name} exceeds the source CSV."
        )
    if existing_count == expected_count:
        return 0

    for batch in _batches(rows, batch_size):
        records = serializer(batch)
        if records:
            cursor.executemany(merge_sql, records)

    cursor.execute(
        f"""
        SELECT COUNT(*)
        FROM {table_name}
        WHERE source_file_name = :source_file_name
          AND source_file_hash = :source_file_hash
        """,
        {
            "source_file_name": source_file_name,
            "source_file_hash": source_file_hash,
        },
    )
    loaded_count = int(cursor.fetchone()[0])
    if loaded_count != expected_count:
        raise RuntimeError(
            f"Raw WFP snapshot in {table_name} is incomplete: "
            f"expected {expected_count}, found {loaded_count}."
        )
    return loaded_count - existing_count


def _merge_raw_prices(
    cursor: oracledb.Cursor, raw_rows: pd.DataFrame, batch_size: int
) -> int:
    return _merge_raw_snapshot(
        cursor,
        raw_rows,
        batch_size,
        table_name="wfp_raw_prices",
        merge_sql=_MERGE_RAW_WFP_PRICE,
        serializer=_serialize_raw_batch,
    )


def _merge_raw_markets(
    cursor: oracledb.Cursor, raw_rows: pd.DataFrame, batch_size: int
) -> int:
    return _merge_raw_snapshot(
        cursor,
        raw_rows,
        batch_size,
        table_name="wfp_raw_markets",
        merge_sql=_MERGE_RAW_WFP_MARKET,
        serializer=_serialize_raw_market_batch,
    )


def _merge_transform_errors(
    cursor: oracledb.Cursor, errors: pd.DataFrame, batch_size: int
) -> int:
    for batch in _batches(errors, batch_size):
        records = [
            {
                "source_type": str(source_type),
                "source_file_name": str(source_file_name),
                "source_file_hash": str(source_file_hash),
                "source_row_id": int(source_row_id),
                "error_reason": str(error_reason),
            }
            for (
                source_type,
                source_file_name,
                source_file_hash,
                source_row_id,
                error_reason,
            ) in batch.itertuples(index=False, name=None)
        ]
        if records:
            cursor.executemany(_MERGE_TRANSFORM_ERROR, records)
    return len(errors)


def _insert_price_batch(
    cursor: oracledb.Cursor, batch: pd.DataFrame
) -> int:
    payload = _serialize_price_batch(batch)
    cursor.setinputsizes(payload=oracledb.DB_TYPE_CLOB)
    rejected_count_var = cursor.var(oracledb.DB_TYPE_NUMBER)
    cursor.execute(
        _BULK_INSERT_PRICE_BLOCK,
        {"payload": payload, "rejected_count": rejected_count_var},
    )
    return int(rejected_count_var.getvalue() or 0)


def _insert_screening_flags(
    cursor: oracledb.Cursor, flags: pd.DataFrame, batch_size: int
) -> None:
    for batch in _batches(flags, batch_size):
        records = [
            {
                "price_id": None if pd.isna(price_id) else int(price_id),
                "source_row_id": int(source_row_id),
                "flag_reason": str(flag_reason),
            }
            for price_id, source_row_id, flag_reason in batch.itertuples(
                index=False, name=None
            )
        ]
        if records:
            cursor.executemany(_INSERT_SCREENING_FLAG, records)


def load_transformed_data(
    connection: oracledb.Connection,
    tables: dict[str, pd.DataFrame],
    batch_size: int = DEFAULT_BATCH_SIZE,
    *,
    allow_incremental: bool = False,
) -> dict[str, int]:
    """Load WFP data transactionally; incremental batches must be newer than the DB."""
    if batch_size < 1:
        raise ValueError("batch_size must be greater than zero.")

    price_rows = tables["food_prices"]
    raw_rows = tables["wfp_raw_prices"]
    raw_market_rows = tables["wfp_raw_markets"]
    screening_flags = tables["price_outliers_log"]
    transform_errors = tables["transform_errors"]
    if price_rows.empty and raw_rows.empty and raw_market_rows.empty:
        raise ValueError("There are no raw or normalized WFP rows to load.")
    if price_rows.empty and not screening_flags.empty:
        raise ValueError("Screening flags cannot be loaded without price rows.")

    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT MAX(price_date) FROM food_prices")
            existing_max_date = cursor.fetchone()[0]
            if existing_max_date is not None and not allow_incremental:
                raise RuntimeError(
                    "food_prices already contains rows; refusing to duplicate the WFP load."
                )
            if existing_max_date is not None and not price_rows.empty:
                if isinstance(existing_max_date, datetime):
                    existing_max_date = existing_max_date.date()
                incoming_dates = price_rows["price_date"].map(
                    lambda value: value.date()
                    if isinstance(value, datetime)
                    else value
                )
                if not incoming_dates.map(
                    lambda value: isinstance(value, date)
                    and value > existing_max_date
                ).all():
                    raise RuntimeError(
                        "Incremental price rows must all be later than the "
                        "latest price_date already loaded."
                    )

            raw_rows_loaded = _merge_raw_prices(cursor, raw_rows, batch_size)
            raw_market_rows_loaded = _merge_raw_markets(
                cursor, raw_market_rows, batch_size
            )
            transform_errors_logged = _merge_transform_errors(
                cursor, transform_errors, batch_size
            )
            _merge_dimensions(cursor, tables)

            database_rejections = 0
            if not price_rows.empty:
                for batch in _batches(price_rows, batch_size):
                    database_rejections += _insert_price_batch(cursor, batch)

            _insert_screening_flags(cursor, screening_flags, batch_size)

        connection.commit()
    except Exception:
        connection.rollback()
        raise

    return {
        "raw_rows": raw_rows_loaded,
        "raw_market_rows": raw_market_rows_loaded,
        "price_rows": len(price_rows) - database_rejections,
        "screening_flags": len(screening_flags),
        "database_rejections": database_rejections,
        "transform_errors": transform_errors_logged,
    }


def main() -> None:
    tables = transform_wfp_csv()
    connection = get_connection()
    try:
        result = load_transformed_data(connection, tables)
    finally:
        connection.close()

    print(f"Inserted price rows: {result['price_rows']:,}")
    print(f"Preserved raw source rows: {result['raw_rows']:,}")
    print(f"Preserved raw market rows: {result['raw_market_rows']:,}")
    print(f"Screening flags recorded: {result['screening_flags']:,}")
    print(f"Database rejections logged: {result['database_rejections']:,}")
    print(f"Transformation rejections logged: {result['transform_errors']:,}")


if __name__ == "__main__":
    main()
