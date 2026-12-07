-- =============================================================
-- Final Project | Phase 6 : security_pkg
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : demo users, role check, inactive-user check and
--           custom exceptions with clear messages
-- =============================================================

SET SERVEROUTPUT ON

-- 1. Demo users (one per role, plus one inactive account)
INSERT INTO users (username, full_name, role_id, is_active)
SELECT 'seis_jean', 'Jean Habimana', role_id, 'Y'
FROM roles WHERE role_name = 'SEISMOLOGIST'
AND NOT EXISTS (SELECT 1 FROM users WHERE username = 'seis_jean');

INSERT INTO users (username, full_name, role_id, is_active)
SELECT 'officer_marie', 'Marie Mukamana', role_id, 'Y'
FROM roles WHERE role_name = 'EMERGENCY_OFFICER'
AND NOT EXISTS (SELECT 1 FROM users WHERE username = 'officer_marie');

INSERT INTO users (username, full_name, role_id, is_active)
SELECT 'admin_keza', 'Keza Edwina', role_id, 'Y'
FROM roles WHERE role_name = 'ADMIN'
AND NOT EXISTS (SELECT 1 FROM users WHERE username = 'admin_keza');

INSERT INTO users (username, full_name, role_id, is_active)
SELECT 'officer_old', 'Paul Nkurunziza', role_id, 'N'
FROM roles WHERE role_name = 'EMERGENCY_OFFICER'
AND NOT EXISTS (SELECT 1 FROM users WHERE username = 'officer_old');

COMMIT;

-- 2. Package specification
CREATE OR REPLACE PACKAGE security_pkg AS
  e_user_not_found EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_user_not_found, -20101);
  e_user_inactive  EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_user_inactive, -20102);
  e_not_allowed    EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_not_allowed, -20103);

  FUNCTION get_role(p_username IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION is_allowed(p_role IN VARCHAR2, p_action IN VARCHAR2) RETURN BOOLEAN;
  PROCEDURE check_access(p_username IN VARCHAR2, p_action IN VARCHAR2);
  PROCEDURE deactivate_user(p_admin IN VARCHAR2, p_target IN VARCHAR2);
END security_pkg;
/

-- 3. Package body
CREATE OR REPLACE PACKAGE BODY security_pkg AS

  PROCEDURE load_user(p_username IN VARCHAR2,
                      o_role OUT VARCHAR2, o_active OUT CHAR) IS
  BEGIN
    SELECT r.role_name, u.is_active
    INTO   o_role, o_active
    FROM   users u JOIN roles r ON r.role_id = u.role_id
    WHERE  u.username = p_username;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20101,
        'User "' || p_username || '" does not exist.');
  END load_user;

  FUNCTION get_role(p_username IN VARCHAR2) RETURN VARCHAR2 IS
    v_role   VARCHAR2(30);
    v_active CHAR(1);
  BEGIN
    load_user(p_username, v_role, v_active);
    RETURN v_role;
  END get_role;

  FUNCTION is_allowed(p_role IN VARCHAR2, p_action IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    IF p_action IN ('LOAD_DATA', 'CLEAN_DATA', 'CORRECT_EVENT') THEN
      RETURN p_role = 'SEISMOLOGIST';
    ELSIF p_action IN ('ACKNOWLEDGE_ALERT', 'CLOSE_ALERT') THEN
      RETURN p_role = 'EMERGENCY_OFFICER';
    ELSIF p_action IN ('MANAGE_USERS', 'SET_THRESHOLD', 'VIEW_AUDIT') THEN
      RETURN p_role = 'ADMIN';
    ELSIF p_action = 'RUN_PREDICTION' THEN
      RETURN p_role IN ('SEISMOLOGIST', 'ADMIN');
    ELSIF p_action IN ('VIEW_ALERTS', 'VIEW_REPORTS') THEN
      RETURN TRUE;
    END IF;
    RETURN FALSE;
  END is_allowed;

  PROCEDURE check_access(p_username IN VARCHAR2, p_action IN VARCHAR2) IS
    v_role   VARCHAR2(30);
    v_active CHAR(1);
  BEGIN
    load_user(p_username, v_role, v_active);
    IF v_active = 'N' THEN
      RAISE_APPLICATION_ERROR(-20102,
        'Account "' || p_username || '" is inactive and cannot do any action.');
    END IF;
    IF NOT is_allowed(v_role, p_action) THEN
      RAISE_APPLICATION_ERROR(-20103,
        'Access denied: role ' || v_role || ' cannot do ' || p_action || '.');
    END IF;
  END check_access;

  PROCEDURE deactivate_user(p_admin IN VARCHAR2, p_target IN VARCHAR2) IS
  BEGIN
    check_access(p_admin, 'MANAGE_USERS');
    UPDATE users SET is_active = 'N' WHERE username = p_target;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20101,
        'User "' || p_target || '" does not exist.');
    END IF;
    COMMIT;
  END deactivate_user;

END security_pkg;
/

SHOW ERRORS