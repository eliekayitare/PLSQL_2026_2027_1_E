-- =====================================================================
-- AeroState: 08_run_load.sql
-- =====================================================================
SET SERVEROUTPUT ON

-- Access-control tests: all three of these MUST fail with a clear message

-- Test 1: wrong role, expect ORA-20002
EXEC aerostate_loader.run_load('agent1')

-- Test 2: inactive account, expect ORA-20001
EXEC aerostate_loader.run_load('agent_off')

-- Test 3: unknown user, expect ORA-20003
EXEC aerostate_loader.run_load('nobody')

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