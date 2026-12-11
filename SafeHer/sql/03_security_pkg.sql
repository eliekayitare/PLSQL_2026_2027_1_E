-- =================================================================================================================================
-- SafeHer | 03_security_pkg.sql
-- PURPOSE:   The security package. Every action in SafeHer will call REQUIRE_ACTION first. 
-- It checks 3 things, in order: 1) the user exists,2) the user's account is ACTIVE,3) the user's ROLE is allowed to do this action
-- If any check fails, the action stops with a clear error message, and the attempt is written to AUDIT_LOG.
-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- =================================================================================================================================
CREATE OR REPLACE PACKAGE safeher_security_pkg AS
  
  e_user_not_found EXCEPTION;
  e_user_inactive  EXCEPTION;
  e_not_allowed    EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_user_not_found, -20001);
  PRAGMA EXCEPTION_INIT(e_user_inactive,  -20002);
  PRAGMA EXCEPTION_INIT(e_not_allowed,    -20003);

  FUNCTION  is_allowed(p_role IN VARCHAR2, p_action IN VARCHAR2) RETURN BOOLEAN;
  PROCEDURE require_action(p_user_id IN NUMBER, p_action IN VARCHAR2);
END safeher_security_pkg;
/

CREATE OR REPLACE PACKAGE BODY safeher_security_pkg AS

  PROCEDURE log_denied(p_user_id IN NUMBER, p_action IN VARCHAR2, p_reason IN VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO audit_log (user_id, action, table_name, record_id, new_value)
    VALUES (p_user_id, 'DENIED', 'SECURITY', p_action, SUBSTR(p_reason, 1, 1000));
    COMMIT;
  END log_denied;

  
  FUNCTION is_allowed(p_role IN VARCHAR2, p_action IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    IF p_action = 'SUBMIT_REPORT' THEN
      RETURN p_role IN ('REPORTER', 'COUNSELLOR', 'HEALTH_WORKER');
    ELSIF p_action IN ('GIVE_CONSENT', 'WITHDRAW_CONSENT') THEN
      RETURN p_role IN ('REPORTER', 'COUNSELLOR');
    ELSIF p_action IN ('ASSESS_RISK', 'OFFER_SUPPORT') THEN
      RETURN p_role IN ('COUNSELLOR', 'HEALTH_WORKER');
    ELSIF p_action = 'RECORD_CARE' THEN
      RETURN p_role = 'HEALTH_WORKER';
    ELSIF p_action = 'REFER_CASE' THEN
      RETURN p_role = 'COUNSELLOR';
    ELSIF p_action IN ('OPEN_INVESTIGATION', 'CLOSE_CASE') THEN
      RETURN p_role = 'INVESTIGATOR';
    ELSIF p_action = 'VIEW_STATS' THEN
      RETURN p_role IN ('ADMIN', 'ANALYST');
    ELSIF p_action IN ('MANAGE_USERS', 'RUN_LOAD') THEN
      RETURN p_role = 'ADMIN';
    END IF;
    RETURN FALSE;   
  END is_allowed;

  PROCEDURE require_action(p_user_id IN NUMBER, p_action IN VARCHAR2) IS
    l_role   roles.role_name%TYPE;
    l_status app_users.status%TYPE;
  BEGIN
    
    BEGIN
      SELECT r.role_name, u.status
      INTO   l_role, l_status
      FROM   app_users u JOIN roles r ON r.role_id = u.role_id
      WHERE  u.user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        log_denied(p_user_id, p_action, 'Unknown user');
        RAISE_APPLICATION_ERROR(-20001, 'Access denied: user ' || p_user_id || ' does not exist.');
    END;

    
    IF l_status <> 'ACTIVE' THEN
      log_denied(p_user_id, p_action, 'Inactive account');
      RAISE_APPLICATION_ERROR(-20002, 'Access denied: this account is inactive and cannot do any action.');
    END IF;

    
    IF NOT is_allowed(l_role, p_action) THEN
      log_denied(p_user_id, p_action, 'Role ' || l_role || ' not allowed');
      RAISE_APPLICATION_ERROR(-20003, 'Access denied: the role ' || l_role ||
                                      ' is not allowed to do ' || p_action || '.');
    END IF;
  END require_action;

END safeher_security_pkg;
/


INSERT INTO app_users (username, full_name, role_id)
  SELECT 'admin1',        'Demo Admin',        role_id FROM roles WHERE role_name = 'ADMIN';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'reporter1',     'Demo Reporter',     role_id FROM roles WHERE role_name = 'REPORTER';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'counsellor1',   'Demo Counsellor',   role_id FROM roles WHERE role_name = 'COUNSELLOR';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'health1',       'Demo Health Worker', role_id FROM roles WHERE role_name = 'HEALTH_WORKER';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'investigator1', 'Demo Investigator', role_id FROM roles WHERE role_name = 'INVESTIGATOR';
INSERT INTO app_users (username, full_name, role_id)
  SELECT 'analyst1',      'Demo Analyst',      role_id FROM roles WHERE role_name = 'ANALYST';
INSERT INTO app_users (username, full_name, role_id, status)
  SELECT 'old_admin',     'Former Admin (inactive)', role_id, 'INACTIVE' FROM roles WHERE role_name = 'ADMIN';
COMMIT;


SELECT u.user_id, u.username, r.role_name, u.status
FROM   app_users u JOIN roles r ON r.role_id = u.role_id
ORDER  BY u.user_id;