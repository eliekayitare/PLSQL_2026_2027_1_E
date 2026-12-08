-- Phase 2.5: compile PKG_IMPORT, load the EICV7 data, print the load report.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_import.sql'
-- To load again from scratch: EXEC pkg_import.reset_loaded_data  (then run this file again)
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF LINESIZE 150 PAGESIZE 100
@@03_packages/pkg_import.sql

PROMPT ===== Loading households
DECLARE
  l_run_id NUMBER;
BEGIN
  pkg_import.load_households(l_run_id);
  DBMS_OUTPUT.PUT_LINE('import run ' || l_run_id || ' finished');
END;
/

PROMPT ===== Load report (IMPORT_RUN)
COLUMN run_id FORMAT 999
COLUMN source_file FORMAT A42
COLUMN status FORMAT A7
COLUMN seconds FORMAT 990.9
SELECT run_id, source_file, rows_read, rows_loaded, rows_corrected, rows_rejected, status,
       EXTRACT(SECOND FROM (finished_at - started_at))
       + 60 * EXTRACT(MINUTE FROM (finished_at - started_at)) AS seconds
  FROM import_run ORDER BY run_id;

PROMPT ===== Issues by reason (REJECTED_RECORD)
COLUMN reason_code FORMAT A10
COLUMN column_name FORMAT A10
COLUMN action FORMAT A9
SELECT run_id, action, reason_code, column_name, COUNT(*) AS issues
  FROM rejected_record GROUP BY run_id, action, reason_code, column_name ORDER BY run_id, action;

PROMPT ===== Households loaded, by poverty status (weighted = share of Rwanda)
COLUMN poverty_status FORMAT A13
COLUMN pct_weighted FORMAT 990.0
SELECT poverty_status, COUNT(*) AS households,
       ROUND(100 * RATIO_TO_REPORT(SUM(weight * hh_size)) OVER (), 1) AS pct_weighted
  FROM household GROUP BY poverty_status ORDER BY poverty_status;
EXIT
