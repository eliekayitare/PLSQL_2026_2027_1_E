"""Deploy Oracle schema, PL/SQL packages/triggers/views, bulk-stage CSVs, and run ETL + verification."""
import csv
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import oracledb
from db_config import ORACLE_DSN, ORACLE_PASSWORD, ORACLE_USER, execute_sql_file, get_connection


def stage_csv_to_oracle(conn: oracledb.Connection, csv_path: Path, batch_name: str, username: str = "daddy_admin") -> int:
    """Create an ETL batch and bulk-insert raw CSV rows into STAGING_RAW_ENERGY."""
    with conn.cursor() as cur:
        batch_id_var = cur.var(int)
        cur.callproc("PKG_ENERGY_ETL.CREATE_BATCH", [username, batch_name, csv_path.name, batch_id_var])
        batch_id = int(batch_id_var.getvalue())

        rows_to_insert = []
        with csv_path.open("r", encoding="utf-8") as f:
            reader = csv.DictReader(f)
            for row in reader:
                rows_to_insert.append(
                    (
                        batch_id,
                        row.get("record_id"),
                        row.get("customer_id"),
                        row.get("timestamp"),
                        row.get("hour"),
                        row.get("day_of_week"),
                        row.get("month"),
                        row.get("is_weekend"),
                        row.get("season"),
                        row.get("customer_type"),
                        row.get("age"),
                        row.get("monthly_income_usd"),
                        row.get("household_size"),
                        row.get("home_area_sqft"),
                        row.get("appliance_count"),
                        row.get("has_solar_panel"),
                        row.get("has_ev"),
                        row.get("tariff_scheme"),
                        row.get("contract_type"),
                        row.get("temperature_c"),
                        row.get("humidity_percent"),
                        row.get("peak_hour"),
                        row.get("price_per_kwh"),
                        row.get("ac_usage_hours"),
                        row.get("heater_usage_hours"),
                        row.get("washing_machine_usage"),
                        row.get("lighting_usage_hours"),
                        row.get("cooking_usage_hours"),
                        row.get("entertainment_usage_hours"),
                        row.get("ev_charging_kwh"),
                        row.get("electricity_consumption_kwh"),
                        row.get("unit_code", "kWh"),
                        row.get("pricing_influence_score"),
                        row.get("weather_influence_score"),
                        row.get("appliance_influence_score"),
                        row.get("household_influence_score"),
                        row.get("previous_hour_consumption_kwh"),
                        row.get("previous_day_same_hour_consumption_kwh"),
                        row.get("rolling_24h_avg_consumption_kwh"),
                        row.get("consumption_behavior_category"),
                    )
                )

        insert_sql = """
            INSERT INTO STAGING_RAW_ENERGY (
                batch_id, raw_record_id, raw_customer_id, raw_timestamp, raw_hour,
                raw_day_of_week, raw_month, raw_is_weekend, raw_season, raw_customer_type,
                raw_age, raw_monthly_income_usd, raw_household_size, raw_home_area_sqft,
                raw_appliance_count, raw_has_solar_panel, raw_has_ev, raw_tariff_scheme,
                raw_contract_type, raw_temperature_c, raw_humidity_percent, raw_peak_hour,
                raw_price_per_kwh, raw_ac_usage_hours, raw_heater_usage_hours,
                raw_washing_machine_usage, raw_lighting_usage_hours, raw_cooking_usage_hours,
                raw_entertainment_usage_hours, raw_ev_charging_kwh, raw_consumption_kwh,
                raw_unit_code, raw_pricing_influence, raw_weather_influence,
                raw_appliance_influence, raw_household_influence, raw_prev_hour_kwh,
                raw_prev_day_same_hour_kwh, raw_rolling_24h_avg_kwh, raw_behavior_category
            ) VALUES (
                :1, :2, :3, :4, :5, :6, :7, :8, :9, :10,
                :11, :12, :13, :14, :15, :16, :17, :18, :19, :20,
                :21, :22, :23, :24, :25, :26, :27, :28, :29, :30,
                :31, :32, :33, :34, :35, :36, :37, :38, :39, :40
            )
        """
        chunk_size = 1000
        for start in range(0, len(rows_to_insert), chunk_size):
            cur.executemany(insert_sql, rows_to_insert[start : start + chunk_size])
        conn.commit()
        print(f"Staged {len(rows_to_insert)} rows into STAGING_RAW_ENERGY (batch_id={batch_id}).")

        print(f"Running PL/SQL PKG_ENERGY_ETL.PROCESS_STAGING_BATCH for batch_id={batch_id}...")
        cur.callproc("PKG_ENERGY_ETL.PROCESS_STAGING_BATCH", [username, batch_id])

        cur.execute(
            """
            SELECT batch_id, batch_name, total_staged_rows, valid_inserted_rows,
                   standardized_rows, rejected_rows, missing_value_rejects,
                   format_error_rejects, duplicate_rejects, outlier_rejects,
                   unit_mismatch_rejects, status
              FROM ETL_BATCH_SUMMARY
             WHERE batch_id = :1
            """,
            [batch_id],
        )
        summary = cur.fetchone()
        print("ETL Summary:", summary)
    return batch_id


def main() -> None:
    print(f"Connecting to Oracle {ORACLE_USER}@{ORACLE_DSN}...")
    conn = get_connection(ORACLE_USER, ORACLE_PASSWORD, ORACLE_DSN)
    try:
        sql_files = [
            ROOT / "sql" / "01_schema_ddl.sql",
            ROOT / "sql" / "02_seed_reference_data.sql",
            ROOT / "sql" / "03_security_and_triggers.sql",
            ROOT / "sql" / "04_etl_cleaning_pkg.sql",
            ROOT / "sql" / "05_business_pkg.sql",
            ROOT / "sql" / "08_extra_triggers.sql",
            ROOT / "sql" / "06_analytics_views.sql",
        ]
        for sf in sql_files:
            print(f"Executing {sf.name}...")
            execute_sql_file(conn, sf)

        stage_csv_to_oracle(
            conn,
            ROOT / "data" / "power_marketing_customer_electricity_dataset.csv",
            "BATCH_01_KAGGLE_ENERGY_15K",
        )
        stage_csv_to_oracle(
            conn,
            ROOT / "data" / "dirty_meter_qa_feed.csv",
            "BATCH_02_QA_DIRTY_FEED",
        )

        # Generate sample monthly bills for 2025-01 and 2026-09 across active households
        with conn.cursor() as cur:
            cnt_var = cur.var(int)
            cur.callproc("PKG_ENERGY_APP.GENERATE_ALL_MONTHLY_BILLS", ["reg_officer1", 2025, 1, cnt_var])
            print("Generated 2025-01 monthly bills:", cnt_var.getvalue())
            cur.callproc("PKG_ENERGY_APP.GENERATE_ALL_MONTHLY_BILLS", ["reg_officer1", 2026, 9, cnt_var])
            print("Generated 2026-09 monthly bills:", cnt_var.getvalue())

        print("Running verification test suite (07_verification_tests.sql)...")
        with conn.cursor() as cur:
            cur.callproc("DBMS_OUTPUT.ENABLE", [1000000])
        execute_sql_file(conn, ROOT / "sql" / "07_verification_tests.sql")
        with conn.cursor() as cur:
            status_var = cur.var(int)
            line_var = cur.var(str)
            while True:
                cur.callproc("DBMS_OUTPUT.GET_LINE", [line_var, status_var])
                if status_var.getvalue() != 0:
                    break
                print("  [PLSQL]", line_var.getvalue())
    finally:
        conn.close()


if __name__ == "__main__":
    main()
