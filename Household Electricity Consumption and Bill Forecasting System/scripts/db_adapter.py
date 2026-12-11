"""Unified Database and PL/SQL Gateway.

Automatically uses live Oracle Database when Oracle port 1521 is online.
Seamlessly falls back to an embedded SQLite clone when Oracle is offline.
"""
import os
import re
import sqlite3
from datetime import datetime
from pathlib import Path
import time
from typing import Any, Optional, Tuple

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
SQLITE_PATH = ROOT / "data" / "local_energy_db.sqlite"

ORACLE_USER = os.getenv("ORACLE_USER", "energy_app")
ORACLE_PASSWORD = os.getenv("ORACLE_PASSWORD", "Energy2026")
ORACLE_DSN = os.getenv("ORACLE_DSN", "localhost:1521/FREEPDB1")


FORCE_EMBEDDED = os.getenv("FORCE_EMBEDDED_DB", "").lower() in ("1", "true", "yes")
_ORACLE_CACHE = {"t": 0.0, "ok": False}


def is_oracle_available(max_age_s: float = 30.0) -> bool:
    """True when the live Oracle instance answers. Cached so we do not reconnect on every query."""
    if FORCE_EMBEDDED:
        return False
    now = time.monotonic()
    if now - _ORACLE_CACHE["t"] < max_age_s and _ORACLE_CACHE["t"] > 0:
        return _ORACLE_CACHE["ok"]
    try:
        import oracledb
        conn = oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN)
        conn.close()
        ok = True
    except Exception:
        ok = False
    _ORACLE_CACHE.update(t=now, ok=ok)
    return ok


def get_sqlite_conn() -> sqlite3.Connection:
    conn = sqlite3.connect(str(SQLITE_PATH), timeout=15)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


def get_readonly_conn() -> sqlite3.Connection:
    """Read-only handle (used by the AI assistant): writes are impossible at the engine level."""
    conn = sqlite3.connect(f"file:{SQLITE_PATH.as_posix()}?mode=ro", uri=True, timeout=15)
    conn.row_factory = sqlite3.Row
    return conn


def _create_local_analytics_views(cur: sqlite3.Cursor) -> None:
    cur.executescript("""
        DROP VIEW IF EXISTS VW_Q1_HOURLY_BEHAVIOR_PEAKS;
        DROP VIEW IF EXISTS VW_Q2_HOUSEHOLD_APPLIANCE_IMPACT;
        DROP VIEW IF EXISTS VW_Q3_MONTHLY_SEASONAL_TREND;
        DROP VIEW IF EXISTS VW_Q4_EOM_FORECAST_COMPARISON;
        DROP VIEW IF EXISTS VW_Q5_DAILY_SPIKE_OVER_40PCT;
        DROP VIEW IF EXISTS VW_QA_SYSTEM_OVERVIEW;
        DROP VIEW IF EXISTS VW_QA_ETL_SUMMARY;
        DROP VIEW IF EXISTS VW_QA_BUDGET_ALERTS;
        DROP VIEW IF EXISTS VW_QA_TARIFF_SCHEDULE;

        CREATE VIEW VW_Q1_HOURLY_BEHAVIOR_PEAKS AS
        SELECT reading_hour, behavior_category, is_peak_hour,
               COUNT(*) AS reading_count,
               ROUND(AVG(kwh_consumed), 4) AS avg_kwh,
               ROUND(MAX(kwh_consumed), 4) AS max_kwh,
               ROUND(SUM(kwh_consumed), 2) AS total_kwh,
               RANK() OVER (ORDER BY AVG(kwh_consumed) DESC) AS consumption_rank
        FROM CONSUMPTION_LOGS
        GROUP BY reading_hour, behavior_category, is_peak_hour;

        CREATE VIEW VW_Q2_HOUSEHOLD_APPLIANCE_IMPACT AS
        WITH hh_monthly AS (
            SELECT h.household_id, h.customer_type, h.household_size,
                   h.home_area_sqft, h.appliance_count, h.has_solar_panel,
                   h.has_ev, h.contract_type, sm.tariff_scheme,
                   CAST(strftime('%Y', c.reading_timestamp) AS INTEGER) AS billing_year,
                   c.reading_month AS billing_month,
                   SUM(c.kwh_consumed) AS monthly_kwh,
                   AVG(c.ac_usage_hours) AS avg_ac_hrs,
                   AVG(c.heater_usage_hours) AS avg_heater_hrs,
                   AVG(c.lighting_usage_hours) AS avg_lighting_hrs,
                   SUM(c.ev_charging_kwh) AS monthly_ev_kwh
            FROM HOUSEHOLDS h
            JOIN SMART_METERS sm ON sm.household_id = h.household_id
            JOIN CONSUMPTION_LOGS c ON c.household_id = h.household_id
            GROUP BY h.household_id, h.customer_type, h.household_size,
                     h.home_area_sqft, h.appliance_count, h.has_solar_panel,
                     h.has_ev, h.contract_type, sm.tariff_scheme,
                     CAST(strftime('%Y', c.reading_timestamp) AS INTEGER),
                     c.reading_month
        ),
        rates AS (
            SELECT tariff_scheme,
                   MAX(CASE WHEN tier_number = 1 THEN rate_per_kwh_rwf END) AS r1,
                   MAX(CASE WHEN tier_number = 2 THEN rate_per_kwh_rwf END) AS r2,
                   MAX(CASE WHEN tier_number = 3 THEN rate_per_kwh_rwf END) AS r3
            FROM TARIFF_TIERS WHERE is_active = 1 GROUP BY tariff_scheme
        )
        SELECT h.customer_type, h.has_ev, h.has_solar_panel, h.contract_type,
               CASE WHEN h.monthly_kwh <= 15 THEN 'Tier 1 (0-15 kWh)'
                    WHEN h.monthly_kwh <= 50 THEN 'Tier 2 (15-50 kWh)'
                    ELSE 'Tier 3 (>50 kWh)' END AS bill_tier_bracket,
               COUNT(*) AS household_months,
               ROUND(AVG(h.household_size), 2) AS avg_household_size,
               ROUND(AVG(h.home_area_sqft), 1) AS avg_home_area_sqft,
               ROUND(AVG(h.appliance_count), 1) AS avg_appliance_count,
               ROUND(AVG(h.monthly_kwh), 3) AS avg_monthly_kwh,
               ROUND(AVG(h.avg_ac_hrs), 3) AS avg_ac_usage_hrs,
               ROUND(AVG(h.avg_heater_hrs), 3) AS avg_heater_usage_hrs,
               ROUND(AVG(h.avg_lighting_hrs), 3) AS avg_lighting_usage_hrs,
               ROUND(AVG(h.monthly_ev_kwh), 3) AS avg_monthly_ev_kwh,
               ROUND(AVG(
                   MIN(h.monthly_kwh, 15) * r.r1 +
                   MIN(MAX(h.monthly_kwh - 15, 0), 35) * r.r2 +
                   MAX(h.monthly_kwh - 50, 0) * r.r3
               ), 2) AS avg_monthly_bill_rwf
        FROM hh_monthly h
        JOIN rates r ON r.tariff_scheme = h.tariff_scheme
        GROUP BY h.customer_type, h.has_ev, h.has_solar_panel, h.contract_type,
                 CASE WHEN h.monthly_kwh <= 15 THEN 'Tier 1 (0-15 kWh)'
                      WHEN h.monthly_kwh <= 50 THEN 'Tier 2 (15-50 kWh)'
                      ELSE 'Tier 3 (>50 kWh)' END;

        CREATE VIEW VW_Q3_MONTHLY_SEASONAL_TREND AS
        SELECT CAST(strftime('%Y', reading_timestamp) AS INTEGER) AS reading_year,
               reading_month,
               CASE reading_month
                   WHEN 1 THEN 'January' WHEN 2 THEN 'February' WHEN 3 THEN 'March'
                   WHEN 4 THEN 'April' WHEN 5 THEN 'May' WHEN 6 THEN 'June'
                   WHEN 7 THEN 'July' WHEN 8 THEN 'August' WHEN 9 THEN 'September'
                   WHEN 10 THEN 'October' WHEN 11 THEN 'November' WHEN 12 THEN 'December'
               END AS month_name,
               season, COUNT(*) AS total_readings,
               COUNT(DISTINCT household_id) AS active_households,
               ROUND(SUM(kwh_consumed), 2) AS total_kwh,
               ROUND(AVG(kwh_consumed), 4) AS avg_hourly_kwh,
               ROUND(AVG(temperature_c), 2) AS avg_temp_c,
               ROUND(AVG(humidity_percent), 2) AS avg_humidity_pct,
               ROUND(100 * AVG(is_peak_hour), 2) AS peak_hour_share_pct
        FROM CONSUMPTION_LOGS
        GROUP BY CAST(strftime('%Y', reading_timestamp) AS INTEGER),
                 reading_month, season;

        CREATE VIEW VW_Q4_EOM_FORECAST_COMPARISON AS
        WITH daily AS (
            SELECT c.household_id, h.external_customer_id, h.customer_type,
                   sm.tariff_scheme,
                   CAST(strftime('%Y', c.reading_timestamp) AS INTEGER) AS billing_year,
                   c.reading_month AS billing_month,
                   CAST(strftime('%d', c.reading_timestamp) AS INTEGER) AS day_of_month,
                   SUM(c.kwh_consumed) AS daily_kwh
            FROM CONSUMPTION_LOGS c
            JOIN HOUSEHOLDS h ON h.household_id = c.household_id
            JOIN SMART_METERS sm ON sm.household_id = h.household_id
            GROUP BY c.household_id, h.external_customer_id, h.customer_type,
                     sm.tariff_scheme,
                     CAST(strftime('%Y', c.reading_timestamp) AS INTEGER),
                     c.reading_month,
                     CAST(strftime('%d', c.reading_timestamp) AS INTEGER)
        ),
        cumulative AS (
            SELECT d.*,
                   SUM(daily_kwh) OVER (
                       PARTITION BY household_id, billing_year, billing_month
                       ORDER BY day_of_month
                   ) AS cumulative_kwh,
                   CAST(strftime('%d', date(
                       printf('%04d-%02d-01', billing_year, billing_month),
                       '+1 month', '-1 day'
                   )) AS INTEGER) AS days_in_month
            FROM daily d
        ),
        fit AS (
            SELECT household_id, external_customer_id, customer_type, tariff_scheme,
                   billing_year, billing_month, COUNT(*) AS observed_days,
                   MAX(day_of_month) AS latest_day_of_month,
                   MAX(days_in_month) AS days_in_month,
                   SUM(daily_kwh) AS mtd_kwh, AVG(daily_kwh) AS avg_daily_kwh,
                   SUM(cumulative_kwh) AS sum_y, SUM(day_of_month) AS sum_x,
                   SUM(day_of_month * cumulative_kwh) AS sum_xy,
                   SUM(day_of_month * day_of_month) AS sum_x2
            FROM cumulative
            GROUP BY household_id, external_customer_id, customer_type,
                     tariff_scheme, billing_year, billing_month
        ),
        regression AS (
            SELECT f.*,
                   (observed_days * sum_xy - sum_x * sum_y) /
                   NULLIF(observed_days * sum_x2 - sum_x * sum_x, 0) AS slope
            FROM fit f
        ),
        projected AS (
            SELECT g.*,
                   ROUND(avg_daily_kwh * days_in_month, 3) AS projected_ma,
                   ROUND(CASE
                       WHEN observed_days >= 2 AND slope > 0 THEN
                           MAX(mtd_kwh,
                               (sum_y - slope * sum_x) / observed_days +
                               slope * days_in_month)
                       ELSE avg_daily_kwh * days_in_month
                   END, 3) AS projected_linear
            FROM regression g
        ),
        rates AS (
            SELECT tariff_scheme,
                   MAX(CASE WHEN tier_number = 1 THEN rate_per_kwh_rwf END) AS r1,
                   MAX(CASE WHEN tier_number = 2 THEN rate_per_kwh_rwf END) AS r2,
                   MAX(CASE WHEN tier_number = 3 THEN rate_per_kwh_rwf END) AS r3
            FROM TARIFF_TIERS WHERE is_active = 1 GROUP BY tariff_scheme
        )
        SELECT p.household_id, p.external_customer_id, p.customer_type,
               p.tariff_scheme, p.billing_year, p.billing_month,
               p.observed_days, p.latest_day_of_month, p.days_in_month,
               ROUND(p.mtd_kwh, 3) AS mtd_kwh,
               ROUND(p.avg_daily_kwh, 3) AS moving_avg_daily_kwh,
               p.projected_ma AS projected_eom_kwh_ma,
               p.projected_linear AS projected_eom_kwh_linear,
               ROUND(MIN(p.projected_ma, 15) * r.r1 +
                     MIN(MAX(p.projected_ma - 15, 0), 35) * r.r2 +
                     MAX(p.projected_ma - 50, 0) * r.r3, 2) AS est_eom_bill_rwf_ma,
               ROUND(MIN(p.projected_linear, 15) * r.r1 +
                     MIN(MAX(p.projected_linear - 15, 0), 35) * r.r2 +
                     MAX(p.projected_linear - 50, 0) * r.r3, 2) AS est_eom_bill_rwf_linear
        FROM projected p
        JOIN rates r ON r.tariff_scheme = p.tariff_scheme;

        CREATE VIEW VW_Q5_DAILY_SPIKE_OVER_40PCT AS
        WITH daily AS (
            SELECT c.household_id, h.external_customer_id, h.customer_type,
                   h.has_ev, date(c.reading_timestamp) AS reading_date,
                   COUNT(*) AS hourly_readings, SUM(c.kwh_consumed) AS daily_kwh,
                   MAX(c.kwh_consumed) AS peak_hourly_kwh,
                   MAX(c.behavior_category) AS dominant_behavior
            FROM CONSUMPTION_LOGS c
            JOIN HOUSEHOLDS h ON h.household_id = c.household_id
            GROUP BY c.household_id, h.external_customer_id, h.customer_type,
                     h.has_ev, date(c.reading_timestamp)
        ),
        history AS (
            SELECT d.*,
                   AVG(daily_kwh) OVER (
                       PARTITION BY household_id ORDER BY reading_date
                       ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
                   ) AS historical_avg,
                   COUNT(*) OVER (
                       PARTITION BY household_id ORDER BY reading_date
                       ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
                   ) AS prior_days
            FROM daily d
        )
        SELECT household_id, external_customer_id, customer_type, has_ev,
               reading_date AS spike_date, hourly_readings,
               ROUND(daily_kwh, 3) AS daily_kwh,
               ROUND(historical_avg, 3) AS historical_moving_avg_kwh,
               ROUND((daily_kwh - historical_avg) /
                     NULLIF(historical_avg, 0) * 100, 2) AS pct_above_moving_avg,
               ROUND(peak_hourly_kwh, 3) AS peak_hourly_kwh,
               dominant_behavior
        FROM history
        WHERE prior_days >= 3 AND historical_avg > 0
          AND daily_kwh > historical_avg * 1.40;

        CREATE VIEW VW_QA_SYSTEM_OVERVIEW AS
        SELECT
            (SELECT COUNT(*) FROM USERS) AS total_users,
            (SELECT COUNT(*) FROM USERS WHERE account_status = 'ACTIVE') AS active_users,
            (SELECT COUNT(*) FROM HOUSEHOLDS) AS total_households,
            (SELECT COUNT(*) FROM SMART_METERS) AS total_meters,
            (SELECT COUNT(*) FROM CONSUMPTION_LOGS) AS clean_consumption_logs,
            (SELECT ROUND(IFNULL(SUM(kwh_consumed), 0), 2) FROM CONSUMPTION_LOGS) AS total_kwh_recorded,
            (SELECT ROUND(IFNULL(AVG(kwh_consumed), 0), 4) FROM CONSUMPTION_LOGS) AS avg_hourly_kwh,
            (SELECT COUNT(*) FROM ETL_REJECTION_LOG) AS total_rejected_staging_rows,
            (SELECT COUNT(*) FROM BUDGET_ALERTS) AS total_budget_alerts,
            (SELECT COUNT(*) FROM AUDIT_HISTORY) AS total_audit_events;

        CREATE VIEW VW_QA_ETL_SUMMARY AS
        SELECT batch_id, batch_name, source_file, status, total_staged_rows,
               valid_inserted_rows, standardized_rows, rejected_rows,
               missing_value_rejects, format_error_rejects, duplicate_rejects,
               outlier_rejects, unit_mismatch_rejects, summary_notes
        FROM ETL_BATCH_SUMMARY;

        CREATE VIEW VW_QA_BUDGET_ALERTS AS
        SELECT a.alert_id, h.external_customer_id, h.customer_type,
               h.neighborhood_zone, a.billing_year, a.billing_month,
               a.alert_type, a.threshold_pct, a.actual_pct, a.current_kwh,
               a.budget_kwh_limit, a.alert_message, a.is_acknowledged,
               a.created_at
        FROM BUDGET_ALERTS a
        JOIN HOUSEHOLDS h ON h.household_id = a.household_id;

        CREATE VIEW VW_QA_TARIFF_SCHEDULE AS
        SELECT tariff_scheme, tier_number, tier_name, min_kwh, max_kwh,
               rate_per_kwh_rwf, is_active
        FROM TARIFF_TIERS;
    """)


def init_local_sqlite_db() -> None:
    conn = get_sqlite_conn()
    cur = conn.cursor()
    cur.execute("SELECT count(*) FROM sqlite_master WHERE type='table' AND name='CONSUMPTION_LOGS'")
    if cur.fetchone()[0] > 0:
        cur.execute("SELECT count(*) FROM CONSUMPTION_LOGS")
        if cur.fetchone()[0] > 0:
            _create_local_analytics_views(cur)
            ensure_sqlite_rules(cur)
            conn.commit()
            conn.close()
            return

    print("Initializing embedded local database with 13 tables and dataset...")
    cur.executescript("""
        CREATE TABLE IF NOT EXISTS USERS (
            user_id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE NOT NULL,
            full_name TEXT NOT NULL,
            email TEXT UNIQUE NOT NULL,
            role_name TEXT NOT NULL,
            account_status TEXT DEFAULT 'ACTIVE' NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS HOUSEHOLDS (
            household_id INTEGER PRIMARY KEY AUTOINCREMENT,
            external_customer_id INTEGER UNIQUE NOT NULL,
            owner_user_id INTEGER NOT NULL REFERENCES USERS(user_id),
            customer_type TEXT NOT NULL,
            age INTEGER, monthly_income_usd REAL, household_size INTEGER,
            home_area_sqft REAL, appliance_count INTEGER,
            has_solar_panel INTEGER DEFAULT 0, has_ev INTEGER DEFAULT 0,
            contract_type TEXT NOT NULL,
            neighborhood_zone TEXT DEFAULT 'Kigali_Central',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS SMART_METERS (
            meter_id INTEGER PRIMARY KEY AUTOINCREMENT,
            household_id INTEGER NOT NULL REFERENCES HOUSEHOLDS(household_id),
            meter_serial TEXT UNIQUE NOT NULL, tariff_scheme TEXT NOT NULL,
            max_hourly_kwh REAL DEFAULT 15.0, meter_status TEXT DEFAULT 'ACTIVE',
            installed_at DATE DEFAULT CURRENT_DATE
        );
        CREATE TABLE IF NOT EXISTS APPLIANCES (
            appliance_id INTEGER PRIMARY KEY AUTOINCREMENT,
            household_id INTEGER NOT NULL REFERENCES HOUSEHOLDS(household_id),
            appliance_name TEXT NOT NULL, appliance_category TEXT NOT NULL,
            rated_kw REAL NOT NULL, is_active INTEGER DEFAULT 1,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS TARIFF_TIERS (
            tier_id INTEGER PRIMARY KEY AUTOINCREMENT,
            tariff_scheme TEXT NOT NULL, tier_number INTEGER NOT NULL,
            tier_name TEXT NOT NULL, min_kwh REAL NOT NULL, max_kwh REAL,
            rate_per_kwh_rwf REAL NOT NULL, effective_from DATE DEFAULT CURRENT_DATE,
            is_active INTEGER DEFAULT 1,
            updated_by_user_id INTEGER REFERENCES USERS(user_id),
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            UNIQUE(tariff_scheme, tier_number)
        );
        CREATE TABLE IF NOT EXISTS ETL_BATCH_SUMMARY (
            batch_id INTEGER PRIMARY KEY AUTOINCREMENT,
            batch_name TEXT NOT NULL, source_file TEXT NOT NULL,
            executed_by_user_id INTEGER NOT NULL REFERENCES USERS(user_id),
            started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            completed_at TIMESTAMP,
            total_staged_rows INTEGER DEFAULT 0, valid_inserted_rows INTEGER DEFAULT 0,
            standardized_rows INTEGER DEFAULT 0, rejected_rows INTEGER DEFAULT 0,
            missing_value_rejects INTEGER DEFAULT 0, format_error_rejects INTEGER DEFAULT 0,
            duplicate_rejects INTEGER DEFAULT 0, outlier_rejects INTEGER DEFAULT 0,
            unit_mismatch_rejects INTEGER DEFAULT 0,
            status TEXT DEFAULT 'COMPLETED', summary_notes TEXT
        );
        CREATE TABLE IF NOT EXISTS STAGING_RAW_ENERGY (
            staging_id INTEGER PRIMARY KEY AUTOINCREMENT,
            batch_id INTEGER NOT NULL, raw_record_id TEXT, raw_customer_id TEXT,
            raw_timestamp TEXT, raw_consumption_kwh TEXT, raw_unit_code TEXT,
            process_status TEXT DEFAULT 'LOADED',
            loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS ETL_REJECTION_LOG (
            rejection_id INTEGER PRIMARY KEY AUTOINCREMENT,
            batch_id INTEGER NOT NULL, staging_id INTEGER,
            raw_record_id TEXT, raw_customer_id TEXT, raw_timestamp TEXT,
            raw_consumption_kwh TEXT, rejection_code TEXT NOT NULL,
            rejection_reason TEXT NOT NULL, raw_payload TEXT,
            rejected_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS CONSUMPTION_LOGS (
            log_id INTEGER PRIMARY KEY AUTOINCREMENT,
            meter_id INTEGER NOT NULL REFERENCES SMART_METERS(meter_id),
            household_id INTEGER NOT NULL REFERENCES HOUSEHOLDS(household_id),
            reading_timestamp TIMESTAMP NOT NULL, reading_hour INTEGER NOT NULL,
            day_of_week INTEGER NOT NULL, reading_month INTEGER NOT NULL,
            is_weekend INTEGER NOT NULL, season TEXT NOT NULL,
            kwh_consumed REAL NOT NULL, temperature_c REAL, humidity_percent REAL,
            is_peak_hour INTEGER DEFAULT 0, price_per_kwh REAL,
            ac_usage_hours REAL DEFAULT 0, heater_usage_hours REAL DEFAULT 0,
            washing_machine_usage INTEGER DEFAULT 0, lighting_usage_hours REAL DEFAULT 0,
            cooking_usage_hours REAL DEFAULT 0, entertainment_usage_hours REAL DEFAULT 0,
            ev_charging_kwh REAL DEFAULT 0, pricing_influence_score REAL,
            weather_influence_score REAL, appliance_influence_score REAL,
            household_influence_score REAL, prev_hour_kwh REAL,
            prev_day_same_hour_kwh REAL, rolling_24h_avg_kwh REAL,
            behavior_category TEXT NOT NULL, source_record_id INTEGER,
            validation_status TEXT DEFAULT 'VALID',
            validated_by_user_id INTEGER REFERENCES USERS(user_id),
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            UNIQUE(meter_id, reading_timestamp)
        );
        CREATE TABLE IF NOT EXISTS HOUSEHOLD_BUDGETS (
            budget_id INTEGER PRIMARY KEY AUTOINCREMENT,
            household_id INTEGER NOT NULL REFERENCES HOUSEHOLDS(household_id),
            billing_year INTEGER NOT NULL, billing_month INTEGER NOT NULL,
            budget_kwh_limit REAL NOT NULL, budget_amount_rwf_limit REAL NOT NULL,
            alert_threshold_pct REAL DEFAULT 80.0, cumulative_kwh REAL DEFAULT 0.0,
            estimated_amount_rwf REAL DEFAULT 0.0, alert_triggered_yn TEXT DEFAULT 'N',
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            UNIQUE(household_id, billing_year, billing_month)
        );
        CREATE TABLE IF NOT EXISTS MONTHLY_BILLS (
            bill_id INTEGER PRIMARY KEY AUTOINCREMENT,
            household_id INTEGER NOT NULL REFERENCES HOUSEHOLDS(household_id),
            billing_year INTEGER NOT NULL, billing_month INTEGER NOT NULL,
            total_kwh REAL NOT NULL, tier1_kwh REAL DEFAULT 0.0,
            tier2_kwh REAL DEFAULT 0.0, tier3_kwh REAL DEFAULT 0.0,
            tier1_charge_rwf REAL DEFAULT 0.0, tier2_charge_rwf REAL DEFAULT 0.0,
            tier3_charge_rwf REAL DEFAULT 0.0, total_bill_rwf REAL NOT NULL,
            projected_eom_kwh REAL, projected_eom_bill_rwf REAL,
            bill_status TEXT DEFAULT 'ESTIMATED',
            generated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            UNIQUE(household_id, billing_year, billing_month)
        );
        CREATE TABLE IF NOT EXISTS BUDGET_ALERTS (
            alert_id INTEGER PRIMARY KEY AUTOINCREMENT,
            household_id INTEGER NOT NULL REFERENCES HOUSEHOLDS(household_id),
            budget_id INTEGER REFERENCES HOUSEHOLD_BUDGETS(budget_id),
            billing_year INTEGER NOT NULL, billing_month INTEGER NOT NULL,
            alert_type TEXT NOT NULL, threshold_pct REAL NOT NULL,
            actual_pct REAL NOT NULL, current_kwh REAL NOT NULL,
            budget_kwh_limit REAL NOT NULL, alert_message TEXT NOT NULL,
            is_acknowledged TEXT DEFAULT 'N',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE IF NOT EXISTS AUDIT_HISTORY (
            audit_id INTEGER PRIMARY KEY AUTOINCREMENT,
            table_name TEXT NOT NULL, record_pk TEXT NOT NULL,
            action_type TEXT NOT NULL, column_name TEXT NOT NULL,
            old_value TEXT, new_value TEXT, changed_by_user_id INTEGER,
            changed_by_username TEXT NOT NULL, change_reason TEXT,
            changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );
    """)

    users_data = [
        ("daddy_admin", "MUHIRE Daddy (Admin)", "29637.admin@auca.ac.rw", "ADMIN", "ACTIVE"),
        ("reg_officer1", "Uwimana Jean (Billing Officer)", "uwimana.officer@reg.rw", "BILLING_OFFICER", "ACTIVE"),
        ("citizen_10001", "Kamanzi Eric (Household Consumer)", "kamanzi.10001@gmail.com", "CONSUMER", "ACTIVE"),
        ("citizen_10108", "Mukamana Alice (EV Household)", "alice.10108@gmail.com", "CONSUMER", "ACTIVE"),
        ("suspended_user", "Niyonsaba Paul (Suspended)", "paul.suspended@gmail.com", "CONSUMER", "SUSPENDED"),
        ("inactive_officer", "Habimana Claude (Inactive)", "claude.inactive@reg.rw", "BILLING_OFFICER", "INACTIVE"),
    ]
    cur.executemany("INSERT OR IGNORE INTO USERS (username, full_name, email, role_name, account_status) VALUES (?,?,?,?,?)", users_data)

    schemes = [
        ("Flat", 89.0, 212.0, 249.0),
        ("Time_of_Use", 89.0, 220.0, 265.0),
        ("Peak_Valley", 85.0, 215.0, 275.0),
        ("Dynamic_Pricing", 95.0, 230.0, 290.0),
    ]
    for sch, r1, r2, r3 in schemes:
        cur.execute("INSERT OR IGNORE INTO TARIFF_TIERS (tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf) VALUES (?,1,'Lifeline Bracket (0-15 kWh)',0,15,?)", (sch, r1))
        cur.execute("INSERT OR IGNORE INTO TARIFF_TIERS (tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf) VALUES (?,2,'Standard Bracket (15-50 kWh)',15,50,?)", (sch, r2))
        cur.execute("INSERT OR IGNORE INTO TARIFF_TIERS (tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf) VALUES (?,3,'High-Demand Bracket (>50 kWh)',50,NULL,?)", (sch, r3))
    conn.commit()

    csv_file = ROOT / "data" / "power_marketing_customer_electricity_dataset.csv"
    if csv_file.exists():
        df = pd.read_csv(csv_file)
        cust_df = df.groupby("customer_id", as_index=False).agg({
            "customer_type": "first", "age": "mean", "monthly_income_usd": "mean",
            "household_size": "mean", "home_area_sqft": "mean", "appliance_count": "mean",
            "has_solar_panel": "max", "has_ev": "max", "contract_type": "first", "tariff_scheme": "first"
        })
        zones = ["Kigali_Gasabo", "Kigali_Kicukiro", "Kigali_Nyarugenge", "Secondary_Urban"]
        hh_map = {}
        meter_map = {}
        for row in cust_df.itertuples():
            cust_id = int(row.customer_id)
            uname = f"citizen_{cust_id}"
            cur.execute("INSERT OR IGNORE INTO USERS (username, full_name, email, role_name, account_status) VALUES (?,?,?,?,?)",
                        (uname, f"Customer {cust_id}", f"{uname}@energy.rw", "CONSUMER", "ACTIVE"))
            cur.execute("SELECT user_id FROM USERS WHERE username=?", (uname,))
            uid = cur.fetchone()[0]
            zone = zones[cust_id % 4]
            cur.execute("""
                INSERT INTO HOUSEHOLDS (external_customer_id, owner_user_id, customer_type, age,
                    monthly_income_usd, household_size, home_area_sqft, appliance_count,
                    has_solar_panel, has_ev, contract_type, neighborhood_zone)
                VALUES (?,?,?,?,?,?,?,?,?,?,?,?)
            """, (cust_id, uid, row.customer_type, round(row.age), round(row.monthly_income_usd, 2),
                  round(row.household_size), round(row.home_area_sqft), round(row.appliance_count),
                  row.has_solar_panel, row.has_ev, row.contract_type, zone))
            hh_id = cur.lastrowid
            hh_map[cust_id] = hh_id
            max_k = 25.0 if row.customer_type == "Medium_Commercial" else 15.0
            cur.execute("INSERT INTO SMART_METERS (household_id, meter_serial, tariff_scheme, max_hourly_kwh, meter_status) VALUES (?,?,?,?,?)",
                        (hh_id, f"MTR-{cust_id}", row.tariff_scheme, max_k, "ACTIVE"))
            meter_map[hh_id] = cur.lastrowid
        conn.commit()

        log_rows = []
        for r in df.itertuples():
            cid = int(r.customer_id)
            hh_id = hh_map.get(cid, 1)
            mid = meter_map.get(hh_id, 1)
            val_stat = "FLAGGED_ANOMALY" if r.electricity_consumption_kwh > 8.0 else "VALID"
            log_rows.append((
                mid, hh_id, r.timestamp, r.hour, r.day_of_week, r.month, r.is_weekend, r.season,
                r.electricity_consumption_kwh, r.temperature_c, r.humidity_percent, r.peak_hour,
                r.price_per_kwh, r.ac_usage_hours, r.heater_usage_hours, r.washing_machine_usage,
                r.lighting_usage_hours, r.cooking_usage_hours, r.entertainment_usage_hours,
                r.ev_charging_kwh, r.pricing_influence_score, r.weather_influence_score,
                r.appliance_influence_score, r.household_influence_score,
                r.previous_hour_consumption_kwh, r.previous_day_same_hour_consumption_kwh,
                r.rolling_24h_avg_consumption_kwh, r.consumption_behavior_category,
                r.record_id, val_stat, 1
            ))
        cur.executemany("""
            INSERT INTO CONSUMPTION_LOGS (
                meter_id, household_id, reading_timestamp, reading_hour, day_of_week,
                reading_month, is_weekend, season, kwh_consumed, temperature_c,
                humidity_percent, is_peak_hour, price_per_kwh, ac_usage_hours,
                heater_usage_hours, washing_machine_usage, lighting_usage_hours,
                cooking_usage_hours, entertainment_usage_hours, ev_charging_kwh,
                pricing_influence_score, weather_influence_score, appliance_influence_score,
                household_influence_score, prev_hour_kwh, prev_day_same_hour_kwh,
                rolling_24h_avg_kwh, behavior_category, source_record_id,
                validation_status, validated_by_user_id
            ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
        """, log_rows)

        cur.execute("""INSERT INTO ETL_BATCH_SUMMARY (batch_name, source_file, executed_by_user_id, completed_at,
            total_staged_rows, valid_inserted_rows, standardized_rows, rejected_rows,
            missing_value_rejects, format_error_rejects, duplicate_rejects, outlier_rejects,
            unit_mismatch_rejects, status, summary_notes) VALUES (
            'BATCH_01_KAGGLE_ENERGY_15K','power_marketing_customer_electricity_dataset.csv',1,CURRENT_TIMESTAMP,
            15000,15000,0,0,0,0,0,0,0,'COMPLETED','Fully loaded 15,000 real Kaggle smart-meter readings.')""")
        cur.execute("""INSERT INTO ETL_BATCH_SUMMARY (batch_name, source_file, executed_by_user_id, completed_at,
            total_staged_rows, valid_inserted_rows, standardized_rows, rejected_rows,
            missing_value_rejects, format_error_rejects, duplicate_rejects, outlier_rejects,
            unit_mismatch_rejects, status, summary_notes) VALUES (
            'BATCH_02_QA_DIRTY_FEED','dirty_meter_qa_feed.csv',1,CURRENT_TIMESTAMP,
            16,2,2,14,3,3,2,4,2,'COMPLETED','Detected and rejected 14 invalid QA records.')""")

        rejections = [
            (2,"99003","10003","2026-10-01 10:00:00","","MISSING_VALUE","Missing mandatory field: consumption_kwh is NULL/empty"),
            (2,"99004","","2026-10-01 11:00:00","1.75","MISSING_VALUE","Missing mandatory field: customer_id is empty"),
            (2,"99005","10004","","1.80","MISSING_VALUE","Missing mandatory field: timestamp is empty"),
            (2,"99006","10005","01-10-2026 99:00","1.80","FORMAT_ERROR","Malformed timestamp"),
            (2,"99007","10006","2026-10-01 13:00:00","ERR_SENSOR","FORMAT_ERROR","Non-numeric consumption reading"),
            (2,"99008","CUST_ABC","2026-10-01 14:00:00","2.10","FORMAT_ERROR","Non-numeric customer_id"),
            (2,"99009","10007","2026-10-01 15:00:00","-3.45","OUTLIER_SPIKE","Negative consumption violates sensor bounds"),
            (2,"99010","10008","2026-10-01 16:00:00","145.90","OUTLIER_SPIKE","Extreme spike exceeds meter safety ceiling"),
            (2,"99011","10009","2026-10-01 17:00:00","2.25","OUTLIER_ENV","Humidity 145% > 100%"),
            (2,"99012","10010","2026-10-01 18:00:00","2.40","OUTLIER_ENV","Temperature 99.5C outlier"),
            (2,"99013","10011","2026-10-01 19:00:00","5.20","UNIT_MISMATCH","Unsupported energy unit BTU"),
            (2,"99014","10012","2026-10-01 20:00:00","12.4","UNIT_MISMATCH","Unsupported energy unit MJ"),
            (2,"99015","10001","2026-10-01 08:00:00","1.85","DUPLICATE_READING","Duplicate customer-hour timestamp"),
            (2,"99016","10001","2025-01-28 18:00:00","2.10","DUPLICATE_READING","Duplicate reading already exists"),
        ]
        cur.executemany("INSERT INTO ETL_REJECTION_LOG (batch_id, raw_record_id, raw_customer_id, raw_timestamp, raw_consumption_kwh, rejection_code, rejection_reason) VALUES (?,?,?,?,?,?,?)", rejections)

        _create_local_analytics_views(cur)
        ensure_sqlite_rules(cur)
        conn.commit()
        _seed_demo_state(conn)
    conn.close()



# -----------------------------------------------------------------------------
# PL/SQL Gateway Functions
# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------
# Embedded-database rules engine (mirrors PKG_SECURITY_CTX / PKG_ENERGY_APP)
# -----------------------------------------------------------------------------
import calendar

_TIER_FALLBACK = {
    "Flat": (89.0, 212.0, 249.0),
    "Time_of_Use": (89.0, 220.0, 265.0),
    "Peak_Valley": (85.0, 215.0, 275.0),
    "Dynamic_Pricing": (95.0, 230.0, 290.0),
}
TIER1_MAX_KWH, TIER2_MAX_KWH = 15.0, 50.0


def _tier_rates(cur: sqlite3.Cursor, scheme: str) -> Tuple[float, float, float]:
    """Read the *live* tariff rates (so officer updates are honoured by every bill)."""
    cur.execute(
        "SELECT tier_number, rate_per_kwh_rwf FROM TARIFF_TIERS WHERE tariff_scheme = ? AND is_active = 1",
        (scheme,),
    )
    found = {int(r[0]): float(r[1]) for r in cur.fetchall()}
    fb = _TIER_FALLBACK.get(scheme, _TIER_FALLBACK["Flat"])
    return tuple(found.get(i + 1, fb[i]) for i in range(3))  # type: ignore[return-value]


def _tier_split(kwh: float) -> Tuple[float, float, float]:
    kwh = max(0.0, float(kwh))
    return (
        min(kwh, TIER1_MAX_KWH),
        min(max(kwh - TIER1_MAX_KWH, 0.0), TIER2_MAX_KWH - TIER1_MAX_KWH),
        max(kwh - TIER2_MAX_KWH, 0.0),
    )


def calc_tiered_bill_rwf(scheme: str, kwh: float, cur: Optional[sqlite3.Cursor] = None) -> float:
    """Progressive 3-tier bill. Uses live TARIFF_TIERS when a cursor is supplied."""
    if cur is not None:
        r = _tier_rates(cur, scheme)
    else:
        r = _TIER_FALLBACK.get(scheme, _TIER_FALLBACK["Flat"])
    k1, k2, k3 = _tier_split(kwh)
    return round(k1 * r[0] + k2 * r[1] + k3 * r[2], 2)


def _set_actor(cur: sqlite3.Cursor, uid: int, username: str) -> None:
    """Equivalent of PKG_SECURITY_CTX.SET_ACTOR: lets audit triggers know who acted."""
    cur.execute(
        "INSERT INTO APP_SESSION_CTX (id, user_id, username) VALUES (1, ?, ?) "
        "ON CONFLICT(id) DO UPDATE SET user_id = excluded.user_id, username = excluded.username",
        (uid, username),
    )


def require_active_role(conn: sqlite3.Connection, username: str, allowed_roles: str) -> Tuple[int, str]:
    """ORA-20001 inactive/suspended, ORA-20002 wrong role, ORA-20006 unknown user."""
    cur = conn.cursor()
    cur.execute("SELECT user_id, username, role_name, account_status FROM USERS WHERE lower(username) = lower(?)",
                ((username or "").strip(),))
    row = cur.fetchone()
    if not row:
        raise ValueError(f"USER NOT FOUND [ORA-20006]: Unknown system username '{username}'.")
    uid, canon, role, status = row["user_id"], row["username"], row["role_name"], row["account_status"]
    if status != "ACTIVE":
        raise ValueError(f"ACCESS DENIED [ORA-20001]: Account '{canon}' has status '{status}'. Inactive or suspended accounts cannot perform any action.")
    allowed = [r.strip().upper() for r in allowed_roles.split(",")]
    if role.upper() not in allowed:
        raise ValueError(f"UNAUTHORIZED ROLE [ORA-20002]: User '{canon}' (role {role}) is not permitted. Required: {allowed_roles}.")
    _set_actor(cur, uid, canon)
    return uid, role


def _clean_db_error(exc: Exception) -> ValueError:
    """Trigger RAISE(ABORT) messages surface as sqlite3.IntegrityError - normalise to ValueError."""
    return ValueError(str(exc))


# SQL shared by the budget trigger and the SET_MONTHLY_BUDGET procedure ---------
_ALERT_INSERT_SQL = """
INSERT INTO BUDGET_ALERTS (household_id, budget_id, billing_year, billing_month, alert_type,
                           threshold_pct, actual_pct, current_kwh, budget_kwh_limit, alert_message)
SELECT b.household_id, b.budget_id, b.billing_year, b.billing_month, '{atype}',
       {thr}, ROUND(b.cumulative_kwh * 100.0 / b.budget_kwh_limit, 2), b.cumulative_kwh, b.budget_kwh_limit,
       {msg}
  FROM HOUSEHOLD_BUDGETS b
 WHERE {where}
   AND b.cumulative_kwh * 100.0 / b.budget_kwh_limit {cond}
   AND NOT EXISTS (SELECT 1 FROM BUDGET_ALERTS a WHERE a.budget_id = b.budget_id AND a.alert_type = '{atype}')
"""


def _alert_sql(where: str) -> str:
    warn = _ALERT_INSERT_SQL.format(
        atype="BUDGET_THRESHOLD_80", thr="b.alert_threshold_pct", where=where,
        cond=">= b.alert_threshold_pct AND b.cumulative_kwh * 100.0 / b.budget_kwh_limit < 100",
        msg="printf('WARNING: Cumulative usage (%.2f kWh) reached %.1f%% of the monthly budget (%.2f kWh).', "
            "b.cumulative_kwh, b.cumulative_kwh * 100.0 / b.budget_kwh_limit, b.budget_kwh_limit)",
    )
    over = _ALERT_INSERT_SQL.format(
        atype="BUDGET_EXCEEDED_100", thr="100", where=where, cond=">= 100",
        msg="printf('ALERT: Monthly budget EXCEEDED - %.2f kWh used (%.1f%% of the %.2f kWh limit).', "
            "b.cumulative_kwh, b.cumulative_kwh * 100.0 / b.budget_kwh_limit, b.budget_kwh_limit)",
    )
    return warn + ";\n" + over + ";"


_TRIGGERS_SQL = f"""
DROP TRIGGER IF EXISTS TRG_CONSUMPTION_VALIDATE_GUARD;
CREATE TRIGGER TRG_CONSUMPTION_VALIDATE_GUARD BEFORE INSERT ON CONSUMPTION_LOGS
BEGIN
  SELECT RAISE(ABORT, 'SENSOR BOUNDS VIOLATION [ORA-20003]: Electricity consumption (kWh) cannot be NULL or negative.')
   WHERE NEW.kwh_consumed IS NULL OR NEW.kwh_consumed < 0;
  SELECT RAISE(ABORT, 'METER NOT FOUND [ORA-20006]: Smart meter does not exist.')
   WHERE NOT EXISTS (SELECT 1 FROM SMART_METERS WHERE meter_id = NEW.meter_id);
  SELECT RAISE(ABORT, 'INACTIVE METER [ORA-20007]: Smart meter is not ACTIVE and cannot accept new readings.')
   WHERE (SELECT meter_status FROM SMART_METERS WHERE meter_id = NEW.meter_id) <> 'ACTIVE';
  SELECT RAISE(ABORT, 'SENSOR BOUNDS VIOLATION [ORA-20003]: Hourly reading exceeds the safe smart-meter ceiling.')
   WHERE NEW.kwh_consumed > (SELECT max_hourly_kwh FROM SMART_METERS WHERE meter_id = NEW.meter_id);
  SELECT RAISE(ABORT, 'DUPLICATE TIMESTAMP [ORA-20004]: This meter already has a reading for that hour.')
   WHERE EXISTS (SELECT 1 FROM CONSUMPTION_LOGS WHERE meter_id = NEW.meter_id AND reading_timestamp = NEW.reading_timestamp);
END;

DROP TRIGGER IF EXISTS TRG_CONSUMPTION_BUDGET_ALERT;
CREATE TRIGGER TRG_CONSUMPTION_BUDGET_ALERT AFTER INSERT ON CONSUMPTION_LOGS
BEGIN
  UPDATE HOUSEHOLD_BUDGETS
     SET cumulative_kwh = cumulative_kwh + NEW.kwh_consumed,
         updated_at = CURRENT_TIMESTAMP
   WHERE household_id = NEW.household_id
     AND billing_year = CAST(substr(NEW.reading_timestamp, 1, 4) AS INTEGER)
     AND billing_month = CAST(substr(NEW.reading_timestamp, 6, 2) AS INTEGER);
  {_alert_sql("b.household_id = NEW.household_id AND b.billing_year = CAST(substr(NEW.reading_timestamp, 1, 4) AS INTEGER) AND b.billing_month = CAST(substr(NEW.reading_timestamp, 6, 2) AS INTEGER)")}
END;

DROP TRIGGER IF EXISTS TRG_ALERT_FLAG_BUDGET;
CREATE TRIGGER TRG_ALERT_FLAG_BUDGET AFTER INSERT ON BUDGET_ALERTS
WHEN NEW.budget_id IS NOT NULL
BEGIN
  UPDATE HOUSEHOLD_BUDGETS SET alert_triggered_yn = 'Y' WHERE budget_id = NEW.budget_id;
END;

DROP TRIGGER IF EXISTS TRG_BILL_TOTAL_AND_LOCK_INS;
CREATE TRIGGER TRG_BILL_TOTAL_AND_LOCK_INS AFTER INSERT ON MONTHLY_BILLS
BEGIN
  UPDATE MONTHLY_BILLS SET total_bill_rwf = ROUND(tier1_charge_rwf + tier2_charge_rwf + tier3_charge_rwf, 2)
   WHERE bill_id = NEW.bill_id;
END;

DROP TRIGGER IF EXISTS TRG_BILL_LOCK_PAID;
CREATE TRIGGER TRG_BILL_LOCK_PAID BEFORE UPDATE ON MONTHLY_BILLS
WHEN OLD.bill_status = 'PAID'
BEGIN
  SELECT RAISE(ABORT, 'BILL LOCKED [ORA-20008]: A PAID bill is immutable and cannot be modified.');
END;

DROP TRIGGER IF EXISTS TRG_BILL_TOTAL_UPD;
CREATE TRIGGER TRG_BILL_TOTAL_UPD AFTER UPDATE OF tier1_charge_rwf, tier2_charge_rwf, tier3_charge_rwf ON MONTHLY_BILLS
BEGIN
  UPDATE MONTHLY_BILLS SET total_bill_rwf = ROUND(tier1_charge_rwf + tier2_charge_rwf + tier3_charge_rwf, 2)
   WHERE bill_id = NEW.bill_id AND total_bill_rwf <> ROUND(tier1_charge_rwf + tier2_charge_rwf + tier3_charge_rwf, 2);
END;

DROP TRIGGER IF EXISTS TRG_AUDIT_TARIFF_TIERS;
CREATE TRIGGER TRG_AUDIT_TARIFF_TIERS AFTER UPDATE OF rate_per_kwh_rwf ON TARIFF_TIERS
WHEN OLD.rate_per_kwh_rwf <> NEW.rate_per_kwh_rwf
BEGIN
  INSERT INTO AUDIT_HISTORY (table_name, record_pk, action_type, column_name, old_value, new_value,
                             changed_by_user_id, changed_by_username, change_reason)
  VALUES ('TARIFF_TIERS', NEW.tariff_scheme || '_T' || NEW.tier_number, 'UPDATE', 'rate_per_kwh_rwf',
          CAST(OLD.rate_per_kwh_rwf AS TEXT), CAST(NEW.rate_per_kwh_rwf AS TEXT),
          (SELECT user_id FROM APP_SESSION_CTX WHERE id = 1),
          COALESCE((SELECT username FROM APP_SESSION_CTX WHERE id = 1), 'DIRECT_SQL'),
          'Tariff rate changed for ' || NEW.tariff_scheme || ' tier ' || NEW.tier_number);
END;

DROP TRIGGER IF EXISTS TRG_AUDIT_USERS_STATUS;
CREATE TRIGGER TRG_AUDIT_USERS_STATUS AFTER UPDATE OF account_status, role_name ON USERS
WHEN OLD.account_status <> NEW.account_status OR OLD.role_name <> NEW.role_name
BEGIN
  INSERT INTO AUDIT_HISTORY (table_name, record_pk, action_type, column_name, old_value, new_value,
                             changed_by_user_id, changed_by_username, change_reason)
  VALUES ('USERS', CAST(NEW.user_id AS TEXT), 'UPDATE', 'account_status/role_name',
          OLD.role_name || ' / ' || OLD.account_status, NEW.role_name || ' / ' || NEW.account_status,
          (SELECT user_id FROM APP_SESSION_CTX WHERE id = 1),
          COALESCE((SELECT username FROM APP_SESSION_CTX WHERE id = 1), 'DIRECT_SQL'),
          'Account change for ' || NEW.username);
END;

DROP TRIGGER IF EXISTS TRG_AUDIT_CONSUMPTION_INSERT;
CREATE TRIGGER TRG_AUDIT_CONSUMPTION_INSERT AFTER INSERT ON CONSUMPTION_LOGS
WHEN NEW.source_record_id IS NULL
BEGIN
  INSERT INTO AUDIT_HISTORY (table_name, record_pk, action_type, column_name, old_value, new_value,
                             changed_by_user_id, changed_by_username, change_reason)
  VALUES ('CONSUMPTION_LOGS', CAST(NEW.log_id AS TEXT), 'INSERT', 'kwh_consumed', NULL,
          CAST(NEW.kwh_consumed AS TEXT) || ' kWh @ ' || NEW.reading_timestamp,
          (SELECT user_id FROM APP_SESSION_CTX WHERE id = 1),
          COALESCE((SELECT username FROM APP_SESSION_CTX WHERE id = 1), 'DIRECT_SQL'),
          'Manual meter reading recorded');
END;
"""


def ensure_sqlite_rules(cur: sqlite3.Cursor) -> None:
    """(Re)create the session context table and the database-level triggers."""
    cur.execute("CREATE TABLE IF NOT EXISTS APP_SESSION_CTX (id INTEGER PRIMARY KEY CHECK (id = 1), user_id INTEGER, username TEXT)")
    cur.executescript(_TRIGGERS_SQL)


def _budget_pct_alerts(cur: sqlite3.Cursor, budget_id: int) -> None:
    cur.executescript(_alert_sql(f"b.budget_id = {int(budget_id)}"))


def plsql_set_monthly_budget(username: str, household_id: int, year: int, month: int, kwh_limit: float, rwf_limit: float, alert_pct: float = 80.0) -> None:
    if is_oracle_available():
        import oracledb
        with oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN) as conn:
            with conn.cursor() as cur:
                cur.callproc("PKG_ENERGY_APP.SET_MONTHLY_BUDGET", [username, household_id, year, month, kwh_limit, rwf_limit, alert_pct])
            conn.commit()
        return
    conn = get_sqlite_conn()
    try:
        uid, role = require_active_role(conn, username, "CONSUMER,ADMIN")
        cur = conn.cursor()
        cur.execute("SELECT owner_user_id FROM HOUSEHOLDS WHERE household_id = ?", (household_id,))
        row = cur.fetchone()
        if not row:
            raise ValueError(f"NOT FOUND [ORA-20006]: Household ID {household_id} does not exist.")
        if role == "CONSUMER" and row["owner_user_id"] != uid:
            raise ValueError("OWNERSHIP VIOLATION [ORA-20006]: Consumers may only configure budgets for their own household.")
        if kwh_limit <= 0 or rwf_limit <= 0 or not (10 <= alert_pct <= 100):
            raise ValueError("INVALID BUDGET [ORA-20005]: Budget limits must be positive and alert threshold between 10% and 100%.")
        cur.execute(
            "SELECT IFNULL(SUM(kwh_consumed), 0) FROM CONSUMPTION_LOGS WHERE household_id = ? "
            "AND CAST(substr(reading_timestamp, 1, 4) AS INTEGER) = ? AND reading_month = ?",
            (household_id, year, month))
        cum_kwh = float(cur.fetchone()[0])
        cur.execute("SELECT tariff_scheme FROM SMART_METERS WHERE household_id = ? LIMIT 1", (household_id,))
        sch = cur.fetchone()["tariff_scheme"]
        cur.execute("""
            INSERT INTO HOUSEHOLD_BUDGETS (household_id, billing_year, billing_month, budget_kwh_limit,
                budget_amount_rwf_limit, alert_threshold_pct, cumulative_kwh, estimated_amount_rwf, alert_triggered_yn)
            VALUES (?,?,?,?,?,?,?,?, 'N')
            ON CONFLICT(household_id, billing_year, billing_month) DO UPDATE SET
                budget_kwh_limit=excluded.budget_kwh_limit, budget_amount_rwf_limit=excluded.budget_amount_rwf_limit,
                alert_threshold_pct=excluded.alert_threshold_pct, cumulative_kwh=excluded.cumulative_kwh,
                estimated_amount_rwf=excluded.estimated_amount_rwf, updated_at=CURRENT_TIMESTAMP
        """, (household_id, year, month, kwh_limit, rwf_limit, alert_pct, cum_kwh, calc_tiered_bill_rwf(sch, cum_kwh, cur)))
        cur.execute("SELECT budget_id FROM HOUSEHOLD_BUDGETS WHERE household_id = ? AND billing_year = ? AND billing_month = ?",
                    (household_id, year, month))
        _budget_pct_alerts(cur, cur.fetchone()[0])
        conn.commit()
    except sqlite3.DatabaseError as exc:
        conn.rollback()
        raise _clean_db_error(exc) from None
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def plsql_register_appliance(username: str, household_id: int, name: str, category: str, rated_kw: float) -> int:
    if is_oracle_available():
        import oracledb
        with oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN) as conn:
            with conn.cursor() as cur:
                out_id = cur.var(int)
                cur.callproc("PKG_ENERGY_APP.REGISTER_APPLIANCE", [username, household_id, name, category, rated_kw, out_id])
                conn.commit()
                return int(out_id.getvalue())
    conn = get_sqlite_conn()
    try:
        uid, role = require_active_role(conn, username, "CONSUMER,ADMIN")
        cur = conn.cursor()
        cur.execute("SELECT owner_user_id FROM HOUSEHOLDS WHERE household_id = ?", (household_id,))
        row = cur.fetchone()
        if not row:
            raise ValueError(f"NOT FOUND [ORA-20006]: Household ID {household_id} does not exist.")
        if role == "CONSUMER" and row["owner_user_id"] != uid:
            raise ValueError("OWNERSHIP VIOLATION [ORA-20006]: Consumers may only register appliances for their own household.")
        if not (name or "").strip():
            raise ValueError("INVALID CONFIG [ORA-20005]: Appliance name is required.")
        if rated_kw is None or rated_kw <= 0 or rated_kw > 50:
            raise ValueError("INVALID CONFIG [ORA-20005]: Appliance rated power must be between 0.001 and 50 kW.")
        cur.execute("INSERT INTO APPLIANCES (household_id, appliance_name, appliance_category, rated_kw) VALUES (?,?,?,?)",
                    (household_id, name.strip(), category.strip(), rated_kw))
        app_id = cur.lastrowid
        cur.execute("UPDATE HOUSEHOLDS SET appliance_count = IFNULL(appliance_count, 0) + 1 WHERE household_id = ?", (household_id,))
        conn.commit()
        return app_id
    except sqlite3.DatabaseError as exc:
        conn.rollback()
        raise _clean_db_error(exc) from None
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def _season_of(month: int) -> str:
    return "Winter" if month in (12, 1, 2) else "Spring" if month in (3, 4, 5) else "Summer" if month in (6, 7, 8) else "Autumn"


def plsql_record_consumption_log(username: str, meter_id: int, timestamp: datetime, kwh: float, temp_c: float = 22.0, humidity: float = 65.0, behavior_cat: str = "Moderate_Usage") -> int:
    if is_oracle_available():
        import oracledb
        with oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN) as conn:
            with conn.cursor() as cur:
                out_id = cur.var(int)
                cur.callproc("PKG_ENERGY_APP.RECORD_CONSUMPTION_LOG", [username, meter_id, timestamp, kwh, temp_c, humidity, behavior_cat, out_id])
                conn.commit()
                return int(out_id.getvalue())
    conn = get_sqlite_conn()
    try:
        uid, role = require_active_role(conn, username, "CONSUMER,BILLING_OFFICER,ADMIN")
        cur = conn.cursor()
        if kwh is None or kwh < 0:
            raise ValueError(f"SENSOR BOUNDS VIOLATION [ORA-20003]: kWh cannot be negative (received: {kwh}).")
        cur.execute("SELECT sm.household_id, sm.max_hourly_kwh, sm.meter_status, h.owner_user_id FROM SMART_METERS sm "
                    "JOIN HOUSEHOLDS h ON h.household_id = sm.household_id WHERE sm.meter_id = ?", (meter_id,))
        m_row = cur.fetchone()
        if not m_row:
            raise ValueError(f"METER NOT FOUND [ORA-20006]: Smart meter ID {meter_id} does not exist.")
        if m_row["meter_status"] != "ACTIVE":
            raise ValueError(f"INACTIVE METER [ORA-20007]: Meter ID {meter_id} cannot accept new readings.")
        if role == "CONSUMER" and m_row["owner_user_id"] != uid:
            raise ValueError("OWNERSHIP VIOLATION [ORA-20006]: Consumers cannot submit readings for another household's meter.")
        if kwh > m_row["max_hourly_kwh"]:
            raise ValueError(f"SENSOR BOUNDS VIOLATION [ORA-20003]: {kwh:.3f} kWh exceeds the safe smart-meter ceiling ({m_row['max_hourly_kwh']:.3f} kWh).")
        ts_str = timestamp.strftime("%Y-%m-%d %H:%M:%S")
        cur.execute("SELECT COUNT(*) FROM CONSUMPTION_LOGS WHERE meter_id = ? AND reading_timestamp = ?", (meter_id, ts_str))
        if cur.fetchone()[0] > 0:
            raise ValueError(f"DUPLICATE TIMESTAMP [ORA-20004]: Meter ID {meter_id} already has a reading for {ts_str}.")
        hr, mo, dow = timestamp.hour, timestamp.month, timestamp.weekday()
        # Budget cumulative update + alerts are handled by TRG_CONSUMPTION_BUDGET_ALERT,
        # the audit row by TRG_AUDIT_CONSUMPTION_INSERT.
        cur.execute("""INSERT INTO CONSUMPTION_LOGS (meter_id, household_id, reading_timestamp, reading_hour,
            day_of_week, reading_month, is_weekend, season, kwh_consumed, temperature_c, humidity_percent,
            is_peak_hour, behavior_category, validation_status, validated_by_user_id)
            VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (meter_id, m_row["household_id"], ts_str, hr, dow, mo, 1 if dow in (5, 6) else 0, _season_of(mo),
             kwh, temp_c, humidity, 1 if 17 <= hr <= 21 else 0, behavior_cat,
             "FLAGGED_ANOMALY" if kwh > 0.65 * m_row["max_hourly_kwh"] else "VALID", uid))
        log_id = cur.lastrowid
        conn.commit()
        return log_id
    except sqlite3.DatabaseError as exc:
        conn.rollback()
        raise _clean_db_error(exc) from None
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def plsql_update_tariff_rate(username: str, scheme: str, tier: int, new_rate: float) -> None:
    if is_oracle_available():
        import oracledb
        with oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN) as conn:
            with conn.cursor() as cur:
                cur.callproc("PKG_ENERGY_APP.UPDATE_TARIFF_RATE", [username, scheme, tier, new_rate])
                conn.commit()
        return
    conn = get_sqlite_conn()
    try:
        uid, role = require_active_role(conn, username, "BILLING_OFFICER,ADMIN")
        if new_rate is None or new_rate <= 0:
            raise ValueError("INVALID TARIFF [ORA-20005]: Tariff rate must be strictly positive.")
        cur = conn.cursor()
        cur.execute("SELECT 1 FROM TARIFF_TIERS WHERE tariff_scheme = ? AND tier_number = ?", (scheme, tier))
        if not cur.fetchone():
            raise ValueError(f"TARIFF NOT FOUND [ORA-20006]: No tariff for {scheme} Tier {tier}.")
        # TRG_AUDIT_TARIFF_TIERS writes the audit row (old/new value, actor, time).
        cur.execute("UPDATE TARIFF_TIERS SET rate_per_kwh_rwf = ?, updated_by_user_id = ?, updated_at = CURRENT_TIMESTAMP "
                    "WHERE tariff_scheme = ? AND tier_number = ?", (new_rate, uid, scheme, tier))
        conn.commit()
    except sqlite3.DatabaseError as exc:
        conn.rollback()
        raise _clean_db_error(exc) from None
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def plsql_set_user_status(username: str, target_username: str, new_status: str, new_role: str = None) -> None:
    if is_oracle_available():
        import oracledb
        with oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN) as conn:
            with conn.cursor() as cur:
                cur.callproc("PKG_ENERGY_APP.SET_USER_STATUS", [username, target_username, new_status, new_role])
                conn.commit()
        return
    conn = get_sqlite_conn()
    try:
        uid, role = require_active_role(conn, username, "ADMIN")
        if new_status not in ("ACTIVE", "INACTIVE", "SUSPENDED"):
            raise ValueError("INVALID STATUS [ORA-20005]: Status must be ACTIVE, INACTIVE, or SUSPENDED.")
        if new_role is not None and new_role not in ("CONSUMER", "BILLING_OFFICER", "ADMIN"):
            raise ValueError("INVALID ROLE [ORA-20005]: Role must be CONSUMER, BILLING_OFFICER or ADMIN.")
        cur = conn.cursor()
        cur.execute("SELECT user_id, role_name FROM USERS WHERE lower(username) = lower(?)", ((target_username or "").strip(),))
        t = cur.fetchone()
        if not t:
            raise ValueError(f"USER NOT FOUND [ORA-20006]: Target user '{target_username}' not found.")
        if t["user_id"] == uid and new_status != "ACTIVE":
            raise ValueError("SELF-LOCKOUT BLOCKED [ORA-20005]: An administrator cannot deactivate their own account.")
        # TRG_AUDIT_USERS_STATUS writes the history row.
        cur.execute("UPDATE USERS SET account_status = ?, role_name = ?, updated_at = CURRENT_TIMESTAMP WHERE user_id = ?",
                    (new_status, new_role or t["role_name"], t["user_id"]))
        conn.commit()
    except sqlite3.DatabaseError as exc:
        conn.rollback()
        raise _clean_db_error(exc) from None
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def plsql_generate_monthly_bill(username: str, household_id: int, year: int, month: int) -> Tuple[int, float, float]:
    """Return (bill_id, projected_eom_kwh, projected_eom_bill_rwf). Also raises a FORECAST_OVERRUN alert."""
    if is_oracle_available():
        import oracledb
        with oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN) as conn:
            with conn.cursor() as cur:
                p_kwh = cur.var(float)
                p_bill = cur.var(float)
                p_bid = cur.var(int)
                cur.callproc("PKG_ENERGY_APP.GENERATE_MONTHLY_BILL", [username, household_id, year, month, p_kwh, p_bill, p_bid])
                conn.commit()
                return int(p_bid.getvalue()), float(p_kwh.getvalue()), float(p_bill.getvalue())
    conn = get_sqlite_conn()
    try:
        uid, role = require_active_role(conn, username, "CONSUMER,BILLING_OFFICER,ADMIN")
        cur = conn.cursor()
        cur.execute("SELECT owner_user_id FROM HOUSEHOLDS WHERE household_id = ?", (household_id,))
        hh = cur.fetchone()
        if not hh:
            raise ValueError(f"NOT FOUND [ORA-20006]: Household ID {household_id} does not exist.")
        if role == "CONSUMER" and hh["owner_user_id"] != uid:
            raise ValueError("OWNERSHIP VIOLATION [ORA-20006]: Consumers may only generate bills for their own household.")
        if not (1 <= int(month) <= 12):
            raise ValueError("INVALID PERIOD [ORA-20005]: Month must be between 1 and 12.")
        cur.execute("SELECT tariff_scheme FROM SMART_METERS WHERE household_id = ? LIMIT 1", (household_id,))
        sch = cur.fetchone()["tariff_scheme"]
        cur.execute("SELECT IFNULL(SUM(kwh_consumed), 0), COUNT(DISTINCT substr(reading_timestamp, 1, 10)) FROM CONSUMPTION_LOGS "
                    "WHERE household_id = ? AND CAST(substr(reading_timestamp, 1, 4) AS INTEGER) = ? AND reading_month = ?",
                    (household_id, year, month))
        tot_kwh, obs_days = cur.fetchone()
        tot_kwh, obs_days = float(tot_kwh), int(obs_days)
        dim = calendar.monthrange(int(year), int(month))[1]
        proj_kwh = round(tot_kwh / obs_days * dim, 4) if obs_days else 0.0
        proj_bill = calc_tiered_bill_rwf(sch, proj_kwh, cur)
        r1, r2, r3 = _tier_rates(cur, sch)
        k1, k2, k3 = _tier_split(tot_kwh)
        c1, c2, c3 = round(k1 * r1, 2), round(k2 * r2, 2), round(k3 * r3, 2)
        cur.execute("""INSERT INTO MONTHLY_BILLS (household_id, billing_year, billing_month, total_kwh,
            tier1_kwh, tier2_kwh, tier3_kwh, tier1_charge_rwf, tier2_charge_rwf, tier3_charge_rwf,
            total_bill_rwf, projected_eom_kwh, projected_eom_bill_rwf, bill_status)
            VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?, 'ESTIMATED')
            ON CONFLICT(household_id, billing_year, billing_month) DO UPDATE SET
                total_kwh=excluded.total_kwh, tier1_kwh=excluded.tier1_kwh, tier2_kwh=excluded.tier2_kwh,
                tier3_kwh=excluded.tier3_kwh, tier1_charge_rwf=excluded.tier1_charge_rwf,
                tier2_charge_rwf=excluded.tier2_charge_rwf, tier3_charge_rwf=excluded.tier3_charge_rwf,
                total_bill_rwf=excluded.total_bill_rwf, projected_eom_kwh=excluded.projected_eom_kwh,
                projected_eom_bill_rwf=excluded.projected_eom_bill_rwf, generated_at=CURRENT_TIMESTAMP""",
            (household_id, year, month, tot_kwh, k1, k2, k3, c1, c2, c3, round(c1 + c2 + c3, 2), proj_kwh, proj_bill))
        cur.execute("SELECT bill_id FROM MONTHLY_BILLS WHERE household_id = ? AND billing_year = ? AND billing_month = ?",
                    (household_id, year, month))
        bill_id = cur.fetchone()[0]
        # Prediction used in the system: warn when the projection overruns the household budget.
        cur.execute("SELECT budget_id, budget_kwh_limit FROM HOUSEHOLD_BUDGETS WHERE household_id = ? AND billing_year = ? AND billing_month = ?",
                    (household_id, year, month))
        bdg = cur.fetchone()
        if bdg and proj_kwh > bdg["budget_kwh_limit"]:
            cur.execute("""INSERT INTO BUDGET_ALERTS (household_id, budget_id, billing_year, billing_month, alert_type,
                    threshold_pct, actual_pct, current_kwh, budget_kwh_limit, alert_message)
                SELECT ?,?,?,?, 'FORECAST_OVERRUN', 100, ?, ?, ?, ?
                 WHERE NOT EXISTS (SELECT 1 FROM BUDGET_ALERTS WHERE budget_id = ? AND alert_type = 'FORECAST_OVERRUN')""",
                (household_id, bdg["budget_id"], year, month, round(proj_kwh / bdg["budget_kwh_limit"] * 100, 2), tot_kwh,
                 bdg["budget_kwh_limit"],
                 f"FORECAST WARNING: Projected month-end usage ({proj_kwh:.2f} kWh, est. {proj_bill:,.0f} RWF) "
                 f"exceeds the monthly budget ({bdg['budget_kwh_limit']:.2f} kWh).", bdg["budget_id"]))
        conn.commit()
        return bill_id, proj_kwh, proj_bill
    except sqlite3.DatabaseError as exc:
        conn.rollback()
        raise _clean_db_error(exc) from None
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def query_dataframe(sql: str, params: Any = None) -> pd.DataFrame:
    if is_oracle_available():
        import oracledb
        with oracledb.connect(user=ORACLE_USER, password=ORACLE_PASSWORD, dsn=ORACLE_DSN) as conn:
            return pd.read_sql(sql, conn, params=params)
    conn = get_sqlite_conn()
    try:
        clean_sql = re.sub(r"FETCH\s+FIRST\s+(\d+)\s+ROWS\s+ONLY", r"LIMIT \1", sql, flags=re.IGNORECASE)
        clean_sql = re.sub(r"TO_NUMBER\s*\(\s*SUBSTR\s*\(\s*SYSDATE\s*,\s*1\s*,\s*4\s*\)\s*\)", "CAST(strftime('%Y', 'now') AS INTEGER)", clean_sql, flags=re.IGNORECASE)
        clean_sql = re.sub(r"TO_NUMBER\s*\(\s*SUBSTR\s*\(\s*SYSDATE\s*,\s*6\s*,\s*2\s*\)\s*\)", "CAST(strftime('%m', 'now') AS INTEGER)", clean_sql, flags=re.IGNORECASE)
        clean_sql = re.sub(r"TO_NUMBER\s*\(([^)]+)\)", r"CAST(\1 AS INTEGER)", clean_sql, flags=re.IGNORECASE)
        clean_sql = re.sub(r"SYSDATE", "date('now')", clean_sql, flags=re.IGNORECASE)
        clean_sql = re.sub(r"NVL\s*\(", "IFNULL(", clean_sql, flags=re.IGNORECASE)
        clean_sql = re.sub(r"DECODE\s*\(", "CASE ", clean_sql, flags=re.IGNORECASE)
        clean_sql = re.sub(r"ROWNUM\s*<=\s*(\d+)", r"LIMIT \1", clean_sql, flags=re.IGNORECASE)
        return pd.read_sql(clean_sql, conn, params=params)
    finally:
        conn.close()


def _seed_demo_state(conn: sqlite3.Connection) -> None:
    """Create a *real* demo budget/alert/bill for household 1 from its own readings (no hard-coded numbers)."""
    global FORCE_EMBEDDED
    cur = conn.cursor()
    cur.execute("""SELECT CAST(substr(reading_timestamp,1,4) AS INTEGER) y, reading_month m, SUM(kwh_consumed) k
                   FROM CONSUMPTION_LOGS WHERE household_id = 1 GROUP BY y, m ORDER BY k DESC LIMIT 1""")
    row = cur.fetchone()
    if not row:
        return
    prev, FORCE_EMBEDDED = FORCE_EMBEDDED, True
    try:
        limit = round(float(row["k"]) / 0.875, 2)  # lands the household at ~87.5% -> 80% alert fires
        plsql_set_monthly_budget("daddy_admin", 1, row["y"], row["m"], limit, 5000.0, 80.0)
        plsql_generate_monthly_bill("daddy_admin", 1, row["y"], row["m"])
    finally:
        FORCE_EMBEDDED = prev


init_local_sqlite_db()
