-- =====================================================================
-- AeroState: 13_test_rules_audit.sql
-- Select one block at a time and press F5 for all
-- Comments are on their own lines: a comment after EXEC breaks it.
-- =====================================================================
SET SERVEROUTPUT ON

-- T1: before any check, the "user" is the database user (AEROSTATE)
SELECT aerostate_security.current_app_user AS acting_user FROM dual;

-- T2: after a successful check, it is the application user
EXEC aerostate_security.check_access('controller1', 'CONTROLLER,ADMIN')
SELECT aerostate_security.current_app_user AS acting_user FROM dual;

-- T3: write a history row; it must show controller1 as changed_by
EXEC aerostate_audit.log_action('ALERTS', 'CLOSE_ALERT', '101', 'OPEN', 'CLOSED')
SELECT log_id, table_name, action, record_key, old_value, new_value, changed_by, db_user
FROM   audit_log ORDER BY log_id DESC FETCH FIRST 3 ROWS ONLY;

-- T4: a FAILED check must forget the previous user (expect ORA-20001)
EXEC aerostate_security.check_access('agent_off', 'AGENT')
SELECT aerostate_security.current_app_user AS acting_user FROM dual;

-- T5: the trigger now reads its limits from the rules package
SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_FLIGHTS_DERIVE';

-- Clean up the test history row
DELETE FROM audit_log WHERE record_key = '101' AND action = 'CLOSE_ALERT';
COMMIT;
