-- =======================================================================================
-- SafeHer | 05_run_load_and_tests.sql
-- PURPOSE:   Tests the security rules, runs the real load, and  prints the load report.
-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED


DECLARE
  v_id NUMBER;
BEGIN
  SELECT user_id INTO v_id FROM app_users WHERE username = 'analyst1';
  safeher_load_pkg.run_load(v_id);
  DBMS_OUTPUT.PUT_LINE('TEST 1: PROBLEM, the analyst was allowed');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('TEST 1 (analyst)        -> ' || SQLERRM);
END;
/


DECLARE
  v_id NUMBER;
BEGIN
  SELECT user_id INTO v_id FROM app_users WHERE username = 'old_admin';
  safeher_load_pkg.run_load(v_id);
  DBMS_OUTPUT.PUT_LINE('TEST 2: PROBLEM, the inactive admin was allowed');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('TEST 2 (inactive admin) -> ' || SQLERRM);
END;
/


BEGIN
  safeher_load_pkg.run_load(99999);
  DBMS_OUTPUT.PUT_LINE('TEST 3: PROBLEM, an unknown user was allowed');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('TEST 3 (unknown user)   -> ' || SQLERRM);
END;
/


DECLARE
  v_id NUMBER;
BEGIN
  SELECT user_id INTO v_id FROM app_users WHERE username = 'admin1';
  safeher_load_pkg.run_load(v_id);
  safeher_load_pkg.print_report;
END;
/


SELECT COUNT(*) AS countries_loaded       FROM countries;
SELECT is_region, COUNT(*) AS how_many    FROM countries GROUP BY is_region;
SELECT topic, COUNT(*) AS indicators      FROM indicators GROUP BY topic ORDER BY topic;
SELECT COUNT(*) AS clean_values           FROM indicator_values;
SELECT reason, COUNT(*) AS how_many       FROM rejected_rows GROUP BY reason ORDER BY how_many DESC;
SELECT action, COUNT(*) AS how_many       FROM audit_log GROUP BY action;