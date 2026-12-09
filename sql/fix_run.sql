-- fix_run.sql : re-applies the corrected objects, shows any compile errors,
-- then seeds the users and runs the ETL (both scripts are re-runnable).
PROMPT ===== recompile corrected objects =====
@@05_triggers.sql
@@08_pkg_admin.sql
@@12_grants.sql
ALTER PACKAGE pkg_data_ops COMPILE;
PROMPT ===== compile errors (should be "no rows selected") =====
SET LINESIZE 200
COLUMN text FORMAT A120
SELECT name, type, line, position, text FROM user_errors ORDER BY name, sequence;
SELECT object_type, object_name FROM user_objects WHERE status = 'INVALID';
PROMPT ===== users =====
@@13_seed_users.sql
PROMPT ===== ETL =====
@@14_run_etl.sql
