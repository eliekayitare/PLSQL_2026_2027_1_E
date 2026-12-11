-- Phase 2: error test. Proves that every PKG_IMPORT rule works, using synthetic rows
-- with planted errors (tests/error_files/README.md lists each one and the expected result).
--   1. copy the test files into C:\uhis\data
--   2. point three external tables at them (schema-on-read: only the file name changes)
--   3. run the SAME package on them and check the results: PASS / FAIL
--   4. point the tables back at the real files and reload the real data
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@tests/phase2_error_test.sql'
-- It takes about 20 seconds (the real data is reloaded at the end).
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 150 PAGESIZE 100
WHENEVER SQLERROR CONTINUE

-- log in as a UHIS administrator: PKG_IMPORT refuses anyone else (R5)
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE
BEGIN
  pkg_security.login('&admin_user', '&admin_pw');
END;
/
UNDEFINE admin_pw

PROMPT ===== 1. Test files -> C:\uhis\data
HOST copy /Y tests\error_files\test_*.csv C:\uhis\data\

PROMPT ===== 2. Staging tables -> test files
ALTER TABLE stg_poverty   LOCATION ('test_poverty.csv');
ALTER TABLE stg_household LOCATION ('test_household.csv');
ALTER TABLE stg_person    LOCATION ('test_person.csv');

PROMPT ===== 3. Same package, test data
DECLARE
  l_hh_run  NUMBER;
  l_mem_run NUMBER;
  l_pass    PLS_INTEGER := 0;
  l_fail    PLS_INTEGER := 0;

  PROCEDURE check_it (p_name VARCHAR2, p_expected NUMBER, p_actual NUMBER) IS
  BEGIN
    IF p_expected = p_actual THEN
      l_pass := l_pass + 1;
      DBMS_OUTPUT.PUT_LINE('PASS  ' || RPAD(p_name, 58) || p_actual);
    ELSE
      l_fail := l_fail + 1;
      DBMS_OUTPUT.PUT_LINE('FAIL  ' || RPAD(p_name, 58) || p_actual || '  (expected ' || p_expected || ')');
    END IF;
  END check_it;

  FUNCTION run_value (p_run NUMBER, p_column VARCHAR2) RETURN NUMBER IS
    l_value NUMBER;
  BEGIN
    SELECT CASE p_column WHEN 'READ' THEN rows_read WHEN 'LOADED' THEN rows_loaded
                         WHEN 'CORRECTED' THEN rows_corrected ELSE rows_rejected END
      INTO l_value FROM import_run WHERE run_id = p_run;
    RETURN l_value;
  END run_value;

  FUNCTION issues (p_run NUMBER, p_reason VARCHAR2, p_column VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM rejected_record
     WHERE run_id = p_run AND reason_code = p_reason
       AND (p_column IS NULL OR column_name = p_column);
    RETURN l_n;
  END issues;

  FUNCTION one_value (p_sql VARCHAR2) RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    EXECUTE IMMEDIATE p_sql INTO l_n;
    RETURN l_n;
  END one_value;
BEGIN
  pkg_import.reset_loaded_data;
  pkg_import.load_households(l_hh_run);
  pkg_import.load_members(l_mem_run);

  DBMS_OUTPUT.PUT_LINE('--- households (run ' || l_hh_run || ')');
  check_it('rows read',                              10, run_value(l_hh_run, 'READ'));
  check_it('rows loaded',                             3, run_value(l_hh_run, 'LOADED'));
  check_it('rows corrected (water trip 900 min)',     1, run_value(l_hh_run, 'CORRECTED'));
  check_it('rows rejected',                           7, run_value(l_hh_run, 'REJECTED'));
  check_it('unknown district 99',                     1, issues(l_hh_run, 'BAD_VALUE', 'district'));
  check_it('weight 0 and weight "abc"',               2, issues(l_hh_run, 'BAD_VALUE', 'weight'));
  check_it('household of 45 persons',                 1, issues(l_hh_run, 'BAD_VALUE', 'member'));
  check_it('poverty code 7',                          1, issues(l_hh_run, 'BAD_VALUE', 'poverty'));
  check_it('missing household id',                    1, issues(l_hh_run, 'BAD_VALUE', 'hhid'));
  check_it('household 999001 twice (unique key)',     1, issues(l_hh_run, 'DB_ERROR'));
  check_it('999009 water_minutes set to NULL',        1,
           one_value('SELECT COUNT(*) FROM household WHERE eicv_hhid = ''999009'' AND water_minutes IS NULL'));

  DBMS_OUTPUT.PUT_LINE('--- members (run ' || l_mem_run || ')');
  check_it('rows read',                               7, run_value(l_mem_run, 'READ'));
  check_it('rows loaded',                             3, run_value(l_mem_run, 'LOADED'));
  check_it('rows corrected (age 150)',                1, run_value(l_mem_run, 'CORRECTED'));
  check_it('rows rejected',                           4, run_value(l_mem_run, 'REJECTED'));
  check_it('household rejected or unknown (NO_HH)',   2, issues(l_mem_run, 'NO_HH'));
  check_it('sex code 9',                              1, issues(l_mem_run, 'BAD_VALUE', 's1q1'));
  check_it('person 999001/1 twice (unique key)',      1, issues(l_mem_run, 'DB_ERROR'));
  check_it('age 150 stored as NULL',                  1,
           one_value('SELECT COUNT(*) FROM household_member m JOIN household h ON h.household_id = m.household_id'
                  || ' WHERE h.eicv_hhid = ''999001'' AND m.eicv_pid = 2 AND m.age IS NULL'));
  check_it('cannot move at all -> has_disability Y',  1,
           one_value('SELECT COUNT(*) FROM household_member m JOIN household h ON h.household_id = m.household_id'
                  || ' WHERE h.eicv_hhid = ''999010'' AND m.has_disability = ''Y'''));

  DBMS_OUTPUT.PUT_LINE('--- lineage: every issue names the file it really came from');
  check_it('issues logged against test_poverty.csv',  7,
           one_value('SELECT COUNT(*) FROM rejected_record WHERE run_id = ' || l_hh_run
                  || ' AND source_file = ''test_poverty.csv'''));
  check_it('issues logged against test_household.csv', 1,
           one_value('SELECT COUNT(*) FROM rejected_record WHERE run_id = ' || l_hh_run
                  || ' AND source_file = ''test_household.csv'''));
  check_it('issues logged against test_person.csv',   5,
           one_value('SELECT COUNT(*) FROM rejected_record WHERE run_id = ' || l_mem_run
                  || ' AND source_file = ''test_person.csv'''));

  DBMS_OUTPUT.PUT_LINE('--- result: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
END;
/

PROMPT ===== What the rejected test rows look like (REJECTED_RECORD)
COLUMN source_file FORMAT A18
COLUMN source_key  FORMAT A12
COLUMN column_name FORMAT A9
COLUMN raw_value   FORMAT A6
COLUMN reason_text FORMAT A55
SELECT source_file, source_row, source_key, column_name, raw_value, action, reason_text
  FROM rejected_record
 WHERE run_id >= (SELECT MAX(run_id) - 1 FROM import_run)
 ORDER BY run_id, source_row;

PROMPT ===== 4. Staging tables -> real files, reload the real data
ALTER TABLE stg_poverty   LOCATION ('eicv7_poverty.csv');
ALTER TABLE stg_household LOCATION ('eicv7_household.csv');
ALTER TABLE stg_person    LOCATION ('eicv7_person.csv');
BEGIN
  pkg_import.reset_loaded_data;
  pkg_import.load_all;
  pkg_assessment.assess_households;   -- the reset deleted every assessment: Q1, Q3 and scenarios need them
END;
/
SELECT 'real data back: ' || COUNT(*) || ' households (must be 15054)' AS check_result FROM household;
EXIT
