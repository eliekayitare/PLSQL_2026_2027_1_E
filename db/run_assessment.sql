-- Phase 4.1: assess every household, then answer Q1 (which districts have the greatest need?).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_assessment.sql'
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
ACCEPT app_user CHAR DEFAULT 'admin' PROMPT 'UHIS username (ANALYST or ADMIN) [admin]: '
ACCEPT app_pw   CHAR PROMPT 'Password: ' HIDE
-- stop at once if the login fails (no point running the rest)
WHENEVER SQLERROR EXIT FAILURE
BEGIN
  pkg_security.login('&app_user', '&app_pw');
  pkg_assessment.assess_households;
END;
/
WHENEVER SQLERROR CONTINUE
UNDEFINE app_pw

PROMPT ===== Rwanda (population-weighted, %)
COLUMN measure FORMAT A44
COLUMN value   FORMAT 990.00
SELECT 'poor (must be 27.37)' AS measure,
       ROUND(100 * SUM(h.weight * h.hh_size * v.poor_flag) / SUM(h.weight * h.hh_size), 2) AS value
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'water gap (no basic water service)',
       ROUND(100 * SUM(h.weight * h.hh_size * v.water_gap) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'sanitation gap (no improved toilet)',
       ROUND(100 * SUM(h.weight * h.hh_size * v.sanitation_gap) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'health gap (> 60 min to a health facility)',
       ROUND(100 * SUM(h.weight * h.hh_size * v.health_gap) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
UNION ALL SELECT 'catastrophic health spending',
       ROUND(100 * SUM(CASE WHEN v.is_catastrophic = 'Y' THEN h.weight * h.hh_size END) / SUM(h.weight * h.hh_size), 2)
  FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id;

PROMPT ===== Q1: the 10 districts with the greatest need
COLUMN district FORMAT A12
COLUMN province FORMAT A18
SELECT need_rank, district, province, need_index, poor_pct, health_gap_pct, wash_gap_pct,
       catastrophic_pct, priced_out_pct
  FROM v_district_need WHERE need_rank <= 10 ORDER BY need_rank;
EXIT
