
import csv
import oracledb

from pathlib import Path
from getpass import getpass

BASE_DIR = Path(__file__).resolve().parents[1]
RAW_DIR = BASE_DIR / "data" / "raw"
PROCESSED_DIR = BASE_DIR / "data" / "processed"

BATCH_SIZE = 5000

QUALIFIERS = {
    "EQ": "EXACT",
    "GE": "AT_LEAST",
    "GT": "MORE_THAN",
    "LT": "LESS_THAN",
    "APPROX": "APPROXIMATE"
}

WEATHER_COLUMNS = [
    "district",
    "time",
    "temperature_2m",
    "relative_humidity_2m",
    "rain",
    "wind_speed_10m",
    "wind_direction_10m",
    "wind_gusts_10m",
    "surface_pressure",
    "weather_code",
    "latitude",
    "longitude"
]

METHANE_COLUMNS = [
    "depth_m",
    "pch4_mbar",
    "ch4_mmol_l",
    "ch4_percentage",
    "measurement_date",
    "source_name",
    "source_url",
    "notes"
]

ENFORCEMENT_COLUMNS = [
    "district_name",
    "geographic_scope",
    "period_label",
    "period_start",
    "period_end",
    "metric_name",
    "metric_value",
    "unit",
    "value_qualifier",
    "source_name",
    "source_url",
    "source_page",
    "notes"
]

PRODUCTION_COLUMNS = [
    "district_name",
    "species_name",
    "geographic_scope",
    "period_label",
    "period_start",
    "period_end",
    "production_tonnes",
    "value_qualifier",
    "source_name",
    "source_url",
    "source_page",
    "notes"
]


def map_statistics(row, production=False):

    notes = (
        f"{row.get('notes', '')}; "
        f"Period type: {row['period_type']}; "
        f"Publication date: {row['publication_date']}; "
        f"Original metric: {row['metric']}; "
        f"Original unit: {row['unit']}"
    )

    result = {
        "district_name": None,
        "geographic_scope": row["scope"],
        "period_label": row["period"],
        "period_start": None,
        "period_end": None,
        "value_qualifier": QUALIFIERS.get(
            row["comparison"], row["comparison"]
        ),
        "source_name": row["source"],
        "source_url": row["source_url"],
        "source_page": row["source_page"],
        "notes": notes
    }

    if production:
        result["species_name"] = (
            "Lake Kivu Sardine"
            if row["metric"] == "sardine_monthly_collection"
            else None
        )
        result["production_tonnes"] = row["value"]
    else:
        result["metric_name"] = row["metric"]
        result["metric_value"] = row["value"]
        result["unit"] = row["unit"]

    return result


def load_dataset(
    connection,
    dataset_name,
    file_path,
    table_name,
    columns,
    transform=None
):

    if not file_path.exists():
        raise FileNotFoundError(file_path)

    cursor = connection.cursor()
    source_file = str(file_path.relative_to(BASE_DIR))

    # Prevent accidental repeated imports.
    cursor.execute("""
        SELECT COUNT(*)
        FROM data_load_log
        WHERE dataset_name = :1
          AND source_file = :2
          AND status IN ('RUNNING', 'COMPLETED')
    """, [dataset_name, source_file])

    if cursor.fetchone()[0] > 0:
        print(f"\n{dataset_name}: Existing load found. Skipped.")
        cursor.close()
        return

    load_id_var = cursor.var(oracledb.DB_TYPE_NUMBER)

    cursor.execute("""
        INSERT INTO data_load_log (
            dataset_name,
            source_file,
            status
        )
        VALUES (:1, :2, 'RUNNING')
        RETURNING load_id INTO :3
    """, [dataset_name, source_file, load_id_var])

    load_id = int(load_id_var.getvalue()[0])

    connection.commit()

    all_columns = ["load_id"] + columns

    placeholders = ", ".join(
        f":{i}"
        for i in range(1, len(all_columns) + 1)
    )

    insert_sql = f"""
        INSERT INTO {table_name}
        ({", ".join(all_columns)})
        VALUES ({placeholders})
    """

    total = 0
    batch = []

    print("\n" + "-" * 50)
    print(f"Loading: {dataset_name}")
    print(f"Target: {table_name}")
    print(f"Load ID: {load_id}")

    try:

        with file_path.open(
            "r",
            encoding="utf-8-sig",
            newline=""
        ) as file:

            reader = csv.DictReader(file)

            if not reader.fieldnames:
                raise ValueError("CSV header is missing")

            if transform is None:
                missing = set(columns) - set(reader.fieldnames)

                if missing:
                    raise ValueError(
                        f"Missing CSV columns: {missing}"
                    )

            for row in reader:

                if transform:
                    row = transform(row)

                values = [load_id] + [
                    row.get(column) or None
                    for column in columns
                ]

                batch.append(tuple(values))

                if len(batch) >= BATCH_SIZE:

                    cursor.executemany(insert_sql, batch)

                    total += len(batch)
                    batch.clear()

                    print(f"Staged: {total:,} records")

            if batch:

                cursor.executemany(insert_sql, batch)
                total += len(batch)

        # Keep the load RUNNING until PL/SQL validation finishes.
        cursor.execute("""
            UPDATE data_load_log
            SET total_records = :1
            WHERE load_id = :2
        """, [total, load_id])

        connection.commit()

        print(f"Successfully staged: {total:,} records")
        print("Awaiting PL/SQL validation")

    except Exception as error:

        connection.rollback()

        cursor.execute("""
            UPDATE data_load_log
            SET status = 'FAILED',
                completed_at = SYSTIMESTAMP,
                error_message = :1
            WHERE load_id = :2
        """, [str(error)[:2000], load_id])

        connection.commit()
        raise

    finally:
        cursor.close()


def main():

    print("=" * 50)
    print("KIVUGUARD RWANDA")
    print("Oracle Bulk Data Import")
    print("=" * 50)

    password = getpass("Enter KivuGuard database password: ")

    with oracledb.connect(
        user="kivuguard",
        password=password,
        dsn="localhost:1521/XEPDB1"
    ) as connection:

        load_dataset(
            connection,
            "Historical Weather",
            RAW_DIR / "lake_kivu_weather.csv",
            "stg_historical_weather",
            WEATHER_COLUMNS
        )

        load_dataset(
            connection,
            "Methane Measurements",
            PROCESSED_DIR / "methane_readings.csv",
            "stg_methane",
            METHANE_COLUMNS
        )

        load_dataset(
            connection,
            "Illegal Fishing Statistics",
            PROCESSED_DIR / "illegal_fishing_statistics.csv",
            "stg_enforcement_statistics",
            ENFORCEMENT_COLUMNS,
            map_statistics
        )

        load_dataset(
            connection,
            "Fish Production",
            PROCESSED_DIR / "fish_production.csv",
            "stg_fish_production",
            PRODUCTION_COLUMNS,
            lambda row: map_statistics(row, production=True)
        )

    print("\n" + "=" * 50)
    print("STAGING IMPORT FINISHED")
    print("=" * 50)


if __name__ == "__main__":
    main()
