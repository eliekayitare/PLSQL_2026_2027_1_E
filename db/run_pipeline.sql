-- ONE file for the whole data refresh: import the 7 EICV7 files -> assessment -> forecast 2027.
-- The same chain the job UHIS_AUTO_LOAD runs by itself when HOUSEHOLD is empty (pkg_pipeline).
-- Needs the files in C:\uhis\data (never in git: NISR licence).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_pipeline.sql'
SET SERVEROUTPUT ON SIZE UNLIMITED FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE
WHENEVER SQLERROR EXIT FAILURE
BEGIN
  pkg_security.login(q'[&admin_user]', q'[&admin_pw]');
END;
/
UNDEFINE admin_pw
PROMPT ===== Running: import -> assessment -> forecast (a few minutes)
BEGIN
  pkg_pipeline.run_all;
END;
/
WHENEVER SQLERROR CONTINUE

PROMPT ===== 1. Import runs just made (IMPORT_RUN)
COLUMN source_file FORMAT A40
COLUMN status FORMAT A7
SELECT run_id, source_file, rows_read, rows_loaded, rows_corrected, rows_rejected, status
  FROM import_run WHERE run_id > (SELECT MAX(run_id) - 7 FROM import_run) ORDER BY run_id;

PROMPT ===== 2. Q1 after the refresh: the 5 districts with the greatest need
COLUMN district FORMAT A12
SELECT need_rank, district, need_index, poor_pct FROM v_district_need WHERE need_rank <= 5 ORDER BY need_rank;

PROMPT ===== 3. Forecast alerts written by trigger T6
COLUMN severity FORMAT A9
SELECT severity, COUNT(*) AS alerts FROM alert WHERE alert_type = 'FORECAST' GROUP BY severity ORDER BY 1;

PROMPT ===== 4. Audit
COLUMN username FORMAT A15
COLUMN action FORMAT A16
COLUMN new_value FORMAT A70
SELECT username, action, new_value FROM audit_log
 WHERE action IN ('PIPELINE_RUN', 'PIPELINE_FAILED') ORDER BY audit_id DESC FETCH FIRST 3 ROWS ONLY;

BEGIN pkg_security.logout; END;
/
EXIT
