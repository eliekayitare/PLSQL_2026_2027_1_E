-- Phase 4.3 (Q3): how many households cannot afford the Mutuelle, and what would
-- subsidising them cost? Needs the assessment (run_assessment.sql).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_mutuelle.sql'
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
ACCEPT app_user CHAR PROMPT 'UHIS username (ANALYST or BUDGET_OFFICER): '
ACCEPT app_pw   CHAR PROMPT 'Password: ' HIDE
-- stop at once if the login fails (no point running the rest)
WHENEVER SQLERROR EXIT FAILURE
BEGIN
  pkg_security.login('&app_user', '&app_pw');
END;
/
WHENEVER SQLERROR CONTINUE
UNDEFINE app_pw

COLUMN run      FORMAT A40
COLUMN district FORMAT A14
PROMPT ===== 1. Rwanda: flat 3,000 RWF per person (households, weighted; money in million RWF per year)
SELECT 'no subsidy' AS run, SUM(households) AS households, SUM(priced_out) AS priced_out,
       ROUND(100 * SUM(priced_out) / SUM(households), 1) AS out_pct,
       SUM(covered_by_subsidy) AS covered, SUM(still_priced_out) AS still_out,
       ROUND(SUM(subsidy_cost_rwf) / 1E6, 1) AS cost_m, ROUND(SUM(revenue_rwf) / 1E6, 1) AS revenue_m
  FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 0))
UNION ALL
SELECT 'subsidy up to 30,000 per household', SUM(households), SUM(priced_out),
       ROUND(100 * SUM(priced_out) / SUM(households), 1),
       SUM(covered_by_subsidy), SUM(still_priced_out),
       ROUND(SUM(subsidy_cost_rwf) / 1E6, 1), ROUND(SUM(revenue_rwf) / 1E6, 1)
  FROM TABLE(pkg_mutuelle.simulate);

PROMPT ===== 2. What each subsidy level buys (flat 3,000 RWF per person)
SELECT c.column_value AS subsidy_up_to, SUM(s.covered_by_subsidy) AS covered,
       SUM(s.still_priced_out) AS still_out,
       ROUND(SUM(s.subsidy_cost_rwf) / 1E6, 1) AS cost_m, ROUND(SUM(s.revenue_rwf) / 1E6, 1) AS revenue_m
  FROM TABLE(sys.odcinumberlist(0, 5000, 10000, 20000, 30000)) c
 CROSS APPLY TABLE(pkg_mutuelle.simulate(p_max_subsidy => c.column_value)) s
 GROUP BY c.column_value ORDER BY c.column_value;

PROMPT ===== 3. Tiers by quintile (EXAMPLE values: Q1 free, Q2 2,000, Q3 3,000, Q4 5,000, Q5 7,000)
SELECT 'example tiers, no subsidy' AS run, SUM(priced_out) AS priced_out,
       ROUND(100 * SUM(priced_out) / SUM(households), 1) AS out_pct,
       ROUND(SUM(subsidy_cost_rwf) / 1E6, 1) AS cost_m, ROUND(SUM(revenue_rwf) / 1E6, 1) AS revenue_m
  FROM TABLE(pkg_mutuelle.simulate(0, 2000, 3000, 5000, 7000, 0))
UNION ALL
SELECT 'example tiers, subsidy up to 30,000', SUM(priced_out),
       ROUND(100 * SUM(priced_out) / SUM(households), 1),
       ROUND(SUM(subsidy_cost_rwf) / 1E6, 1), ROUND(SUM(revenue_rwf) / 1E6, 1)
  FROM TABLE(pkg_mutuelle.simulate(0, 2000, 3000, 5000, 7000, 30000));

PROMPT ===== 4. The 10 districts with the most priced-out households (flat 3,000, no subsidy)
SELECT * FROM (
  SELECT a.district, a.households, a.priced_out, ROUND(100 * a.priced_out / a.households, 1) AS out_pct,
         ROUND(b.cost_30000 / 1E6, 1) AS cost_if_30000_m
    FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 0)) a
    JOIN (SELECT district_id, subsidy_cost_rwf AS cost_30000 FROM TABLE(pkg_mutuelle.simulate)) b USING (district_id)
   ORDER BY a.priced_out DESC)
 WHERE ROWNUM <= 10;

PROMPT ===== 5. R4: a subsidy above the maximum is refused
DECLARE
  l_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_n FROM TABLE(pkg_mutuelle.simulate(p_max_subsidy => 50000));
  DBMS_OUTPUT.PUT_LINE('WRONG: a subsidy of 50,000 was accepted');
EXCEPTION WHEN pkg_errors.e_subsidy_too_high THEN
  DBMS_OUTPUT.PUT_LINE('Subsidy 50,000: refused -> ' || SQLERRM);
END;
/
BEGIN pkg_security.logout; END;
/
EXIT
