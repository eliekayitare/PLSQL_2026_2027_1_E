-- =====================================================================
-- AeroState: 08_run_load.sql   (run as AEROSTATE, after 05, 06, 07)
-- Run the statements ONE BY ONE (select + Ctrl+Enter) or F5 for all.
-- =====================================================================
SET SERVEROUTPUT ON

-- Access-control tests: both of these MUST fail with a clear message
EXEC aerostate_loader.run_load('agent1');       -- wrong role
EXEC aerostate_loader.run_load('agent_off');    -- inactive account
EXEC aerostate_loader.run_load('nobody');       -- unknown user

-- The real load (takes a few minutes for 539,747 rows)
EXEC aerostate_loader.run_load('admin1');

-- Results
SELECT * FROM load_report ORDER BY load_id;
SELECT COUNT(*) AS flights FROM flights;
SELECT COUNT(*) AS causes  FROM flight_delay_causes;
SELECT reason_code, COUNT(*) AS rows_rejected FROM rejected_rows GROUP BY reason_code;
SELECT delay_category, COUNT(*) AS flights FROM flights GROUP BY delay_category ORDER BY 2 DESC;
SELECT data_note, COUNT(*) AS flights FROM flights WHERE data_note IS NOT NULL GROUP BY data_note;
SELECT COUNT(*) AS outliers FROM flights WHERE is_outlier = 'Y';
