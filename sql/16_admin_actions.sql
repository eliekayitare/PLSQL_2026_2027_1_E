-- 16_admin_actions.sql
-- Rule numbers (pkg_rules), user management, alert acknowledgement, reports.
-- Run in the wildlife_owner connection with F5 (Run Script).

-- 1. Audit trigger: every status or role change of a user is written to audit_log.
--    pkg_admin_actions sets the "app user" with DBMS_SESSION.SET_IDENTIFIER,
--    so changed_by shows the person, not the Oracle account.
CREATE OR REPLACE TRIGGER trg_app_users_history
AFTER UPDATE OF status, role_id ON app_users
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
  VALUES ('APP_USERS', TO_CHAR(:OLD.user_id), 'UPDATE',
          'status=' || :OLD.status || ', role_id=' || :OLD.role_id,
          'status=' || :NEW.status || ', role_id=' || :NEW.role_id,
          NVL(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'), USER));
END;
/

-- 2. Rules package: one place for rule numbers, limits and messages.
--    In the demo you change a rule here and only here.
CREATE OR REPLACE PACKAGE pkg_rules AS
  -- Rules added in this script (R1 to R8 are in the earlier packages)
  c_min_active_admins CONSTANT PLS_INTEGER := 1;  -- R10: at least this many active admins must remain

  PROCEDURE fail (p_rule VARCHAR2, p_text VARCHAR2);  -- raises -20004 as "Rule Rn: text"
END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules AS
  PROCEDURE fail (p_rule VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(-20004, 'Rule ' || p_rule || ': ' || p_text);
  END fail;
END pkg_rules;
/

-- 3. Actions
CREATE OR REPLACE PACKAGE pkg_admin_actions AS
  PROCEDURE deactivate_user  (p_username VARCHAR2, p_target VARCHAR2, p_commit BOOLEAN DEFAULT TRUE);
  PROCEDURE reactivate_user  (p_username VARCHAR2, p_target VARCHAR2, p_commit BOOLEAN DEFAULT TRUE);
  PROCEDURE acknowledge_alert(p_username VARCHAR2, p_alert_id NUMBER, p_commit BOOLEAN DEFAULT TRUE);
  PROCEDURE list_alerts      (p_username VARCHAR2);
  PROCEDURE show_audit       (p_username VARCHAR2, p_rows NUMBER DEFAULT 10);
END pkg_admin_actions;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin_actions AS

  -- private: change a user's status with the same checks for both directions
  PROCEDURE set_status (p_username VARCHAR2, p_target VARCHAR2, p_new VARCHAR2, p_commit BOOLEAN) IS
    v_actor    NUMBER;
    v_tid      app_users.user_id%TYPE;
    v_old      app_users.status%TYPE;
    v_role     roles.role_name%TYPE;
    v_admins   PLS_INTEGER;
  BEGIN
    v_actor := pkg_security.check_access(p_username, 'MANAGE_USERS');
    DBMS_SESSION.SET_IDENTIFIER(p_username);

    BEGIN
      SELECT u.user_id, u.status, r.role_name INTO v_tid, v_old, v_role
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.username = p_target;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      pkg_rules.fail('R9', 'user ' || p_target || ' does not exist');
    END;

    IF p_new = 'INACTIVE' THEN
      IF v_tid = v_actor THEN
        pkg_rules.fail('R9', 'you cannot deactivate your own account');
      END IF;
      IF v_role = 'ADMIN' AND v_old = 'ACTIVE' THEN
        SELECT COUNT(*) INTO v_admins
          FROM app_users u JOIN roles r ON r.role_id = u.role_id
         WHERE r.role_name = 'ADMIN' AND u.status = 'ACTIVE';
        IF v_admins <= pkg_rules.c_min_active_admins THEN
          pkg_rules.fail('R10', 'at least ' || pkg_rules.c_min_active_admins ||
                                ' active admin must remain');
        END IF;
      END IF;
    END IF;

    IF v_old = p_new THEN
      DBMS_OUTPUT.PUT_LINE('No change: ' || p_target || ' is already ' || p_new);
    ELSE
      UPDATE app_users SET status = p_new WHERE user_id = v_tid;
      DBMS_OUTPUT.PUT_LINE('OK: ' || p_target || ' changed from ' || v_old || ' to ' || p_new ||
                           ' by ' || p_username);
    END IF;
    IF p_commit THEN COMMIT; END IF;
    DBMS_SESSION.SET_IDENTIFIER(NULL);
  EXCEPTION WHEN OTHERS THEN
    DBMS_SESSION.SET_IDENTIFIER(NULL);
    RAISE;
  END set_status;

  PROCEDURE deactivate_user (p_username VARCHAR2, p_target VARCHAR2, p_commit BOOLEAN DEFAULT TRUE) IS
  BEGIN
    set_status(p_username, p_target, 'INACTIVE', p_commit);
  END;

  PROCEDURE reactivate_user (p_username VARCHAR2, p_target VARCHAR2, p_commit BOOLEAN DEFAULT TRUE) IS
  BEGIN
    set_status(p_username, p_target, 'ACTIVE', p_commit);
  END;

  PROCEDURE acknowledge_alert (p_username VARCHAR2, p_alert_id NUMBER, p_commit BOOLEAN DEFAULT TRUE) IS
    v_uid    NUMBER;
    v_alert  alerts%ROWTYPE;
  BEGIN
    v_uid := pkg_security.check_access(p_username, 'ACKNOWLEDGE_ALERT');

    BEGIN
      SELECT * INTO v_alert FROM alerts WHERE alert_id = p_alert_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      pkg_rules.fail('R11', 'alert ' || p_alert_id || ' does not exist');
    END;

    IF v_alert.status = 'ACKNOWLEDGED' THEN
      pkg_rules.fail('R11', 'alert ' || p_alert_id || ' was already acknowledged');
    END IF;

    -- a ranger may only acknowledge alerts of a park he or she is assigned to
    IF v_alert.park_id IS NOT NULL THEN
      pkg_security.require_park(v_uid, v_alert.park_id);
    END IF;

    UPDATE alerts
       SET status = 'ACKNOWLEDGED', acknowledged_by = v_uid, acknowledged_at = SYSTIMESTAMP
     WHERE alert_id = p_alert_id;
    DBMS_OUTPUT.PUT_LINE('OK: alert ' || p_alert_id || ' acknowledged by ' || p_username);
    IF p_commit THEN COMMIT; END IF;
  END acknowledge_alert;

  PROCEDURE list_alerts (p_username VARCHAR2) IS
    v_uid NUMBER;
    v_n   PLS_INTEGER := 0;
    CURSOR c_open IS
      SELECT alert_id, alert_type, message FROM alerts
       WHERE status = 'OPEN' ORDER BY alert_id;
  BEGIN
    v_uid := pkg_security.check_access(p_username, 'VIEW_ALERTS');
    DBMS_OUTPUT.PUT_LINE('--- Open alerts ---');
    FOR r IN c_open LOOP
      v_n := v_n + 1;
      DBMS_OUTPUT.PUT_LINE('#' || r.alert_id || ' [' || r.alert_type || '] ' || r.message);
    END LOOP;
    IF v_n = 0 THEN DBMS_OUTPUT.PUT_LINE('No open alerts.'); END IF;
  END list_alerts;

  PROCEDURE show_audit (p_username VARCHAR2, p_rows NUMBER DEFAULT 10) IS
    v_uid NUMBER;
  BEGIN
    v_uid := pkg_security.check_access(p_username, 'VIEW_AUDIT');
    DBMS_OUTPUT.PUT_LINE('--- Last ' || p_rows || ' audit entries ---');
    FOR r IN (SELECT * FROM (SELECT * FROM audit_log ORDER BY audit_id DESC)
               WHERE ROWNUM <= p_rows) LOOP
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.changed_at, 'YYYY-MM-DD HH24:MI') || ' ' ||
        RPAD(r.table_name, 18) || r.action || ' by ' || r.changed_by || ': ' ||
        r.old_value || ' -> ' || r.new_value);
    END LOOP;
  END show_audit;

END pkg_admin_actions;
/

SELECT object_name, object_type, status FROM user_objects
 WHERE object_name IN ('PKG_RULES', 'PKG_ADMIN_ACTIONS', 'TRG_APP_USERS_HISTORY')
 ORDER BY object_name, object_type;
