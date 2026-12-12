from pathlib import Path
import csv
import oracledb

from config import oracle_config

OUTPUT_DIR = Path(__file__).resolve().parent / "outputs"


QUERIES = {
    "district_gap": """
        SELECT district_name, parcel_count, gap_parcel_count, gap_percent
        FROM vw_ai_registration_gap_by_district
        ORDER BY gap_percent DESC NULLS LAST
    """,
    "application_status": """
        SELECT district_name, application_status, application_count
        FROM vw_ai_application_status
        ORDER BY district_name, application_status
    """,
    "right_type_gap": """
        SELECT land_right_type, parcel_count, unregistered_count
        FROM vw_ai_right_type_gap
        ORDER BY unregistered_count DESC
    """,
    "dispute_pressure": """
        SELECT district_name, registered_parcels, open_disputes, resolved_disputes
        FROM vw_ai_dispute_pressure
        ORDER BY open_disputes DESC
    """,
}


def main():
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    with oracledb.connect(**oracle_config()) as connection:
        for name, sql in QUERIES.items():
            with connection.cursor() as cursor:
                cursor.execute(sql)
                columns = [item[0].lower() for item in cursor.description]
                rows = cursor.fetchall()
            path = OUTPUT_DIR / f"{name}_oracle.csv"
            with path.open("w", encoding="utf-8", newline="") as handle:
                writer = csv.writer(handle)
                writer.writerow(columns)
                writer.writerows(rows)
            print(f"{name}: {len(rows)} rows -> {path}")


if __name__ == "__main__":
    main()
