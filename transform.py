#!/usr/bin/env python3
"""Profile EICV7 CSV files and load them into Oracle analysis tables."""

import argparse
import csv
import os
import re
import sys
from dataclasses import dataclass, field
from decimal import Decimal, InvalidOperation
from pathlib import Path
from typing import Optional, Sequence


BATCH_SIZE = 1000
IDENTIFIER_PATTERN = re.compile(r"[A-Z][A-Z0-9_]{0,29}\Z")
TABLE_MAPPINGS = (
    ("poverty", "EICV7_POVERTY"),
    ("household", "EICV7_HOUSEHOLD"),
    ("person", "EICV7_PERSON"),
    ("access_to_services", "EICV7_SERVICES"),
)


@dataclass
class Column:
    name: str
    numeric: bool = True
    has_value: bool = False


@dataclass
class CsvSchema:
    path: Path
    table_name: str
    columns: list[Column] = field(default_factory=list)
    row_count: int = 0

    @property
    def numeric_column_count(self) -> int:
        return sum(column.numeric for column in self.columns)


def table_name_for(path: Path) -> str:
    filename = path.name.lower()
    for marker, table_name in TABLE_MAPPINGS:
        if marker in filename:
            return table_name
    raise ValueError(f"No Oracle table mapping for CSV file: {path.name}")


def open_csv(path: Path):
    return path.open("r", encoding="utf-8-sig", newline="")


def is_oracle_number(value: str) -> bool:
    try:
        number = Decimal(value)
    except InvalidOperation:
        return False
    return number.is_finite() and len(number.as_tuple().digits) <= 38


def inspect_csv(path: Path) -> CsvSchema:
    schema = CsvSchema(path=path, table_name=table_name_for(path))
    with open_csv(path) as source:
        reader = csv.reader(source, strict=True)
        try:
            header = next(reader)
        except StopIteration as error:
            raise ValueError(f"CSV has no header: {path}") from error

        if not header:
            raise ValueError(f"CSV has no columns: {path}")

        for raw_name in header:
            name = raw_name.strip().upper()
            if not IDENTIFIER_PATTERN.fullmatch(name):
                raise ValueError(f"Invalid Oracle column name {raw_name!r} in {path.name}")
            if name == "SOURCE_ROW":
                raise ValueError(f"CSV header conflicts with generated SOURCE_ROW column: {path.name}")
            if any(column.name == name for column in schema.columns):
                raise ValueError(f"Duplicate CSV column after normalization: {name} in {path.name}")
            schema.columns.append(Column(name))

        for row in reader:
            schema.row_count += 1
            validate_row_width(path, schema.row_count, len(schema.columns), len(row))
            for column, raw_value in zip(schema.columns, row):
                value = raw_value.strip()
                if not value:
                    continue
                column.has_value = True
                if column.numeric and not is_oracle_number(value):
                    column.numeric = False
                if len(raw_value) > 4000:
                    raise ValueError(
                        f"Value exceeds Oracle's VARCHAR2(4000 CHAR) limit in "
                        f"{path.name}, data row {schema.row_count}"
                    )

    for column in schema.columns:
        column.numeric = column.numeric and column.has_value
    return schema


def validate_row_width(path: Path, row_number: int, expected: int, actual: int) -> None:
    if actual != expected:
        raise ValueError(
            f"CSV row width mismatch in {path.name}, data row {row_number}: "
            f"expected {expected} fields, found {actual}"
        )


def list_csv_files(input_directory: Path) -> list[Path]:
    if not input_directory.is_dir():
        raise ValueError(f"CSV input directory does not exist: {input_directory.resolve()}")
    files = sorted(
        path for path in input_directory.iterdir()
        if path.is_file() and path.suffix.lower() == ".csv"
    )
    if not files:
        raise ValueError(f"No CSV files found in {input_directory.resolve()}")
    return files


def table_exists(connection, table_name: str) -> bool:
    with connection.cursor() as cursor:
        cursor.execute(
            "SELECT COUNT(*) FROM USER_TABLES WHERE TABLE_NAME = :table_name",
            table_name=table_name,
        )
        return cursor.fetchone()[0] > 0


def ensure_audit_table(connection) -> None:
    if table_exists(connection, "EICV7_LOAD_AUDIT"):
        return
    with connection.cursor() as cursor:
        cursor.execute(
            "CREATE TABLE EICV7_LOAD_AUDIT ("
            "SOURCE_TABLE VARCHAR2(30) PRIMARY KEY, "
            "SOURCE_FILE VARCHAR2(255) NOT NULL, "
            "ROWS_LOADED NUMBER(15,0) NOT NULL, "
            "LOADED_AT TIMESTAMP WITH TIME ZONE NOT NULL)"
        )


def create_data_table(connection, table_name: str, columns: Sequence[Column]) -> None:
    definitions = ["SOURCE_ROW NUMBER(12,0) NOT NULL"]
    for column in columns:
        data_type = "NUMBER" if column.numeric else "VARCHAR2(4000 CHAR)"
        definitions.append(f"{column.name} {data_type}")
    with connection.cursor() as cursor:
        cursor.execute(f"CREATE TABLE {table_name} ({', '.join(definitions)})")


def insert_statement(table_name: str, columns: Sequence[Column]) -> str:
    names = ["SOURCE_ROW"] + [column.name for column in columns]
    binds = [f":{index}" for index in range(1, len(names) + 1)]
    return f"INSERT INTO {table_name} ({', '.join(names)}) VALUES ({', '.join(binds)})"


def convert_row(
    row: Sequence[str],
    columns: Sequence[Column],
    row_number: int,
    file_name: str,
) -> tuple:
    values = [row_number]
    for column, raw_value in zip(columns, row):
        value = raw_value.strip()
        if not value:
            values.append(None)
        elif column.numeric:
            if not is_oracle_number(value):
                raise ValueError(
                    f"Numeric column changed during load in {file_name}, "
                    f"data row {row_number}, column {column.name}"
                )
            values.append(Decimal(value))
        else:
            if len(raw_value) > 4000:
                raise ValueError(
                    f"Value exceeds Oracle's VARCHAR2(4000 CHAR) limit in "
                    f"{file_name}, data row {row_number}"
                )
            values.append(raw_value)
    return tuple(values)


def record_audit(connection, table_name: str, file_name: str, row_count: int) -> None:
    with connection.cursor() as cursor:
        cursor.execute(
            "MERGE INTO EICV7_LOAD_AUDIT target "
            "USING (SELECT :table_name AS SOURCE_TABLE FROM DUAL) source "
            "ON (target.SOURCE_TABLE = source.SOURCE_TABLE) "
            "WHEN MATCHED THEN UPDATE SET target.SOURCE_FILE = :file_name, "
            "target.ROWS_LOADED = :row_count, target.LOADED_AT = SYSTIMESTAMP "
            "WHEN NOT MATCHED THEN INSERT "
            "(SOURCE_TABLE, SOURCE_FILE, ROWS_LOADED, LOADED_AT) "
            "VALUES (:table_name, :file_name, :row_count, SYSTIMESTAMP)",
            table_name=table_name,
            file_name=file_name,
            row_count=row_count,
        )


def add_household_index(connection, table_name: str, columns: Sequence[Column]) -> None:
    if any(column.name == "HHID" for column in columns):
        with connection.cursor() as cursor:
            cursor.execute(f"CREATE INDEX {table_name}_HHID_IX ON {table_name} (HHID)")


def load_csv(connection, schema: CsvSchema, replace_existing: bool, batch_size: int) -> None:
    table_name = schema.table_name
    staging_table = f"{table_name}_STG"
    target_exists = table_exists(connection, table_name)
    staging_exists = table_exists(connection, staging_table)

    if target_exists and not replace_existing:
        raise ValueError(f"Table {table_name} already exists. Re-run with --replace to replace it.")
    if staging_exists and not replace_existing:
        raise ValueError(
            f"Staging table {staging_table} already exists. "
            "Inspect it, then use --replace to rebuild it."
        )
    if staging_exists:
        with connection.cursor() as cursor:
            cursor.execute(f"DROP TABLE {staging_table} PURGE")

    create_data_table(connection, staging_table, schema.columns)
    statement = insert_statement(staging_table, schema.columns)
    loaded_rows = 0
    batch = []

    try:
        with open_csv(schema.path) as source, connection.cursor() as cursor:
            reader = csv.reader(source, strict=True)
            header = next(reader, None)
            expected_header = [column.name for column in schema.columns]
            if header is None or [name.strip().upper() for name in header] != expected_header:
                raise ValueError(f"CSV header changed between inspection and load: {schema.path}")

            for row in reader:
                loaded_rows += 1
                validate_row_width(schema.path, loaded_rows, len(schema.columns), len(row))
                batch.append(convert_row(row, schema.columns, loaded_rows, schema.path.name))
                if len(batch) >= batch_size:
                    cursor.executemany(statement, batch)
                    connection.commit()
                    batch.clear()

            if batch:
                cursor.executemany(statement, batch)
                connection.commit()
                batch.clear()

        if loaded_rows != schema.row_count:
            raise ValueError(f"CSV row count changed between inspection and load: {schema.path}")
    except Exception:
        connection.rollback()
        raise

    if target_exists:
        with connection.cursor() as cursor:
            cursor.execute(f"DROP TABLE {table_name} PURGE")
    with connection.cursor() as cursor:
        cursor.execute(f"ALTER TABLE {staging_table} RENAME TO {table_name}")

    add_household_index(connection, table_name, schema.columns)
    record_audit(connection, table_name, schema.path.name, loaded_rows)
    connection.commit()
    print(f"Loaded {loaded_rows:,} rows into {table_name}")


def parse_arguments(arguments: Optional[Sequence[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=Path("csv"), help="folder containing CSV files")
    parser.add_argument("--inspect", action="store_true", help="validate and profile without connecting to Oracle")
    parser.add_argument("--replace", action="store_true", help="replace existing destination and staging tables")
    parser.add_argument("--batch-size", type=int, default=BATCH_SIZE, help="rows per Oracle insert batch")
    options = parser.parse_args(arguments)
    if options.batch_size < 1:
        parser.error("--batch-size must be at least 1")
    return options


def main(arguments: Optional[Sequence[str]] = None) -> int:
    options = parse_arguments(arguments)
    try:
        schemas = [inspect_csv(path) for path in list_csv_files(options.input)]
        for schema in schemas:
            numeric_count = schema.numeric_column_count
            text_count = len(schema.columns) - numeric_count
            print(
                f"{schema.path.name} -> {schema.table_name}: "
                f"{schema.row_count:,} rows, {len(schema.columns)} columns "
                f"({numeric_count} numeric, {text_count} text)"
            )

        if options.inspect:
            return 0

        try:
            import oracledb
        except ImportError as error:
            raise RuntimeError(
                "Oracle driver not installed. Run: python -m pip install -r requirements.txt"
            ) from error

        user = os.environ.get("ORACLE_USER")
        password = os.environ.get("ORACLE_PASSWORD")
        dsn = os.environ.get("ORACLE_DSN")
        if not user or not password or not dsn:
            raise RuntimeError("Set ORACLE_USER, ORACLE_PASSWORD, and ORACLE_DSN environment variables.")

        with oracledb.connect(user=user, password=password, dsn=dsn) as connection:
            ensure_audit_table(connection)
            for schema in schemas:
                load_csv(connection, schema, options.replace, options.batch_size)
        return 0
    except (OSError, ValueError, RuntimeError, csv.Error) as error:
        print(f"Error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
