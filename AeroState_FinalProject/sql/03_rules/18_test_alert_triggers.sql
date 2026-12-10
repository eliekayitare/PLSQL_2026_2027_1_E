-- =====================================================================
-- AeroState: 18_test_alert_triggers.sql   (run as AEROSTATE, after 14-17)
-- Demo of rule R5 (trigger T2). Comments are on their own lines on purpose.
-- Select one test at a time (Ctrl+Enter). Test 4 is the only one that works.
-- =====================================================================
SET SERVEROUTPUT ON

-- Pick one open alert to work with
SELECT MIN(alert_id) AS test_alert FROM alerts WHERE status = 'OPEN';

-- Test 1: nobody has passed an access check, expect ORA-20011
EXEC aerostate_security.clear_current_user
UPDATE alerts SET status = 'CLOSED', action_note = 'test'
WHERE  alert_id = (SELECT MIN(alert_id) FROM alerts WHERE status = 'OPEN');

-- Test 2: an AGENT tries to close it, expect ORA-20011
EXEC aerostate_security.check_access('agent1', 'AGENT')
UPDATE alerts SET status = 'CLOSED', action_note = 'test'
WHERE  alert_id = (SELECT MIN(alert_id) FROM alerts WHERE status = 'OPEN');

-- Test 3: a CONTROLLER without a note, expect ORA-20010
EXEC aerostate_security.check_access('controller1', 'CONTROLLER')
UPDATE alerts SET status = 'CLOSED'
WHERE  alert_id = (SELECT MIN(alert_id) FROM alerts WHERE status = 'OPEN');

-- Test 4: a CONTROLLER with a note, expect 1 row updated
UPDATE alerts SET status = 'CLOSED', action_note = 'Standby aircraft assigned'
WHERE  alert_id = (SELECT MIN(alert_id) FROM alerts WHERE status = 'OPEN');

-- closed_by and closed_at were filled by the trigger
SELECT alert_id, status, closed_by, closed_at, action_note
FROM   alerts WHERE status = 'CLOSED';

-- Undo the test so the demo can be repeated
ROLLBACK;
