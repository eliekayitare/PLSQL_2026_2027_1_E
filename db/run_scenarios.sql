-- Phase 4.2 (Q2): three scenarios on the same budget, the approval workflow, and the comparison.
--   A: health 30 %   B: health 40 % (the Q2 question)   C: health 30 %, "poverty first" weights
-- Needs two analysts (create_analysts.sql) and the assessment (run_assessment.sql).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_scenarios.sql'
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
ACCEPT a1_user CHAR DEFAULT 'analyst1' PROMPT 'Analyst who CREATES the scenarios [analyst1]: '
ACCEPT a1_pw   CHAR PROMPT 'Password: ' HIDE
ACCEPT a2_user CHAR DEFAULT 'analyst2' PROMPT 'Analyst who APPROVES them [analyst2]: '
ACCEPT a2_pw   CHAR PROMPT 'Password: ' HIDE
ACCEPT budget  NUMBER DEFAULT 10000000000 PROMPT 'Budget in RWF [10000000000]: '

VARIABLE sid_a NUMBER
VARIABLE sid_b NUMBER
VARIABLE sid_c NUMBER

PROMPT ===== 1. The first analyst creates, allocates and submits three scenarios
DECLARE
  l_suffix VARCHAR2(20) := TO_CHAR(SYSDATE, ' DD-MON HH24:MI');   -- names must be unique
BEGIN
  pkg_security.login('&a1_user', '&a1_pw');
  pkg_scenario.create_scenario('A health 30%' || l_suffix, &budget, 0.30, 0.35, 0.35, 0.4, 0.3, 0.3, :sid_a);
  pkg_scenario.create_scenario('B health 40%' || l_suffix, &budget, 0.40, 0.30, 0.30, 0.4, 0.3, 0.3, :sid_b);
  pkg_scenario.create_scenario('C poverty first' || l_suffix, &budget, 0.30, 0.35, 0.35, 0.6, 0.2, 0.2, :sid_c);
  pkg_scenario.allocate(:sid_a);  pkg_scenario.submit(:sid_a);
  pkg_scenario.allocate(:sid_b);  pkg_scenario.submit(:sid_b);
  pkg_scenario.allocate(:sid_c);  pkg_scenario.submit(:sid_c);
  DBMS_OUTPUT.PUT_LINE('Created, allocated and submitted scenarios ' || :sid_a || ', ' || :sid_b || ', ' || :sid_c);

  BEGIN                                                    -- four-eyes: must fail
    pkg_scenario.approve(:sid_a);
    DBMS_OUTPUT.PUT_LINE('WRONG: the creator approved their own scenario');
  EXCEPTION WHEN pkg_errors.e_own_approval THEN
    DBMS_OUTPUT.PUT_LINE('Creator tries to approve: refused -> ' || SQLERRM);
  END;
  pkg_security.logout;
END;
/

PROMPT ===== 2. The second analyst approves; an approved scenario is locked (R6)
DECLARE
  l_new NUMBER;
BEGIN
  pkg_security.login('&a2_user', '&a2_pw');
  pkg_scenario.approve(:sid_a);
  pkg_scenario.approve(:sid_b);
  pkg_scenario.approve(:sid_c);
  DBMS_OUTPUT.PUT_LINE('Approved by &a2_user.');

  BEGIN                                                    -- R6: must fail
    pkg_scenario.update_scenario(:sid_a, &budget, 0.50, 0.25, 0.25, 0.4, 0.3, 0.3);
    DBMS_OUTPUT.PUT_LINE('WRONG: an approved scenario was changed');
  EXCEPTION WHEN pkg_errors.e_scenario_locked THEN
    DBMS_OUTPUT.PUT_LINE('Change an approved scenario: refused -> ' || SQLERRM);
  END;
  pkg_scenario.new_version(:sid_a, l_new);                 -- the allowed way to change it
  DBMS_OUTPUT.PUT_LINE('New version of scenario ' || :sid_a || ' created as DRAFT scenario ' || l_new);
  pkg_security.logout;
END;
/
UNDEFINE a1_pw a2_pw

COLUMN name     FORMAT A32
COLUMN district FORMAT A14
PROMPT ===== 3. The scenarios (amounts in million RWF)
SELECT s.scenario_id, s.name, s.version_no AS v, s.status,
       ROUND(SUM(a.amount_rwf) / 1E6, 1) AS total_m, SUM(a.amount_rwf) - s.total_budget AS diff_rwf,
       COUNT(a.allocation_id) AS amounts
  FROM policy_scenario s LEFT JOIN scenario_allocation a ON a.scenario_id = s.scenario_id
 WHERE s.scenario_id IN (:sid_a, :sid_b, :sid_c) OR s.parent_id = :sid_a
 GROUP BY s.scenario_id, s.name, s.version_no, s.status, s.total_budget ORDER BY s.scenario_id;

PROMPT ===== 4. Q2: health 30% (A) vs 40% (B), the 10 districts with the greatest need
SELECT n.need_rank AS rk, a.district,
       ROUND(a.health_rwf / 1E6, 1) AS health_a, ROUND(b.health_rwf / 1E6, 1) AS health_b,
       ROUND(a.water_rwf  / 1E6, 1) AS water_a,  ROUND(b.water_rwf  / 1E6, 1) AS water_b,
       ROUND(a.total_rwf  / 1E6, 1) AS total_a,  ROUND(b.total_rwf  / 1E6, 1) AS total_b
  FROM v_scenario_allocation a
  JOIN v_scenario_allocation b ON b.district_id = a.district_id AND b.scenario_id = :sid_b
  JOIN v_district_need n       ON n.district_id = a.district_id
 WHERE a.scenario_id = :sid_a AND n.need_rank <= 10
 ORDER BY n.need_rank;

PROMPT ===== 5. Weights: "poverty first" (C) vs baseline (A), the 5 biggest winners and losers
SELECT * FROM (
  SELECT a.district, ROUND(a.total_rwf / 1E6, 1) AS total_a, ROUND(c.total_rwf / 1E6, 1) AS total_c,
         ROUND((c.total_rwf - a.total_rwf) / 1E6, 1) AS change_m,
         ROUND(100 * (c.total_rwf - a.total_rwf) / a.total_rwf, 1) AS change_pct,
         ROW_NUMBER() OVER (ORDER BY c.total_rwf - a.total_rwf DESC) AS up,
         ROW_NUMBER() OVER (ORDER BY c.total_rwf - a.total_rwf)      AS down
    FROM v_scenario_allocation a
    JOIN v_scenario_allocation c ON c.district_id = a.district_id AND c.scenario_id = :sid_c
   WHERE a.scenario_id = :sid_a)
 WHERE up <= 5 OR down <= 5
 ORDER BY change_m DESC;
EXIT
