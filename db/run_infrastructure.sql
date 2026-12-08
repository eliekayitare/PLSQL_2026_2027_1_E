-- Phase 4.4 (Q4): where are the most households without a water connection or electricity,
-- and with a fixed budget, which districts do we connect first? (greedy, pkg_infrastructure)
-- Costs per connection are ASSUMPTIONS (D13, SERVICE_COST): minimum fees.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_infrastructure.sql'
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
ACCEPT app_user CHAR PROMPT 'UHIS username (ANALYST or BUDGET_OFFICER): '
ACCEPT app_pw   CHAR PROMPT 'Password: ' HIDE
ACCEPT budget   NUMBER DEFAULT 10000000000 PROMPT 'Budget in RWF [10000000000]: '
WHENEVER SQLERROR EXIT FAILURE
BEGIN
  pkg_security.login('&app_user', '&app_pw');
END;
/
WHENEVER SQLERROR CONTINUE
UNDEFINE app_pw

COLUMN district FORMAT A14
COLUMN service  FORMAT A11
COLUMN code     FORMAT A16
COLUMN source_note FORMAT A70
PROMPT ===== 0. Cost per connection used (assumptions)
SELECT c.code, s.amount_rwf, s.is_assumption, s.source_note
  FROM service_cost s JOIN service_category c ON c.service_category_id = s.service_category_id
 ORDER BY c.code;

PROMPT ===== 1. Where: the 10 districts with the most households without a grid connection
SELECT * FROM (
  SELECT district, households, no_water_households, no_water_pct, no_grid_households, no_grid_pct
    FROM v_infrastructure_gap ORDER BY no_grid_households DESC)
 WHERE ROWNUM <= 10;

PROMPT ===== 2. Water only: the funding order (money in million RWF)
SELECT priority AS p, district, unserved_households AS unserved, poor_unserved AS poor,
       poor_per_million_rwf AS poor_per_m, funded_households AS funded,
       ROUND(funded_cost_rwf / 1E6, 1) AS cost_m, ROUND(budget_left_rwf / 1E6, 1) AS left_m, status
  FROM TABLE(pkg_infrastructure.rank_connections(&budget, 'WATER'))
 WHERE status <> 'NOT_FUNDED' OR priority <= 10;

PROMPT ===== 3. Electricity only: the funding order
SELECT priority AS p, district, unserved_households AS unserved, poor_unserved AS poor,
       poor_per_million_rwf AS poor_per_m, funded_households AS funded,
       ROUND(funded_cost_rwf / 1E6, 1) AS cost_m, ROUND(budget_left_rwf / 1E6, 1) AS left_m, status
  FROM TABLE(pkg_infrastructure.rank_connections(&budget, 'ELECTRICITY'))
 WHERE status <> 'NOT_FUNDED' OR priority <= 10;

PROMPT ===== 4. Summary: what the same budget buys
SELECT service_choice, SUM(funded_households) AS households_connected, SUM(poor_reached) AS poor_reached,
       ROUND(SUM(funded_cost_rwf) / 1E6, 1) AS spent_m, MIN(budget_left_rwf) AS left_rwf
  FROM (SELECT 'WATER' AS service_choice, r.* FROM TABLE(pkg_infrastructure.rank_connections(&budget, 'WATER')) r
        UNION ALL
        SELECT 'ELECTRICITY', r.* FROM TABLE(pkg_infrastructure.rank_connections(&budget, 'ELECTRICITY')) r
        UNION ALL
        SELECT 'BOTH', r.* FROM TABLE(pkg_infrastructure.rank_connections(&budget, 'BOTH')) r)
 GROUP BY service_choice ORDER BY service_choice;

BEGIN pkg_security.logout; END;
/
EXIT
