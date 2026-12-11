
import pandas as pd
import oracledb

from pathlib import Path
from getpass import getpass

# ==========================================
# PUBLIC HEALTH SURVEILLANCE SYSTEM
# FILE: 04_data_import.py
# ==========================================

BASE_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = BASE_DIR / "01_Datasets"

BATCH_SIZE = 5000

# Database connection
HOST = input("Oracle host [172.20.176.1]: ").strip()
HOST = HOST or "172.20.176.1"

PORT = 1521
SERVICE = "XEPDB1"
USERNAME = "phds"

PASSWORD = getpass("Enter PHDS database password: ")

# ==========================================
# DATASET CONFIGURATION
# ==========================================

DATASETS = [
    {
        "file": "WHO-COVID-19-global-daily-data.csv",
        "source": "WHO COVID-19",
        "organization": "WHO",
        "table": "STG_COVID19",
        "columns": {
            "Date_reported": "DATE_REPORTED",
            "Country_code": "COUNTRY_CODE",
            "Country": "COUNTRY",
            "WHO_region": "WHO_REGION",
            "New_cases": "NEW_CASES",
            "Cumulative_cases": "CUMULATIVE_CASES",
            "New_deaths": "NEW_DEATHS",
            "Cumulative_deaths": "CUMULATIVE_DEATHS"
        }
    },
    {
        "file": "IDSR_CASES_SUSP_A0.csv",
        "source": "IDSR Suspected Cases",
        "organization": "Not verified",
        "table": "STG_IDSR",
        "columns": {
            "IndicatorCode": "INDICATOR_CODE",
            "IndicatorName": "INDICATOR_NAME",
            "IndicatorDirectionProgress":
                "INDICATOR_DIRECTION_PROGRESS",
            "SpatialDimType": "SPATIAL_DIM_TYPE",
            "SpatialDim": "SPATIAL_DIM",
            "SpatialDimLong": "SPATIAL_DIM_LONG",
            "ParentLocationCode": "PARENT_LOCATION_CODE",
            "ParentLocation": "PARENT_LOCATION",
            "TimeDimType": "TIME_DIM_TYPE",
            "TimeDim": "TIME_DIM",
            "NumericValue": "NUMERIC_VALUE",
            "NumericType": "NUMERIC_TYPE",
            "ShortValueDisplayLabel":
                "SHORT_VALUE_DISPLAY_LABEL",
            "UnitMult": "UNIT_MULT",
            "UnitDim": "UNIT_DIM",
            "EPI_YEAR": "EPI_YEAR",
            "EPI_WEEK": "EPI_WEEK",
            "EPI_WEEK_ID": "EPI_WEEK_ID",
            "DISEASE": "DISEASE",
            "ADMIN_0": "ADMIN_0",
            "SexDim": "SEX_DIM",
            "AgeDim": "AGE_DIM"
        }
    },
    {
        "file": "cholera_adm0_public.csv",
        "source": "Cholera Surveillance",
        "organization": "Not verified",
        "table": "STG_CHOLERA",
        "columns": {
            "adm0_name": "ADM0_NAME",
            "who_region": "WHO_REGION",
            "iso_3_code": "ISO_3_CODE",
            "first_epiwk": "FIRST_EPIWK",
            "last_epiwk": "LAST_EPIWK",
            "case_total": "CASE_TOTAL",
            "death_total": "DEATH_TOTAL"
        }
    },
    {
        "file": "sub-saharan_health_facilities.xlsx",
        "source": "Sub-Saharan Health Facilities",
        "organization": "Not verified",
        "table": "STG_HEALTH_FACILITIES",
        "columns": {
            "Country": "COUNTRY",
            "Admin1": "ADMIN1",
            "Facility_n": "FACILITY_N",
            "Facility_t": "FACILITY_T",
            "Ownership": "OWNERSHIP",
            "Lat": "LAT",
            "Long": "LONGITUDE",
            "LL_source": "LL_SOURCE"
        }
    }
]


# ==========================================
# READ DATASET
# ==========================================

def read_dataset(file_path):

    if file_path.suffix.lower() == ".csv":
        df = pd.read_csv(
            file_path,
            dtype=str,
            keep_default_na=False,
            low_memory=False
        )

    elif file_path.suffix.lower() == ".xlsx":
        df = pd.read_excel(
            file_path,
            dtype=str,
            keep_default_na=False,
            engine="openpyxl"
        )

    else:
        raise ValueError("Unsupported file format")

    df.columns = df.columns.str.strip()

    return df


# ==========================================
# REGISTER DATA SOURCE
# ==========================================

def register_source(cursor, dataset):

    cursor.execute("""
        SELECT source_id
        FROM data_sources
        WHERE source_name = :name
    """, name=dataset["source"])

    result = cursor.fetchone()

    if result:
        return result[0]

    source_id = cursor.var(oracledb.DB_TYPE_NUMBER)

    cursor.execute("""
        INSERT INTO data_sources (
            source_name,
            organization,
            description
        )
        VALUES (
            :name,
            :organization,
            :description
        )
        RETURNING source_id INTO :source_id
    """, {
        "name": dataset["source"],
        "organization": dataset["organization"],
        "description": dataset["file"],
        "source_id": source_id
    })

    return int(source_id.getvalue()[0])


# ==========================================
# CREATE IMPORT BATCH
# ==========================================

def create_batch(cursor, source_id, file_name, total):

    batch_id = cursor.var(oracledb.DB_TYPE_NUMBER)

    cursor.execute("""
        INSERT INTO import_batches (
            source_id,
            file_name,
            imported_at,
            total_records,
            successful_records,
            rejected_records,
            status
        )
        VALUES (
            :source_id,
            :file_name,
            SYSTIMESTAMP,
            :total,
            0,
            0,
            'PROCESSING'
        )
        RETURNING batch_id INTO :batch_id
    """, {
        "source_id": source_id,
        "file_name": file_name,
        "total": total,
        "batch_id": batch_id
    })

    return int(batch_id.getvalue()[0])


# ==========================================
# IMPORT DATASET
# ==========================================

def import_dataset(connection, dataset):

    file_path = DATA_DIR / dataset["file"]

    print("\n" + "=" * 60)
    print("Dataset:", dataset["file"])

    if not file_path.exists():
        raise FileNotFoundError(file_path)

    df = read_dataset(file_path)

    source_columns = list(dataset["columns"].keys())
    target_columns = list(dataset["columns"].values())

    missing = [
        column for column in source_columns
        if column not in df.columns
    ]

    if missing:
        raise ValueError(f"Missing source columns: {missing}")

    df = df[source_columns]

    total = len(df)

    print(f"Total records: {total:,}")

    with connection.cursor() as cursor:

        # Verify Oracle column names
        cursor.execute("""
            SELECT column_name
            FROM user_tab_columns
            WHERE table_name = :table_name
        """, table_name=dataset["table"])

        existing_columns = {
            row[0] for row in cursor
        }

        required_columns = [
            "BATCH_ID",
            "SOURCE_ROW_NUMBER"
        ] + target_columns

        missing_db = [
            column for column in required_columns
            if column not in existing_columns
        ]

        if missing_db:
            raise ValueError(
                f"Missing Oracle columns: {missing_db}"
            )

        source_id = register_source(cursor, dataset)

        # Prevent repeated imports
        cursor.execute("""
            SELECT COUNT(*)
            FROM import_batches
            WHERE source_id = :source_id
              AND file_name = :file_name
              AND status = 'COMPLETED'
        """, {
            "source_id": source_id,
            "file_name": dataset["file"]
        })

        if cursor.fetchone()[0] > 0:
            connection.rollback()
            print("Dataset already imported. Skipping.")
            return 0

        batch_id = create_batch(
            cursor,
            source_id,
            dataset["file"],
            total
        )

        print("Batch ID:", batch_id)
        print("Target table:", dataset["table"])

        all_columns = ", ".join(required_columns)

        placeholders = ", ".join(
            f":{i + 1}"
            for i in range(len(required_columns))
        )

        sql = f"""
            INSERT INTO {dataset['table']}
            ({all_columns})
            VALUES ({placeholders})
        """

        imported = 0

        for start in range(0, total, BATCH_SIZE):

            chunk = df.iloc[start:start + BATCH_SIZE]

            rows = []

            for index, row in enumerate(
                chunk.itertuples(index=False, name=None),
                start=start + 1
            ):

                values = [
                    None if pd.isna(value) or value == ""
                    else str(value)
                    for value in row
                ]

                rows.append(
                    (batch_id, index, *values)
                )

            cursor.executemany(sql, rows)

            imported += len(rows)

            print(
                f"Imported: {imported:,}/{total:,}",
                flush=True
            )

        # Verify imported records
        cursor.execute(f"""
            SELECT COUNT(*)
            FROM {dataset['table']}
            WHERE batch_id = :batch_id
        """, batch_id=batch_id)

        actual_count = cursor.fetchone()[0]

        if actual_count != total:
            raise ValueError("Imported record count mismatch")

        # Complete the batch
        cursor.execute("""
            UPDATE import_batches
            SET successful_records = :imported,
                rejected_records = 0,
                status = 'COMPLETED'
            WHERE batch_id = :batch_id
        """, {
            "imported": imported,
            "batch_id": batch_id
        })

        connection.commit()

        print("IMPORT COMPLETED SUCCESSFULLY")
        print(f"Records imported: {imported:,}")

        return imported


# ==========================================
# MAIN PROGRAM
# ==========================================

def main():

    total_imported = 0

    try:

        with oracledb.connect(
            user=USERNAME,
            password=PASSWORD,
            dsn=f"{HOST}:{PORT}/{SERVICE}"
        ) as connection:

            print("\nOracle connection successful")

            for dataset in DATASETS:

                try:
                    total_imported += import_dataset(
                        connection,
                        dataset
                    )

                except Exception as error:
                    connection.rollback()

                    print("\nIMPORT FAILED")
                    print("Dataset:", dataset["file"])
                    print("Error:", error)
                    print("Current dataset rolled back.")

                    return

            print("\n" + "=" * 60)
            print("ALL DATASETS PROCESSED")
            print(f"New records imported: {total_imported:,}")
            print("=" * 60)

    except oracledb.Error as error:

        print("Database connection failed:")
        print(error)


if __name__ == "__main__":
    main()
