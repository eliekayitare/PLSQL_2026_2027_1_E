-- =====================================================================
-- AeroState: 27_demo_live.sql
-- Live demo, in the order of the lecturer's video: access blocked, rules
-- broken on purpose, normal actions, history, live rule change.
-- Run ONE block at a time (select it, then Ctrl+Enter) and read the result.
-- The expected result is written in a comment above each step.
-- BLOCK 3 changes data (it closes the next open alert); every other block
-- leaves the data as it was.
-- =====================================================================
SET SERVEROUTPUT ON

-- =====================================================================
-- BLOCK 1: access is checked in PL/SQL on every action (requirement 4)
-- =====================================================================
-- 1a. Inactive account.  Expected: ORA-20001 Access denied: account "agent_off" is inactive.
EXEC aerostate_api.show_open_alerts('agent_off')

-- 1b. Wrong role (an agent tries to close an alert).  Expected: ORA-20002 ... role AGENT cannot perform this action (allowed: CONTROLLER).
EXEC aerostate_api.close_alert('agent1', 1, 'x')

-- 1c. Unknown user.  Expected: ORA-20003 Access denied: unknown user "nobody".
EXEC aerostate_api.show_open_alerts('nobody')

-- =====================================================================
-- BLOCK 2: business rules broken on purpose (requirement 3)
-- =====================================================================
-- 2a. Rule R5, no note: a controller closes the first open alert with a blank note.
--     Expected: ORA-20010 An alert cannot be closed without an action note (rule R5).
DECLARE
  l_id alerts.alert_id%TYPE;
BEGIN
  SELECT MIN(alert_id) INTO l_id FROM alerts WHERE status = 'OPEN';
  aerostate_api.close_alert('controller1', l_id, '   ');
END;
/

-- 2b. Rule R5, wrong person, bypassing the API: an agent runs a plain UPDATE.
--     Expected: ORA-20011 Only an active Operations Controller can close an alert (rule R5).
--     The trigger protects the table itself, not only the package.
EXEC aerostate_security.check_access('agent1', 'AGENT')
UPDATE alerts SET status = 'CLOSED', action_note = 'Closed by an agent'
WHERE  alert_id = (SELECT MIN(alert_id) FROM alerts WHERE status = 'OPEN');
ROLLBACK;

-- 2c. Invalid input: a delay-rate limit of 150 percent.
--     Expected: ORA-20021 Invalid input: max delay rate must be between 0 and 100.
EXEC aerostate_api.set_threshold('controller1', 'ATL', 'LAX', 150, 20)

-- 2d. An alert that does not exist.
--     Expected: ORA-20020 Alert 999999 does not exist or is not OPEN.
EXEC aerostate_api.close_alert('controller1', 999999, 'Test note')

-- =====================================================================
-- BLOCK 3: the normal path.  THIS BLOCK CLOSES ONE ALERT (data changes).
-- =====================================================================
-- 3a. Any active user can read the worst open alerts.  Expected: "OPEN alerts: 53 (showing the worst 5)" or fewer if alerts were closed before.
EXEC aerostate_api.show_open_alerts('agent1', 5)

-- 3b. The forecast made with the better method.  Expected: method comparison, then 7 forecast days.
EXEC aerostate_api.show_forecast('agent1')

-- 3c. A controller closes the next open alert with a written note.
--     Expected: "Alert N closed by controller1."
DECLARE
  l_id alerts.alert_id%TYPE;
BEGIN
  SELECT MIN(alert_id) INTO l_id FROM alerts WHERE status = 'OPEN';
  aerostate_api.close_alert('controller1', l_id, 'Standby aircraft assigned');
END;
/

-- 3d. One alert fewer is open.
SELECT COUNT(*) AS open_alerts FROM alerts WHERE status = 'OPEN';

-- =====================================================================
-- BLOCK 4: history, who did what and when (requirement 6)
-- =====================================================================
-- Expected: the newest row is CLOSE_ALERT by controller1, OPEN to CLOSED with the note.
SELECT log_id, table_name, action, record_key, old_value, new_value, changed_by, changed_at
FROM   audit_log
ORDER  BY log_id DESC
FETCH FIRST 5 ROWS ONLY;

-- =====================================================================
-- BLOCK 5: live change of a rule constant
-- =====================================================================
-- 5a. BEFORE: insert a test flight that arrives 20 minutes late and read the
--     category the trigger gave it. Expected: DELAYED (the limit is 15 minutes).
INSERT INTO flights (carrier_code, flight_number, flight_date, route_id,
                     crs_dep_time, crs_arr_time, dep_delay, arr_delay)
SELECT 'AA', 99999, DATE '2025-01-15', MIN(route_id), '1200', '1400', 20, 20
FROM   routes;

SELECT flight_number, arr_delay, delay_category FROM flights WHERE flight_number = 99999;

-- Undo the test flight (and everything its triggers did).
ROLLBACK;

-- 5b. CHANGE THE RULE LIVE: in 10_rules_pkg.sql change
--       c_delayed_minutes CONSTANT NUMBER := 15;   to   := 30;
--     and run that whole file. Dependent code recompiles by itself.

-- 5c. AFTER: run 5a again (the INSERT, the SELECT and the ROLLBACK).
--     Expected: ON_TIME, because 20 minutes is now below the 30-minute limit.

-- 5d. PUT THE RULE BACK: change c_delayed_minutes to 15 again and run
--     10_rules_pkg.sql, so the real data keeps its meaning.
