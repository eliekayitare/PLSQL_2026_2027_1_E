-- 15_demo_script.sql   Demo commands in the lecturer's order (steps 3 to 14).
-- Open in SQL Developer on the wildlife connection.
-- Run ONE statement at a time: click inside it and press Ctrl+Enter.
-- Note: never put a -- comment at the end of an EXEC line (SQL Developer would fail with PLS-00103).
-- A block that starts with BEGIN or DECLARE: select it all, then press F5.

SET SERVEROUTPUT ON

------------------------------------------------------------------
-- STEP 3/4  Tables and constraints
------------------------------------------------------------------
SELECT COUNT(*) AS my_tables FROM user_tables;

SELECT table_name,
       SUM(CASE constraint_type WHEN 'P' THEN 1 ELSE 0 END) AS pk,
       SUM(CASE constraint_type WHEN 'R' THEN 1 ELSE 0 END) AS fk,
       SUM(CASE constraint_type WHEN 'U' THEN 1 ELSE 0 END) AS uq,
       SUM(CASE WHEN constraint_type = 'C' AND constraint_name NOT LIKE 'SYS%' THEN 1 ELSE 0 END) AS checks
FROM   user_constraints
WHERE  table_name NOT LIKE 'BIN$%'
GROUP  BY table_name
ORDER  BY table_name;

------------------------------------------------------------------
-- STEP 5  The load report (run 1) and the rejected rows
-- (Do not re-run pkg_load.run_load on a loaded database: every row
--  would be rejected as DUPLICATE_ID, which is correct but slow.)
------------------------------------------------------------------
EXEC pkg_load.print_report(1);

SELECT reason_code, COUNT(*) AS rows_rejected
FROM   load_rejects GROUP BY reason_code ORDER BY 2 DESC;

SELECT * FROM load_rejects WHERE reason_code <> 'UNKNOWN_AIRPORT' FETCH FIRST 10 ROWS ONLY;

------------------------------------------------------------------
-- STEP 6  Break a rule on purpose, then do it right
------------------------------------------------------------------
-- Height 45,000 ft: ORA-20015 (rule 3)
DECLARE l_id NUMBER;
BEGIN
    pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Climb', 45000, 150, 'N', l_id);
END;
/
-- Future date: ORA-20011 (rule 2)
DECLARE l_id NUMBER;
BEGIN
    pkg_strike.submit_strike(2, SYSDATE + 3, 'KDEN', 'B-737-300', 'UNKBM', 'Climb', 800, 150, 'N', l_id);
END;
/
-- Correct report (damage S = substantial, so it needs the analyst: rule 4)
DECLARE l_id NUMBER;
BEGIN
    pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Climb', 800, 150, 'S', l_id);
END;
/

------------------------------------------------------------------
-- STEP 7  Inactive user and wrong role
------------------------------------------------------------------
-- ORA-20001 inactive
EXEC pkg_security.check_access(5, 'SUBMIT_STRIKE');
-- ORA-20002 wrong role
EXEC pkg_security.check_access(2, 'CLOSE_STRIKE');

------------------------------------------------------------------
-- STEP 8  Triggers
------------------------------------------------------------------
SELECT trigger_name, table_name, triggering_event, status
FROM   user_triggers ORDER BY trigger_name;

-- Trigger 1 and 2: the strike from step 6 got its status by itself, and KDEN's total went up
SELECT strike_id, airport_id, damage_code, status
FROM   strikes ORDER BY strike_id DESC FETCH FIRST 1 ROWS ONLY;
SELECT airport_id, strike_count, risk_flag FROM airports WHERE airport_id = 'KDEN';

-- Trigger 4: deleting a strike is blocked: ORA-20030 (rule 5)
DELETE FROM strikes WHERE strike_id = 2000000;

-- Trigger 3: push a small airport over the limit, see the flag and alert, then undo
SELECT airport_id, strike_count, risk_flag FROM airports WHERE airport_id = 'KAPA';
-- (2001 = one above the limit 2000 in pkg_rules; SQL cannot read a package constant)
UPDATE airports SET strike_count = 2001 WHERE airport_id = 'KAPA';
SELECT airport_id, strike_count, risk_flag FROM airports WHERE airport_id = 'KAPA';
SELECT alert_type, message FROM risk_alerts ORDER BY alert_id DESC FETCH FIRST 1 ROWS ONLY;
ROLLBACK;

-- Trigger 8 (watchlist): a Canada goose report creates an alert straight away
DECLARE l_id NUMBER; l_sp VARCHAR2(20);
BEGIN
    SELECT species_id INTO l_sp FROM species WHERE species_name = 'Canada goose';
    pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', l_sp, 'Approach', 300, 140, 'M', l_id);
END;
/
SELECT alert_type, message FROM risk_alerts ORDER BY alert_id DESC FETCH FIRST 1 ROWS ONLY;

------------------------------------------------------------------
-- STEP 9  History (who, what, when)
------------------------------------------------------------------
SELECT TO_CHAR(changed_at, 'DD-MON HH24:MI') AS at_time, app_user, action,
       table_name, record_id, old_value, new_value
FROM   audit_log ORDER BY audit_id DESC FETCH FIRST 10 ROWS ONLY;

------------------------------------------------------------------
-- STEP 11  Prediction: both methods on the same test year
------------------------------------------------------------------
SELECT method, ROUND(AVG(ABS(actual_count - predicted_count)), 1) AS mae
FROM   strike_predictions
WHERE  airport_id IS NULL AND actual_count IS NOT NULL
GROUP  BY method ORDER BY mae;

SELECT TO_CHAR(target_month, 'Mon YYYY') AS month, method, ROUND(predicted_count) AS expected
FROM   strike_predictions
WHERE  airport_id IS NULL AND actual_count IS NULL
ORDER  BY target_month;

SELECT alert_type, message FROM risk_alerts WHERE alert_type = 'FORECAST_HIGH'
FETCH FIRST 2 ROWS ONLY;

------------------------------------------------------------------
-- STEP 13  The interface
------------------------------------------------------------------
EXEC pkg_app.login('reporter_ali');
-- NOT DONE (rule 3)
EXEC pkg_app.report_strike(SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Climb', 45000, 150, 'N');
-- NOT DONE (rule 1)
EXEC pkg_app.close_strike(2000000);
EXEC pkg_app.login('officer_grace');
EXEC pkg_app.my_queue;
EXEC pkg_app.airport_risk;

-- Creative: pre-flight briefing
EXEC pkg_briefing.preflight(4, 'KSMF', DATE '2026-12-15');

------------------------------------------------------------------
-- STEP 14  Live change (example: maximum height 30,000 -> 20,000 ft)
-- 1. Open 05_pkg_rules.sql, change  c_max_height_ft CONSTANT NUMBER := 30000;  to 20000
-- 2. Run the CREATE OR REPLACE PACKAGE pkg_rules part with F5
-- 3. Run this. Before the change it was accepted; now it is refused with ORA-20015.
--    (If you see ORA-04068 once, just run it again: Oracle reloaded the package.)
------------------------------------------------------------------
DECLARE l_id NUMBER;
BEGIN
    pkg_strike.submit_strike(2, SYSDATE, 'KDEN', 'B-737-300', 'UNKBM', 'Climb', 25000, 150, 'N', l_id);
END;
/
