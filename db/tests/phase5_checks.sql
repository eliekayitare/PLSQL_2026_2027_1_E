-- Phase 5 checks: triggers T1-T5 and the history triggers. Every line must say PASS.
-- Each trigger is fired on purpose, often with SQL typed past the packages (as someone could
-- in SQL Developer), and the check reads what the trigger changed or refused.
-- Needs: the administrator, run_assessment.sql done, migrate/phase5_01_program_budget.sql run.
-- Creates two test analysts with RANDOM passwords. Changes to real households and
-- assessments are ROLLED BACK; the test scenarios are purged at the end (money returned).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@tests/phase5_checks.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON LINESIZE 160
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE

DECLARE
  l_admin    VARCHAR2(30)  := LOWER('&admin_user');
  l_admin_pw VARCHAR2(100) := '&admin_pw';
  l_pw1      VARCHAR2(20)  := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw2      VARCHAR2(20)  := DBMS_RANDOM.STRING('A', 10) || '7';
  l_start    TIMESTAMP     := SYSTIMESTAMP;
  l_name     VARCHAR2(80)  := 'T5_CHECK ' || TO_CHAR(SYSTIMESTAMP, 'DD-MON HH24:MI:SS');
  l_budget   CONSTANT NUMBER := 1000001;
  l_pass     PLS_INTEGER := 0;
  l_fail     PLS_INTEGER := 0;
  l_admin_id NUMBER;
  l_sid      NUMBER;          -- scenario A: small, approved
  l_sid2     NUMBER;          -- scenario B: large, pushes the programme over 90 %
  l_sid3     NUMBER;          -- scenario C: more than the money left
  l_a        NUMBER;          -- two allocation rows of scenario A
  l_b        NUMBER;
  l_total    NUMBER;          -- programme budget
  l_left0    NUMBER;          -- money left before the test
  l_big      NUMBER;
  l_hh       NUMBER;
  l_id       NUMBER;
  l_p        NUMBER;
  l_h        NUMBER;
  n          NUMBER;
  x          NUMBER;
  s          VARCHAR2(400);

  PROCEDURE check_it (p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    IF p_ok THEN l_pass := l_pass + 1; ELSE l_fail := l_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END, 6) || RPAD(p_name, 60) || p_detail);
  END check_it;

  -- run a statement that MUST fail with p_code (a failed statement undoes only itself)
  PROCEDURE expect_error (p_name VARCHAR2, p_code NUMBER, p_plsql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN ' || p_plsql || ' END;';
    check_it(p_name, FALSE, 'no error raised (expected ' || p_code || ')');
  EXCEPTION
    WHEN OTHERS THEN
      check_it(p_name, SQLCODE = p_code, 'ORA' || SQLCODE || ' ' || SUBSTR(SQLERRM, 12, 60));
  END expect_error;

  FUNCTION history_rows (p_table VARCHAR2, p_action VARCHAR2, p_key VARCHAR2) RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM audit_log
     WHERE table_name = p_table AND action = p_action AND record_key = p_key AND action_at >= l_start;
    RETURN l_n;
  END history_rows;

  FUNCTION money_left RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    SELECT remaining_funds INTO l_n FROM government_program WHERE code = 'DISTRICT_SERVICES';
    RETURN l_n;
  END money_left;

  -- a scenario through the normal path: create, allocate, submit (by the first analyst)
  FUNCTION submitted_scenario (p_name VARCHAR2, p_budget NUMBER) RETURN NUMBER IS
    l_new NUMBER;
  BEGIN
    pkg_security.login('t5_analyst', l_pw1);
    pkg_scenario.create_scenario(p_name, p_budget, 0.30, 0.35, 0.35, 0.4, 0.3, 0.3, l_new);
    pkg_scenario.allocate(l_new);
    pkg_scenario.submit(l_new);
    RETURN l_new;
  END submitted_scenario;

  -- locked scenarios can only go through the ADMIN purge; newest first (versions)
  PROCEDURE remove_test_data IS
  BEGIN
    pkg_security.login(l_admin, l_admin_pw);
    FOR r IN (SELECT scenario_id FROM policy_scenario WHERE created_by IN
                (SELECT user_id FROM system_user WHERE username IN ('t5_analyst', 't5_analyst2'))
               ORDER BY scenario_id DESC) LOOP
      pkg_scenario.purge_scenario(r.scenario_id);
    END LOOP;
    DELETE FROM system_user WHERE username IN ('t5_analyst', 't5_analyst2');
    COMMIT;
    pkg_security.logout;
  END remove_test_data;
BEGIN
  remove_test_data;                                 -- leftovers of an earlier, interrupted run
  SELECT total_budget, remaining_funds INTO l_total, l_left0
    FROM government_program WHERE code = 'DISTRICT_SERVICES';
  IF l_total = 0 THEN
    RAISE_APPLICATION_ERROR(-20000, 'run migrate/phase5_01_program_budget.sql first');
  END IF;

  pkg_security.login(l_admin, l_admin_pw);
  l_admin_id := pkg_security.current_user_id;
  pkg_security.create_user('t5_analyst',  l_pw1, 'Phase 5 test analyst one', 'ANALYST');
  pkg_security.create_user('t5_analyst2', l_pw2, 'Phase 5 test analyst two', 'ANALYST');

  DBMS_OUTPUT.PUT_LINE('--- installed');
  SELECT COUNT(*) INTO n FROM user_triggers
   WHERE status = 'ENABLED' AND trigger_name IN
     ('TRG_ALLOC_BUDGET', 'TRG_SCENARIO_LOCK', 'TRG_HOUSEHOLD_REVIEW', 'TRG_PROGRAM_FUNDS',
      'TRG_ASSESSMENT_SCORE', 'TRG_AUDIT_SCENARIO_PARAMETER', 'TRG_AUDIT_SERVICE_COST',
      'TRG_AUDIT_GOVERNMENT_PROGRAM', 'TRG_AUDIT_SYSTEM_USER');
  check_it('5 rule triggers + 4 history triggers, all enabled', n = 9, n || ' of 9');

  DBMS_OUTPUT.PUT_LINE('--- history of SYSTEM_USER');
  check_it('Both new users are in the history',
           history_rows('SYSTEM_USER', 'INSERT', 't5_analyst') = 1 AND history_rows('SYSTEM_USER', 'INSERT', 't5_analyst2') = 1,
           'by ' || l_admin);
  SELECT COUNT(*) INTO n FROM audit_log a JOIN system_user u
      ON INSTR(a.new_value, u.password_hash) > 0 OR INSTR(a.old_value, u.password_hash) > 0;
  check_it('No password hash anywhere in the history', n = 0, n || ' rows');

  DBMS_OUTPUT.PUT_LINE('--- T1 compound trigger on SCENARIO_ALLOCATION (R3, R6)');
  pkg_security.login('t5_analyst', l_pw1);
  pkg_scenario.create_scenario(l_name, l_budget, 0.30, 0.35, 0.35, 0.4, 0.3, 0.3, l_sid);
  pkg_scenario.allocate(l_sid);
  SELECT MAX(allocation_id) KEEP (DENSE_RANK LAST ORDER BY amount_rwf), MIN(allocation_id)
    INTO l_a, l_b FROM scenario_allocation WHERE scenario_id = l_sid;
  IF l_b = l_a THEN
    SELECT MAX(allocation_id) INTO l_b FROM scenario_allocation WHERE scenario_id = l_sid;
  END IF;
  expect_error('Typed SQL: 1 franc above the budget is refused', -20103,
    'UPDATE scenario_allocation SET amount_rwf = amount_rwf + 1 WHERE allocation_id = ' || l_a || ';');
  UPDATE scenario_allocation
     SET amount_rwf = amount_rwf + CASE WHEN allocation_id = l_a THEN -1 ELSE 1 END
   WHERE allocation_id IN (l_a, l_b);
  n := SQL%ROWCOUNT;
  SELECT SUM(amount_rwf) INTO x FROM scenario_allocation WHERE scenario_id = l_sid;
  check_it('Moving 1 franc between 2 districts in ONE statement is OK', n = 2 AND x = l_budget,
           n || ' rows, total still ' || x);
  ROLLBACK;                                         -- put the franc back
  expect_error('T2: a DRAFT budget below its allocations is refused', -20103,
    'UPDATE policy_scenario SET total_budget = 1000 WHERE scenario_id = ' || l_sid || ';');
  expect_error('T2: typed DRAFT -> APPROVED is refused', -20024,
    'UPDATE policy_scenario SET status = ''APPROVED'', approved_by = ' || l_admin_id ||
    ', approved_at = SYSTIMESTAMP WHERE scenario_id = ' || l_sid || ';');
  expect_error('T2: a new scenario cannot start APPROVED', -20024,
    'INSERT INTO policy_scenario (program_id, name, status, total_budget, share_health, share_education,' ||
    ' share_water, weight_poor, weight_health, weight_water, created_by, approved_by, approved_at)' ||
    ' SELECT program_id, ''zz_t5'', ''APPROVED'', 1, 0.3, 0.35, 0.35, 0.4, 0.3, 0.3, created_by, ' ||
    l_admin_id || ', SYSTIMESTAMP FROM policy_scenario WHERE scenario_id = ' || l_sid || ';');

  pkg_scenario.submit(l_sid);
  expect_error('T1/R6: allocations of a SUBMITTED scenario are locked', -20106,
    'UPDATE scenario_allocation SET amount_rwf = amount_rwf - 1 WHERE allocation_id = ' || l_a || ';');
  expect_error('T2/R6: the budget of a SUBMITTED scenario is locked', -20106,
    'UPDATE policy_scenario SET total_budget = 5 WHERE scenario_id = ' || l_sid || ';');

  DBMS_OUTPUT.PUT_LINE('--- T2 approval by typed SQL (R5)');
  pkg_security.logout;
  expect_error('Typed approval without a UHIS login is refused', -20011,
    'UPDATE policy_scenario SET status = ''APPROVED'', approved_by = ' || l_admin_id ||
    ', approved_at = SYSTIMESTAMP WHERE scenario_id = ' || l_sid || ';');
  pkg_security.login('t5_analyst2', l_pw2);
  expect_error('Typed approval naming someone else as approver is refused', -20012,
    'UPDATE policy_scenario SET status = ''APPROVED'', approved_by = ' || l_admin_id ||
    ', approved_at = SYSTIMESTAMP WHERE scenario_id = ' || l_sid || ';');

  DBMS_OUTPUT.PUT_LINE('--- T4 programme funds');
  pkg_scenario.approve(l_sid);
  check_it('Approval takes the budget from the programme', money_left = l_left0 - l_budget,
           TO_CHAR(l_left0, 'FM999,999,999,990') || ' -> ' || TO_CHAR(money_left, 'FM999,999,999,990'));
  SELECT COUNT(*), MAX(old_value || ' -> ' || new_value) INTO n, s FROM audit_log
   WHERE table_name = 'GOVERNMENT_PROGRAM' AND action = 'UPDATE' AND record_key = 'DISTRICT_SERVICES'
     AND username = 't5_analyst2' AND action_at >= l_start;
  check_it('History: the funds change, by the approving analyst', n = 1, SUBSTR(s, 1, 90));
  expect_error('T2/R6: an APPROVED scenario cannot change', -20106,
    'UPDATE policy_scenario SET name = ''renamed'' WHERE scenario_id = ' || l_sid || ';');
  expect_error('T2/R6: an APPROVED scenario cannot be deleted', -20106,
    'DELETE FROM policy_scenario WHERE scenario_id = ' || l_sid || ';');
  expect_error('T1/R6: its allocations cannot be deleted', -20106,
    'DELETE FROM scenario_allocation WHERE scenario_id = ' || l_sid || ';');

  l_big := money_left - ROUND(l_total * 0.05);      -- leaves 5 % of the budget: above the 90 % line
  l_sid2 := submitted_scenario(l_name || ' B', l_big);
  pkg_security.login('t5_analyst2', l_pw2);
  pkg_scenario.approve(l_sid2);
  SELECT COUNT(*), MAX(message) INTO n, s FROM alert WHERE scenario_id = l_sid2 AND alert_type = 'BUDGET';
  check_it('An ALERT when 90 % of the programme is committed', n = 1, SUBSTR(s, 1, 90));

  l_sid3 := submitted_scenario(l_name || ' C', money_left + 1);
  pkg_security.login('t5_analyst2', l_pw2);
  expect_error('R3: approval above the money left is refused', -20103, 'pkg_scenario.approve(' || l_sid3 || ');');
  SELECT status INTO s FROM policy_scenario WHERE scenario_id = l_sid3;
  check_it('... and that scenario stays SUBMITTED', s = 'SUBMITTED', s);

  DBMS_OUTPUT.PUT_LINE('--- ADMIN purge');
  expect_error('An analyst cannot purge', -20012, 'pkg_scenario.purge_scenario(' || l_sid2 || ');');
  pkg_security.login(l_admin, l_admin_pw);
  pkg_scenario.purge_scenario(l_sid2);
  check_it('Purging an APPROVED scenario returns its money', money_left = l_left0 - l_budget,
           TO_CHAR(money_left, 'FM999,999,999,990') || ' RWF left');
  SELECT COUNT(*) INTO n FROM alert WHERE scenario_id = l_sid2;
  check_it('... and removes its alerts', n = 0, n || ' alerts');

  DBMS_OUTPUT.PUT_LINE('--- T3 household review flag (rolled back)');
  SELECT MIN(v.household_id) INTO l_hh
    FROM vulnerability_assessment v JOIN household h ON h.household_id = v.household_id
   WHERE v.needs_review = 'N' AND h.consumption IS NOT NULL;   -- NULL + 1000 would be no change
  UPDATE household SET consumption = consumption WHERE household_id = l_hh;
  SELECT needs_review INTO s FROM vulnerability_assessment WHERE household_id = l_hh;
  check_it('Writing the same value again changes nothing', s = 'N', 'household ' || l_hh || ': ' || s);
  UPDATE household SET consumption = consumption + 1000 WHERE household_id = l_hh;
  SELECT needs_review INTO s FROM vulnerability_assessment WHERE household_id = l_hh;
  n := history_rows('VULNERABILITY_ASSESSMENT', 'REVIEW_FLAG', 'household ' || l_hh);
  check_it('A corrected consumption marks the assessment for review', s = 'Y' AND n = 1,
           'needs_review ' || s || ', ' || n || ' history row');
  ROLLBACK;
  SELECT needs_review INTO s FROM vulnerability_assessment WHERE household_id = l_hh;
  n := history_rows('VULNERABILITY_ASSESSMENT', 'REVIEW_FLAG', 'household ' || l_hh);
  check_it('ROLLBACK removes the flag AND its history row', s = 'N' AND n = 0,
           'needs_review ' || s || ', ' || n || ' rows');

  DBMS_OUTPUT.PUT_LINE('--- T5 need score (rolled back)');
  SELECT MIN(assessment_id) INTO l_id FROM vulnerability_assessment WHERE water_gap = 0 AND sanitation_gap = 0;
  SELECT poor_flag, health_gap INTO l_p, l_h FROM vulnerability_assessment WHERE assessment_id = l_id;
  UPDATE vulnerability_assessment SET water_gap = 1 WHERE assessment_id = l_id;
  SELECT need_score INTO x FROM vulnerability_assessment WHERE assessment_id = l_id;
  check_it('A corrected flag gives a corrected score', x = ROUND((l_p + l_h + 1) / 3, 4), 'score ' || x);
  UPDATE vulnerability_assessment SET need_score = 0.9999 WHERE assessment_id = l_id;
  SELECT need_score INTO x FROM vulnerability_assessment WHERE assessment_id = l_id;
  check_it('A score typed by hand is computed again', x = ROUND((l_p + l_h + 1) / 3, 4), 'score ' || x);
  ROLLBACK;
  SELECT COUNT(*), SUM(CASE WHEN need_score IS NULL
                              OR need_score <> ROUND((poor_flag + health_gap + GREATEST(water_gap, sanitation_gap)) / 3, 4)
                            THEN 1 ELSE 0 END)
    INTO n, x FROM vulnerability_assessment;
  check_it('Every stored score matches its flags', n > 0 AND x = 0, x || ' of ' || n || ' differ');

  DBMS_OUTPUT.PUT_LINE('--- history of SCENARIO_PARAMETER (rolled back)');
  UPDATE scenario_parameter SET param_value = param_value
   WHERE param_name = 'AFFORDABILITY_THRESHOLD' AND scenario_id IS NULL;
  n := history_rows('SCENARIO_PARAMETER', 'UPDATE', 'global:AFFORDABILITY_THRESHOLD');
  check_it('An UPDATE that changes nothing leaves no history', n = 0, n || ' rows');
  UPDATE scenario_parameter SET param_value = param_value + 1
   WHERE param_name = 'AFFORDABILITY_THRESHOLD' AND scenario_id IS NULL;
  SELECT COUNT(*), MAX(username || ': ' || old_value || ' -> ' || new_value) INTO n, s FROM audit_log
   WHERE table_name = 'SCENARIO_PARAMETER' AND record_key = 'global:AFFORDABILITY_THRESHOLD' AND action_at >= l_start;
  check_it('A real change is in the history: who, old, new', n = 1, SUBSTR(s, 1, 90));
  ROLLBACK;
  n := history_rows('SCENARIO_PARAMETER', 'UPDATE', 'global:AFFORDABILITY_THRESHOLD');
  check_it('A rolled-back change leaves no history', n = 0, n || ' rows');

  pkg_security.logout;
  remove_test_data;
  check_it('Clean-up: all test money is back in the programme', money_left = l_left0,
           TO_CHAR(money_left, 'FM999,999,999,990') || ' RWF');
  SELECT COUNT(*) INTO n FROM audit_log WHERE action = 'SCENARIO_PURGE' AND action_at >= l_start;
  check_it('Every purge is audited', n >= 3, n || ' purges');
  DBMS_OUTPUT.PUT_LINE('--- result: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('STOPPED by an unexpected error: ' || SQLERRM);
    DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    ROLLBACK;
    pkg_security.logout;
    BEGIN
      remove_test_data;
    EXCEPTION
      WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Clean-up failed too: ' || SQLERRM);
    END;
    DBMS_OUTPUT.PUT_LINE('--- so far: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
END;
/
UNDEFINE admin_pw
EXIT
