SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200 FEEDBACK OFF
-- =====================================================================
-- File    : 12_load_and_forecast.sql
-- Purpose : runs AFTER the raw NISR rows are in STG_NISR_RAW
--           (SQL*Loader: etl/stg_nisr_raw.ctl).
--           1. ETL: clean + validate + load (BULK COLLECT / FORALL), prints
--              the load / reject report
--           2. Forecasts for 2026 (moving average vs linear trend), Season A and B
--           3. Shows the warnings the forecast created
-- =====================================================================
PROMPT ===== 1. ETL load (admin_danny = user 1) =====
EXEC agri_ui_pkg.etl_load(1)

PROMPT ===== 2. Forecast 2026 (officer_aline = user 2) =====
EXEC agri_ui_pkg.run_forecast(2, 'A', 2026)
EXEC agri_ui_pkg.run_forecast(2, 'B', 2026)
EXEC agri_ui_pkg.forecast_accuracy(2)

PROMPT ===== 3. Example forecast + open alerts =====
EXEC agri_ui_pkg.show_forecast(2, 'Musanze', 'Irish potato', 'B')
EXEC agri_ui_pkg.list_alerts(2, 'OPEN')
