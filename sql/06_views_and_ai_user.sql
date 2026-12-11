SET DEFINE OFF;
-- ============================================================================
-- INSY 8311 Final Project: Refugee Displacement Tracker
-- File: 06_views_and_ai_user.sql
-- Purpose:
--   1. Create 6 read-only views (v_ai_*) for Python charts and the "Ask your
--      system" AI assistant (Requirement 9).
--   2. Create a dedicated read-only Oracle user AI_READER granted ONLY SELECT
--      on v_ai_* views so the AI can NEVER modify data or read raw tables.
-- ============================================================================

-- View 1: Rwanda annual trends & origin breakdown
CREATE OR REPLACE VIEW v_ai_rwanda_trends AS
SELECT d.stat_year,
       d.origin_code,
       co.country_name AS origin_name,
       d.refugees,
       d.asylum_seekers,
       d.total_displaced,
       d.status
  FROM displacement_records d
  JOIN countries co ON co.country_code = d.origin_code
 WHERE d.asylum_code = 'RWA'
   AND d.status <> 'REJECTED';

-- View 2: Global top origin countries by year
CREATE OR REPLACE VIEW v_ai_top_origins AS
SELECT d.stat_year,
       d.origin_code,
       co.country_name AS origin_name,
       r.region_name   AS origin_region,
       SUM(d.refugees)        AS total_refugees,
       SUM(d.asylum_seekers)  AS total_asylum_seekers,
       SUM(d.total_displaced) AS total_displaced,
       COUNT(DISTINCT d.asylum_code) AS host_countries
  FROM displacement_records d
  JOIN countries co ON co.country_code = d.origin_code
  JOIN regions   r  ON r.region_id     = co.region_id
 WHERE d.status <> 'REJECTED'
 GROUP BY d.stat_year, d.origin_code, co.country_name, r.region_name;

-- View 3: Global top asylum host countries by year
CREATE OR REPLACE VIEW v_ai_top_asylum_hosts AS
SELECT s.stat_year,
       s.asylum_code,
       ca.country_name AS asylum_name,
       r.region_name   AS host_region,
       s.total_refugees,
       s.total_asylum_seekers,
       s.total_displaced,
       s.origin_count
  FROM country_annual_summary s
  JOIN countries ca ON ca.country_code = s.asylum_code
  JOIN regions   r  ON r.region_id     = ca.region_id;

-- View 4: Active early-warning displacement alerts
CREATE OR REPLACE VIEW v_ai_active_alerts AS
SELECT a.alert_id,
       a.stat_year,
       a.origin_code,
       co.country_name AS origin_name,
       a.asylum_code,
       ca.country_name AS asylum_name,
       a.alert_type,
       a.baseline_val,
       a.actual_val,
       a.abs_change,
       a.pct_change,
       a.severity,
       a.alert_status,
       a.alert_message
  FROM displacement_alerts a
  JOIN countries co ON co.country_code = a.origin_code
  JOIN countries ca ON ca.country_code = a.asylum_code;

-- View 5: 2026 forecasts & 2-method evaluation comparison
CREATE OR REPLACE VIEW v_ai_predictions_2026 AS
SELECT p.origin_code,
       co.country_name AS origin_name,
       p.asylum_code,
       ca.country_name AS asylum_name,
       p.forecast_year,
       p.method_name,
       p.predicted_refugees
  FROM displacement_predictions p
  JOIN countries co ON co.country_code = p.origin_code
  JOIN countries ca ON ca.country_code = p.asylum_code;

-- View 6: ETL load quality summary (rows loaded vs. rejected by reason)
CREATE OR REPLACE VIEW v_ai_load_quality AS
SELECT lr.load_run_id,
       lr.started_at,
       lr.run_by,
       lr.rows_read,
       lr.rows_loaded,
       lr.rows_rejected,
       lr.duration_sec,
       rj.reject_reason,
       COUNT(rj.reject_id) AS reason_count
  FROM load_runs lr
  LEFT JOIN load_rejects rj ON rj.load_run_id = lr.load_run_id
 GROUP BY lr.load_run_id, lr.started_at, lr.run_by,
          lr.rows_read, lr.rows_loaded, lr.rows_rejected,
          lr.duration_sec, rj.reject_reason;

PROMPT 06_views_and_ai_user.sql: 6 v_ai_* views created.

-- ============================================================================
-- Run the block below ONCE as SYSTEM / PDBADMIN in XEPDB1 to create AI_READER
-- Replace YOUR_SCHEMA with your Oracle schema name (e.g., AUCA or REFUGEE_WATCH)
-- ============================================================================
/*
CREATE USER ai_reader IDENTIFIED BY "AiReader2026!"
    DEFAULT TABLESPACE users
    QUOTA 0 ON users;

GRANT CREATE SESSION TO ai_reader;

GRANT SELECT ON YOUR_SCHEMA.v_ai_rwanda_trends    TO ai_reader;
GRANT SELECT ON YOUR_SCHEMA.v_ai_top_origins      TO ai_reader;
GRANT SELECT ON YOUR_SCHEMA.v_ai_top_asylum_hosts TO ai_reader;
GRANT SELECT ON YOUR_SCHEMA.v_ai_active_alerts    TO ai_reader;
GRANT SELECT ON YOUR_SCHEMA.v_ai_predictions_2026 TO ai_reader;
GRANT SELECT ON YOUR_SCHEMA.v_ai_load_quality     TO ai_reader;
*/
