"""
INSY 8311 Final Project: Refugee Displacement Tracker
File: sql/07_load_staging_csv.py
Purpose: Bulk-load data/refugee_data_2022_2025.csv into Oracle STG_DISPLACEMENT_RAW
         in ~2 seconds using python-oracledb thin mode (no Oracle Instant Client needed).
"""
import csv
import os
import oracledb
from dotenv import load_dotenv

load_dotenv()

DSN = os.getenv("ORACLE_DSN", "localhost:1521/XEPDB1")
USER = os.getenv("ORACLE_USER", "refugee_watch")
PASSWORD = os.getenv("ORACLE_PASSWORD", "Refugee2026!")
CSV_PATH = os.path.join(os.path.dirname(__file__), "..", "data", "refugee_data_2022_2025.csv")


def main():
    print(f"Connecting to {DSN} as {USER}...")
    conn = oracledb.connect(user=USER, password=PASSWORD, dsn=DSN)
    cur = conn.cursor()

    print("Truncating STG_DISPLACEMENT_RAW...")
    cur.execute("TRUNCATE TABLE stg_displacement_raw")

    insert_sql = """
        INSERT INTO stg_displacement_raw (
            raw_year, raw_origin_code, raw_asylum_code, raw_origin_name, raw_asylum_name,
            raw_refugees, raw_asylum_seek, raw_other_prot, raw_idps,
            raw_stateless, raw_others_conc, raw_host_comm
        ) VALUES (:1, :2, :3, :4, :5, :6, :7, :8, :9, :10, :11, :12)
    """

    batch = []
    total = 0
    with open(CSV_PATH, mode="r", encoding="utf-8") as f:
        reader = csv.reader(f)
        next(reader)  # skip header
        for row in reader:
            batch.append(row[:12])
            if len(batch) >= 2000:
                cur.executemany(insert_sql, batch)
                total += len(batch)
                batch.clear()
        if batch:
            cur.executemany(insert_sql, batch)
            total += len(batch)

    conn.commit()
    print(f"Successfully staged {total:,} raw rows into STG_DISPLACEMENT_RAW.")
    print("Next step: run EXEC pkg_load.run_load(p_user_id => 1); in SQL Developer!")
    cur.close()
    conn.close()


if __name__ == "__main__":
    main()
