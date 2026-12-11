-- =====================================================================
-- AeroState: 26_demo_evidence.sql
-- Evidence queries for the demo and the README screenshots. Only SELECT
-- statements: nothing here changes data. Run each section on its own
-- (select it, then Ctrl+Enter) so each result can be shown or screenshotted.
-- =====================================================================

-- ---------- 1. Project tables and their row counts (requirement 1) ----------
-- DBMS_XMLGEN runs "SELECT COUNT(*)" for each table name, so the counts are
-- exact (user_tables.num_rows is only an estimate). Staging objects are listed
-- separately in 1b because they are not part of the 16 project tables.
SELECT table_name,
       TO_NUMBER(EXTRACTVALUE(XMLTYPE(DBMS_XMLGEN.GETXML(
         'SELECT COUNT(*) c FROM ' || table_name)), '/ROWSET/ROW/C')) AS row_count
FROM   user_tables
WHERE  table_name NOT IN ('EXT_FLIGHTS', 'STG_FLIGHTS')
ORDER  BY table_name;

-- 1b. The raw-data objects: the external table reads the CSV, staging holds it as text
SELECT table_name,
       TO_NUMBER(EXTRACTVALUE(XMLTYPE(DBMS_XMLGEN.GETXML(
         'SELECT COUNT(*) c FROM ' || table_name)), '/ROWSET/ROW/C')) AS row_count
FROM   user_tables
WHERE  table_name IN ('EXT_FLIGHTS', 'STG_FLIGHTS')
ORDER  BY table_name;

-- ---------- 2. Keys and constraints per table (requirement 1) ----------
-- P = primary key, R = foreign key, U = unique, C = CHECK. NOT NULL rules are
-- also type C but have system-generated names, so they are left out here
-- (generated = 'USER NAME' keeps only the CHECKs written by hand).
-- The last row is the TOTAL for the whole schema.
-- The output column is called table_label (not table_name) so the ORDER BY below
-- refers to the real column and not to the CASE expression.
SELECT CASE WHEN GROUPING(table_name) = 1 THEN 'TOTAL' ELSE table_name END AS table_label,
       SUM(CASE WHEN constraint_type = 'P' THEN 1 ELSE 0 END) AS primary_keys,
       SUM(CASE WHEN constraint_type = 'R' THEN 1 ELSE 0 END) AS foreign_keys,
       SUM(CASE WHEN constraint_type = 'U' THEN 1 ELSE 0 END) AS unique_keys,
       SUM(CASE WHEN constraint_type = 'C' AND generated = 'USER NAME' THEN 1 ELSE 0 END) AS check_constraints
FROM   user_constraints
WHERE  table_name NOT IN ('EXT_FLIGHTS', 'STG_FLIGHTS')
AND    table_name NOT LIKE 'BIN$%'
GROUP  BY ROLLUP (table_name)
ORDER  BY GROUPING(table_name), table_name;

-- ---------- 3. Load report: every load, with rows read, loaded and rejected (requirement 2) ----------
SELECT load_id, source_file, started_at, finished_at,
       rows_read, rows_loaded, rows_rejected, run_by
FROM   load_report
ORDER  BY load_id;

-- ---------- 4. Rejected rows by reason: the bad rows are kept, with the reason (requirement 2) ----------
-- Load 1 is the real file (no rejects); load 6 is the deliberate bad-row test.
SELECT load_id, reason_code, COUNT(*) AS rejected_rows, MIN(reason_text) AS example_reason
FROM   rejected_rows
GROUP  BY load_id, reason_code
ORDER  BY load_id, reason_code;

-- ---------- 5. Users, roles and status: who may do what (requirement 4) ----------
SELECT u.user_id, u.username, u.full_name, r.role_name, u.status
FROM   users u
JOIN   roles r ON r.role_id = u.role_id
ORDER  BY u.user_id;

-- ---------- 6. Triggers (requirement 5): at least 4 besides history ----------
-- Business triggers: TRG_FLIGHTS_DERIVE, TRG_FLIGHTS_DAILY_STATS,
-- TRG_STATS_RAISE_ALERT, TRG_ALERTS_CLOSE_RULE. History triggers: the three
-- TRG_*_AUDIT ones.
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER  BY table_name, trigger_name;

-- ---------- 7. PL/SQL code objects (required PL/SQL features) ----------
-- Every status must be VALID (no compile errors).
SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY', 'PROCEDURE', 'FUNCTION', 'TRIGGER')
ORDER  BY object_type, object_name;

-- 7b. Option B: the procedures and functions of the API package, one per user action
SELECT procedure_name
FROM   user_procedures
WHERE  object_name = 'AEROSTATE_API' AND procedure_name IS NOT NULL
ORDER  BY subprogram_id;

-- ---------- 8. History: who did what and when (requirement 6) ----------
-- Only changes made after the audit triggers existed are recorded.
SELECT log_id, table_name, action, record_key, old_value, new_value, changed_by, changed_at
FROM   audit_log
ORDER  BY log_id DESC
FETCH FIRST 10 ROWS ONLY;
