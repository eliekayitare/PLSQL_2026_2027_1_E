-- =====================================================================
-- AeroState: 20_test_audit.sql
-- Makes five real changes, shows the history rows they created, then
-- ROLLBACK undoes everything (including the history rows), so the demo can
-- be repeated. Run the whole script with F5, or select blocks with Ctrl+Enter.
-- Expected history rows: SET_THRESHOLD (insert), SET_THRESHOLD (update),
-- CLOSE_ALERT, CREATE_USER, SET_STATUS. Comments are on their own lines.
-- =====================================================================
SET SERVEROUTPUT ON

-- Acting as the controller: set and then change a risk limit, then close an alert
EXEC aerostate_security.check_access('controller1', 'CONTROLLER')

INSERT INTO risk_thresholds (route_id, max_delay_rate, window_size, set_by)
SELECT MIN(route_id), 35, 20, aerostate_security.get_user_id('controller1') FROM routes;

UPDATE risk_thresholds SET max_delay_rate = 45
WHERE  route_id = (SELECT MIN(route_id) FROM routes);

UPDATE alerts SET status = 'CLOSED', action_note = 'Extra crew added'
WHERE  alert_id = (SELECT MIN(alert_id) FROM alerts WHERE status = 'OPEN');

-- Acting as the administrator: create a test user, then deactivate it
EXEC aerostate_security.check_access('admin1', 'ADMIN')

INSERT INTO users (username, full_name, role_id)
SELECT 'tmp_user', 'Temporary test user', role_id FROM roles WHERE role_name = 'AGENT';

UPDATE users SET status = 'INACTIVE' WHERE username = 'tmp_user';

-- The history: who, what, old value, new value, when
SELECT log_id, table_name, action, record_key, old_value, new_value, changed_by, changed_at
FROM   audit_log
ORDER  BY log_id DESC
FETCH FIRST 5 ROWS ONLY;

-- Undo the whole test
ROLLBACK;
