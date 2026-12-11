-- Phase 2.5: compile PKG_IMPORT, load the EICV7 data, print the load report.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_import.sql'
-- Re-runnable: it empties the curated tables first. IMPORT_RUN and REJECTED_RECORD keep every run.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 150 PAGESIZE 100
@@03_packages/pkg_import.sql

-- log in as a UHIS administrator: PKG_IMPORT refuses anyone else (R5)
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE
BEGIN
  pkg_security.login('&admin_user', '&admin_pw');
END;
/
UNDEFINE admin_pw

PROMPT ===== Emptying the curated tables, then loading households, members, services, support
BEGIN
  pkg_import.reset_loaded_data;
  pkg_import.load_all;
  pkg_assessment.assess_households;   -- the reset deleted every assessment: Q1, Q3 and scenarios need them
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
  FROM import_run
 WHERE run_id > (SELECT MAX(run_id) - 7 FROM import_run)   -- the seven runs just made
 ORDER BY run_id;

PROMPT ===== Issues by reason (REJECTED_RECORD)
COLUMN reason_code FORMAT A10
COLUMN column_name FORMAT A10
COLUMN action FORMAT A9
SELECT run_id, action, reason_code, column_name, COUNT(*) AS issues
  FROM rejected_record
 WHERE run_id > (SELECT MAX(run_id) - 7 FROM import_run)
 GROUP BY run_id, action, reason_code, column_name ORDER BY run_id, action;

PROMPT ===== Households loaded, by poverty status (weighted = share of Rwanda)
COLUMN poverty_status FORMAT A13
COLUMN pct_weighted FORMAT 990.0
SELECT poverty_status, COUNT(*) AS households,
       ROUND(100 * RATIO_TO_REPORT(SUM(weight * hh_size)) OVER (), 1) AS pct_weighted
  FROM household GROUP BY poverty_status ORDER BY poverty_status;

PROMPT ===== Programme support loaded (weighted households = households in Rwanda)
COLUMN code FORMAT A8
COLUMN weighted_households FORMAT 999,999,990
COLUMN total_rwf FORMAT 999,999,999,990
SELECT g.code, COUNT(*) AS households, ROUND(SUM(h.weight)) AS weighted_households,
       SUM(b.amount_rwf) AS total_rwf
  FROM beneficiary_support b
  JOIN government_program g ON g.program_id = b.program_id
  JOIN household h          ON h.household_id = b.household_id
 GROUP BY g.code ORDER BY g.code;

PROMPT ===== Spending loaded, by category (RWF per year)
COLUMN category FORMAT A10
SELECT category, COUNT(*) AS rows_loaded, COUNT(DISTINCT household_id) AS households,
       SUM(amount_rwf) AS total_rwf
  FROM household_expenditure GROUP BY category ORDER BY category;
EXIT
