-- Phase 4 checks: assessment (Q1), scenarios (Q2), Mutuelle (Q3), connections (Q4), support (Q5),
-- rules R3 R4 R5 R6, four-eyes, reset_password. Every line must say PASS.
-- Needs: the administrator, run_assessment.sql done, the connection costs (SERVICE_COST).
-- Creates four test users with RANDOM passwords; at the end deletes their test scenarios and
-- the users (their audit rows stay: history).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@tests/phase4_checks.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON LINESIZE 150
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE

DECLARE
  l_admin    VARCHAR2(30)  := LOWER('&admin_user');
  l_admin_pw VARCHAR2(100) := '&admin_pw';
  -- random passwords: letters + a digit, never written anywhere
  l_pw_a1    VARCHAR2(20) := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw_a2    VARCHAR2(20) := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw_bo    VARCHAR2(20) := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw_au    VARCHAR2(20) := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw_new   VARCHAR2(20) := DBMS_RANDOM.STRING('A', 10) || '8';
  l_start    TIMESTAMP := SYSTIMESTAMP;
  l_name     VARCHAR2(80) := 'T_CHECK ' || TO_CHAR(SYSTIMESTAMP, 'DD-MON HH24:MI:SS');
  l_budget   CONSTANT NUMBER := 1000001;          -- odd on purpose: rounding must still be exact
  l_pass     PLS_INTEGER := 0;
  l_fail     PLS_INTEGER := 0;
  l_sid      NUMBER;
  l_sid2     NUMBER;
  l_sid3     NUMBER;
  l_new      NUMBER;
  n          NUMBER;
  m          NUMBER;
  x          NUMBER;
  s          VARCHAR2(30);
  l_thr      NUMBER;

  PROCEDURE check_it (p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    IF p_ok THEN l_pass := l_pass + 1; ELSE l_fail := l_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END, 6) || RPAD(p_name, 56) || p_detail);
  END check_it;

  -- run a PL/SQL statement that MUST fail with p_code
  PROCEDURE expect_error (p_name VARCHAR2, p_code NUMBER, p_plsql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN ' || p_plsql || ' END;';
    check_it(p_name, FALSE, 'no error raised (expected ' || p_code || ')');
  EXCEPTION
    WHEN OTHERS THEN
      check_it(p_name, SQLCODE = p_code, 'ORA' || SQLCODE || ' ' || SUBSTR(SQLERRM, 12, 50));
  END expect_error;

  FUNCTION audit_count (p_action VARCHAR2) RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM audit_log WHERE action = p_action AND action_at >= l_start;
    RETURN l_n;
  END audit_count;

  -- test scenarios first (they point to the test users), then the users. Since phase 5 the
  -- triggers lock submitted and approved scenarios, so only an ADMIN purge may delete them:
  -- newest first, because a version points to its parent. Purging an approved scenario
  -- gives its money back to the programme (T4).
  PROCEDURE remove_test_data IS
  BEGIN
    pkg_security.login(l_admin, l_admin_pw);
    FOR r IN (SELECT scenario_id FROM policy_scenario WHERE created_by IN
                (SELECT user_id FROM system_user WHERE username IN ('t_analyst', 't_analyst2', 't_budget', 't_auditor'))
               ORDER BY scenario_id DESC) LOOP
      pkg_scenario.purge_scenario(r.scenario_id);
    END LOOP;
    DELETE FROM system_user WHERE username IN ('t_analyst', 't_analyst2', 't_budget', 't_auditor');
    COMMIT;
    pkg_security.logout;
  END remove_test_data;
BEGIN
  remove_test_data;                                 -- leftovers of an earlier, interrupted run
  pkg_security.login(l_admin, l_admin_pw);
  pkg_security.create_user('t_analyst',  l_pw_a1, 'Test analyst one', 'ANALYST');
  pkg_security.create_user('t_analyst2', l_pw_a2, 'Test analyst two', 'ANALYST');
  pkg_security.create_user('t_budget',   l_pw_bo, 'Test budget officer', 'BUDGET_OFFICER');
  pkg_security.create_user('t_auditor',  l_pw_au, 'Test auditor', 'AUDITOR');

  DBMS_OUTPUT.PUT_LINE('--- Q1 assessment and district need');
  SELECT COUNT(*) INTO n FROM household;
  SELECT COUNT(*) INTO m FROM vulnerability_assessment;
  check_it('Every household is assessed', n = m AND n > 0, m || ' of ' || n);
  SELECT ROUND(100 * SUM(h.weight * h.hh_size * v.poor_flag) / SUM(h.weight * h.hh_size), 2) INTO x
    FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id;
  check_it('Poverty rate from the assessment = NISR 27.37 %', x = 27.37, x || ' %');
  SELECT COUNT(*) INTO n FROM vulnerability_assessment WHERE capacity_to_pay_rwf <= 0;
  SELECT COUNT(*) INTO m FROM household WHERE poverty_status = 'EXTREME_POOR';
  check_it('Capacity to pay <= 0 exactly for the extreme poor', n = m, n || ' and ' || m);
  SELECT COUNT(*), MIN(need_rank), MAX(need_index), MIN(need_index) INTO n, m, x, l_thr FROM v_district_need;
  check_it('30 districts ranked, need index within 0..1', n = 30 AND m = 1 AND x <= 1 AND l_thr >= 0,
           n || ' districts, index ' || l_thr || '..' || x);
  expect_error('Missing rule limit raises -20020', -20020,
               'IF pkg_assessment.param(''NO_SUCH_LIMIT'') IS NULL THEN NULL; END IF;');

  DBMS_OUTPUT.PUT_LINE('--- Q2 scenarios: R5 roles');
  pkg_security.login('t_budget', l_pw_bo);
  expect_error('R5: a BUDGET_OFFICER cannot create a scenario', -20012,
    'DECLARE i NUMBER; BEGIN pkg_scenario.create_scenario(''x'', 100, 0.3, 0.3, 0.4, 0.4, 0.3, 0.3, i); END;');
  pkg_security.login(l_admin, l_admin_pw);
  expect_error('R5: an ADMIN cannot create a scenario', -20012,
    'DECLARE i NUMBER; BEGIN pkg_scenario.create_scenario(''x'', 100, 0.3, 0.3, 0.4, 0.4, 0.3, 0.3, i); END;');

  DBMS_OUTPUT.PUT_LINE('--- Q2 scenarios: values and allocation');
  pkg_security.login('t_analyst', l_pw_a1);
  expect_error('Shares that do not add up to 1 are refused', -20021,
    'DECLARE i NUMBER; BEGIN pkg_scenario.create_scenario(''x'', 100, 0.5, 0.4, 0.3, 0.4, 0.3, 0.3, i); END;');
  expect_error('A budget with cents is refused', -20021,
    'DECLARE i NUMBER; BEGIN pkg_scenario.create_scenario(''x'', 100.5, 0.3, 0.3, 0.4, 0.4, 0.3, 0.3, i); END;');
  pkg_scenario.create_scenario(l_name, l_budget, 0.30, 0.35, 0.35, 0.4, 0.3, 0.3, l_sid);
  SELECT status, version_no INTO s, n FROM policy_scenario WHERE scenario_id = l_sid;
  check_it('A new scenario is DRAFT version 1', s = 'DRAFT' AND n = 1, s || ' v' || n);
  expect_error('The same name twice is refused', -20021,
    'DECLARE i NUMBER; BEGIN pkg_scenario.create_scenario(''' || l_name || ''', 100, 0.3, 0.3, 0.4, 0.4, 0.3, 0.3, i); END;');
  expect_error('Submit without an allocation is refused', -20024, 'pkg_scenario.submit(' || l_sid || ');');

  pkg_scenario.allocate(l_sid);
  SELECT COUNT(*), SUM(amount_rwf), SUM(CASE WHEN amount_rwf <> TRUNC(amount_rwf) THEN 1 ELSE 0 END)
    INTO n, m, x FROM scenario_allocation WHERE scenario_id = l_sid;
  check_it('Allocation: 30 districts x 3 groups', n = 90, n || ' amounts');
  check_it('R3: amounts add up to the budget exactly', m = l_budget, m || ' of ' || l_budget);
  check_it('Amounts are whole francs', x = 0, x || ' amounts with cents');
  SELECT MAX(ABS(g.amount - s.total_budget * CASE g.service_group WHEN 'HEALTH'    THEN s.share_health
                                                                   WHEN 'EDUCATION' THEN s.share_education
                                                                   ELSE s.share_water END))
    INTO x
    FROM (SELECT service_group, SUM(amount_rwf) AS amount FROM scenario_allocation
           WHERE scenario_id = l_sid GROUP BY service_group) g
   CROSS JOIN policy_scenario s WHERE s.scenario_id = l_sid;
  check_it('Each group gets its share (less than 1 franc off)', x < 1, x || ' RWF');
  SELECT ABS(SUM(need_share) - 1) INTO x FROM scenario_allocation
   WHERE scenario_id = l_sid AND service_group = 'HEALTH';
  check_it('District need shares add up to 1', x < 0.000001, 'off by ' || x);

  DBMS_OUTPUT.PUT_LINE('--- Q2 scenarios: workflow, four-eyes, R6');
  pkg_scenario.submit(l_sid);
  expect_error('Four-eyes: the creator cannot approve', -20023, 'pkg_scenario.approve(' || l_sid || ');');
  expect_error('R6: a SUBMITTED scenario cannot change', -20106,
    'pkg_scenario.update_scenario(' || l_sid || ', 100, 0.3, 0.3, 0.4, 0.4, 0.3, 0.3);');
  expect_error('R6: a SUBMITTED scenario cannot be re-allocated', -20106, 'pkg_scenario.allocate(' || l_sid || ');');
  pkg_scenario.create_scenario(l_name || ' R', l_budget, 0.30, 0.35, 0.35, 0.4, 0.3, 0.3, l_sid2);
  pkg_scenario.allocate(l_sid2);
  pkg_scenario.submit(l_sid2);

  pkg_security.login('t_auditor', l_pw_au);
  expect_error('R5: an AUDITOR cannot approve', -20012, 'pkg_scenario.approve(' || l_sid || ');');

  pkg_security.login('t_analyst2', l_pw_a2);
  pkg_scenario.approve(l_sid);
  SELECT status, CASE WHEN approved_by <> created_by AND approved_at IS NOT NULL THEN 1 ELSE 0 END
    INTO s, m FROM policy_scenario WHERE scenario_id = l_sid;
  check_it('Another analyst approves (approver and time stored)', s = 'APPROVED' AND m = 1, s);
  expect_error('Reject needs a reason', -20021, 'pkg_scenario.reject(' || l_sid2 || ', NULL);');
  pkg_scenario.reject(l_sid2, 'test of the reject step');
  SELECT status INTO s FROM policy_scenario WHERE scenario_id = l_sid2;
  check_it('A submitted scenario can be rejected', s = 'REJECTED', s);
  expect_error('Approve after reject is refused', -20024, 'pkg_scenario.approve(' || l_sid2 || ');');
  expect_error('R6: an APPROVED scenario cannot change', -20106,
    'pkg_scenario.update_scenario(' || l_sid || ', 100, 0.3, 0.3, 0.4, 0.4, 0.3, 0.3);');
  pkg_scenario.new_version(l_sid, l_new);
  SELECT version_no, parent_id, status INTO n, m, s FROM policy_scenario WHERE scenario_id = l_new;
  check_it('new_version: v2, DRAFT, parent = v1', n = 2 AND m = l_sid AND s = 'DRAFT', 'v' || n || ' ' || s || ' parent ' || m);
  SELECT COUNT(*) INTO n FROM scenario_allocation WHERE scenario_id = l_new;
  check_it('The new version must be allocated again', n = 0, n || ' amounts');
  expect_error('new_version of a DRAFT is refused', -20024,
    'DECLARE i NUMBER; BEGIN pkg_scenario.new_version(' || l_new || ', i); END;');
  pkg_scenario.update_scenario(l_new, 2000000, 0.40, 0.30, 0.30, 0.4, 0.3, 0.3);
  SELECT total_budget INTO n FROM policy_scenario WHERE scenario_id = l_new;
  check_it('A DRAFT version can change', n = 2000000, 'budget ' || n);

  DBMS_OUTPUT.PUT_LINE('--- Q3 Mutuelle simulator, R4');
  l_thr := pkg_assessment.param('AFFORDABILITY_THRESHOLD');
  SELECT ROUND(SUM(h.weight)) INTO n
    FROM household h JOIN vulnerability_assessment v ON v.household_id = h.household_id
   WHERE v.capacity_to_pay_rwf <= 0 OR v.affordability_ratio > l_thr;
  SELECT SUM(priced_out) INTO m FROM TABLE(pkg_mutuelle.simulate);
  check_it('Flat 3,000: priced out = the assessment rule', ABS(n - m) <= 30, m || ' and ' || n || ' households');
  SELECT SUM(covered_by_subsidy), SUM(subsidy_cost_rwf) INTO n, m FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 0));
  check_it('No subsidy: nobody covered, no cost', n = 0 AND m = 0, n || ' covered, ' || m || ' RWF');
  SELECT COUNT(*) INTO n FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 10000))
   WHERE ABS(covered_by_subsidy + still_priced_out - priced_out) > 1;
  check_it('Covered + still priced out = priced out (each district)', n = 0, n || ' districts differ');
  SELECT SUM(still_priced_out) INTO n FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 30000));
  SELECT SUM(still_priced_out) INTO m FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 10000));
  check_it('A bigger subsidy leaves fewer priced out', n < m, n || ' < ' || m);
  expect_error('R4: subsidy above the maximum is refused', -20104,
    'DECLARE i NUMBER; BEGIN SELECT COUNT(*) INTO i FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 30001)); END;');
  expect_error('A negative contribution is refused', -20025,
    'DECLARE i NUMBER; BEGIN SELECT COUNT(*) INTO i FROM TABLE(pkg_mutuelle.simulate(p_q1 => -1)); END;');

  DBMS_OUTPUT.PUT_LINE('--- Q4 connection ranking (greedy)');
  SELECT SUM(funded_cost_rwf), MIN(budget_left_rwf), SUM(CASE WHEN status = 'PARTIAL' THEN 1 ELSE 0 END)
    INTO n, m, x FROM TABLE(pkg_infrastructure.rank_connections(10000000000));
  check_it('Never spends more than the budget', n <= 10000000000, n || ' RWF');
  check_it('Money left cannot buy one more connection', m < 56000 AND m >= 0, m || ' RWF left');
  check_it('At most one project is funded in part', x <= 1, x || ' partial');
  SELECT COUNT(*) INTO n FROM (
    SELECT poor_per_million_rwf AS r, LAG(poor_per_million_rwf) OVER (ORDER BY priority) AS prev
      FROM TABLE(pkg_infrastructure.rank_connections(10000000000)))
   WHERE r > prev;
  check_it('Projects come in order of poor households per franc', n = 0, n || ' out of order');
  SELECT SUM(CASE WHEN status <> 'FUNDED' THEN 1 ELSE 0 END), MIN(budget_left_rwf) + SUM(funded_cost_rwf)
    INTO n, m FROM TABLE(pkg_infrastructure.rank_connections(10000000000000, 'WATER'));
  check_it('A budget larger than the need funds everything', n = 0 AND m = 10000000000000, n || ' not funded');
  expect_error('An unknown service is refused', -20025,
    'DECLARE i NUMBER; BEGIN SELECT COUNT(*) INTO i FROM TABLE(pkg_infrastructure.rank_connections(1000, ''GAS'')); END;');

  pkg_security.login('t_auditor', l_pw_au);
  expect_error('An AUDITOR cannot run simulations', -20012,
    'DECLARE i NUMBER; BEGIN SELECT COUNT(*) INTO i FROM TABLE(pkg_mutuelle.simulate); END;');
  pkg_security.login('t_budget', l_pw_bo);
  SELECT COUNT(*) INTO n FROM TABLE(pkg_infrastructure.rank_connections(1000000));
  check_it('A BUDGET_OFFICER can run the ranking', n > 0, n || ' projects');

  DBMS_OUTPUT.PUT_LINE('--- Q5 support compared with need');
  SELECT COUNT(*), SUM(supported) INTO n, m FROM v_support_by_quintile;
  SELECT ROUND(SUM(weight * supported)) INTO x FROM v_household_support;
  check_it('5 quintiles; their totals match the households', n = 5 AND ABS(m - x) <= 5, m || ' and ' || x);
  SELECT COUNT(*), SUM(CASE WHEN ABS(poor_covered_pct + exclusion_error_pct - 100) > 0.1 THEN 1 ELSE 0 END)
    INTO n, m FROM v_support_vs_need;
  check_it('30 districts; coverage + exclusion error = 100 %', n = 30 AND m = 0, n || ' districts, ' || m || ' wrong');
  SELECT ROUND(SUM(support_share_pct)), ROUND(SUM(need_share_pct)) INTO n, m FROM v_support_vs_need;
  check_it('Support shares and need shares each add up to 100 %', n = 100 AND m = 100, n || ' and ' || m);

  DBMS_OUTPUT.PUT_LINE('--- reset_password');
  pkg_security.login('t_analyst', l_pw_a1);
  expect_error('An analyst cannot reset passwords', -20012,
    'pkg_security.reset_password(''t_analyst2'', ''' || l_pw_new || ''');');
  pkg_security.login(l_admin, l_admin_pw);
  expect_error('Admin cannot reset their own password here', -20017,
    'pkg_security.reset_password(''' || l_admin || ''', ''' || l_pw_new || ''');');
  expect_error('Reset of an unknown user is refused', -20017,
    'pkg_security.reset_password(''nobody_here'', ''' || l_pw_new || ''');');
  pkg_security.reset_password('t_analyst', l_pw_new);
  expect_error('After a reset the old password fails', -20010,
    'pkg_security.login(''t_analyst'', ''' || l_pw_a1 || ''');');
  pkg_security.login('t_analyst', l_pw_new);
  check_it('After a reset the new password works', pkg_security.current_username = 't_analyst', pkg_security.current_username);

  DBMS_OUTPUT.PUT_LINE('--- audit');
  check_it('Scenario steps are audited',
           audit_count('SCENARIO_CREATE') = 2 AND audit_count('SCENARIO_ALLOCATE') = 2
           AND audit_count('SCENARIO_SUBMIT') = 2 AND audit_count('SCENARIO_APPROVE') = 1
           AND audit_count('SCENARIO_REJECT') = 1 AND audit_count('SCENARIO_VERSION') = 1
           AND audit_count('SCENARIO_UPDATE') = 1,
           'create ' || audit_count('SCENARIO_CREATE') || ', approve ' || audit_count('SCENARIO_APPROVE')
           || ', reject ' || audit_count('SCENARIO_REJECT') || ', version ' || audit_count('SCENARIO_VERSION'));
  SELECT COUNT(*) INTO n FROM audit_log
   WHERE action = 'ACCESS_DENIED' AND action_at >= l_start AND new_value = 'tried to approve own scenario';
  check_it('Refused self-approval is audited', n = 1, n || ' row');
  check_it('Simulations and rankings are audited',
           audit_count('MUTUELLE_SIMULATION') > 0 AND audit_count('CONNECTION_RANKING') > 0,
           audit_count('MUTUELLE_SIMULATION') || ' simulations, ' || audit_count('CONNECTION_RANKING') || ' rankings');
  check_it('Password reset is audited', audit_count('PASSWORD_RESET') = 1, audit_count('PASSWORD_RESET') || ' row');
  SELECT COUNT(*) INTO n FROM audit_log
   WHERE action_at >= l_start
     AND (INSTR(new_value, l_pw_a1) > 0 OR INSTR(new_value, l_pw_a2) > 0 OR INSTR(new_value, l_pw_bo) > 0
          OR INSTR(new_value, l_pw_au) > 0 OR INSTR(new_value, l_pw_new) > 0);
  check_it('No password in the audit log', n = 0, n || ' rows');

  pkg_security.logout;
  remove_test_data;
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
