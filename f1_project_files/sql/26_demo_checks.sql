SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END) AS pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END) AS fk,
       COUNT(CASE WHEN constraint_type = 'U' THEN 1 END) AS uq,
       COUNT(CASE WHEN constraint_type = 'C' THEN 1 END) AS check_or_not_null
FROM user_constraints
WHERE table_name NOT LIKE 'STG%'
GROUP BY table_name
ORDER BY table_name;

SET SERVEROUTPUT ON
DELETE FROM pit_stops;
DELETE FROM rejected_rows WHERE source_file = 'pit_stops.csv';
DELETE FROM load_log WHERE source_file = 'pit_stops.csv';

BEGIN
    pkg_data_load.load_pit_stops;
END;
/

SELECT source_file, rows_staged, rows_loaded, rows_rejected FROM load_log WHERE source_file = 'pit_stops.csv';
SELECT reject_reason, COUNT(*) AS rows_rejected FROM rejected_rows WHERE source_file = 'pit_stops.csv' GROUP BY reject_reason;
SELECT COUNT(*) AS pit_rows_loaded FROM pit_stops;

ROLLBACK;

SELECT COUNT(*) AS pit_rows_after_rollback FROM pit_stops;

SELECT trigger_name, triggering_event, table_name, status
FROM user_triggers
ORDER BY table_name, trigger_name;

SELECT changed_at, changed_by, action_type, table_name, record_key
FROM audit_log
ORDER BY audit_id DESC
FETCH FIRST 5 ROWS ONLY;
