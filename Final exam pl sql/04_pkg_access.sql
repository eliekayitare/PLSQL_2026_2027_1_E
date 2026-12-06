-- =============================================================
-- Clean Water Access Tracker
-- File   : 04_pkg_access.sql
-- Purpose: Every user action calls check_access first.
--          It stops: unknown users      (ORA-20003)
--                    inactive users     (ORA-20001)
--                    actions not allowed for the role (ORA-20002)
--          It also remembers who is logged in, so the history
--          (audit_log) shows the app user, e.g. officer1.
-- =============================================================
CREATE OR REPLACE PACKAGE pkg_access AS
  PROCEDURE check_access(p_user_id NUMBER, p_action VARCHAR2);
  FUNCTION  current_username RETURN VARCHAR2;
END pkg_access;
/

CREATE OR REPLACE PACKAGE BODY pkg_access AS

  g_username VARCHAR2(30);

  PROCEDURE check_access(p_user_id NUMBER, p_action VARCHAR2) IS
    v_username  VARCHAR2(30);
    v_active    CHAR(1);
    v_role_id   NUMBER;
    v_role_name VARCHAR2(20);
    v_allowed   NUMBER;
    e_inactive    EXCEPTION;
    e_not_allowed EXCEPTION;
  BEGIN
    SELECT u.username, u.is_active, u.role_id, r.role_name
    INTO v_username, v_active, v_role_id, v_role_name
    FROM app_users u
    JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_user_id;

    IF v_active = 'N' THEN
      RAISE e_inactive;
    END IF;

    SELECT COUNT(*) INTO v_allowed
    FROM role_permissions
    WHERE role_id = v_role_id
    AND action_name = UPPER(p_action);

    IF v_allowed = 0 THEN
      RAISE e_not_allowed;
    END IF;

    g_username := v_username;

  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003,
        'User ' || p_user_id || ' does not exist.');
    WHEN e_inactive THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Account ' || v_username || ' is inactive and cannot do any action.');
    WHEN e_not_allowed THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Role ' || v_role_name || ' is not allowed to ' || UPPER(p_action) || '.');
  END check_access;

  FUNCTION current_username RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_username, USER);
  END current_username;

END pkg_access;
/


EXEC pkg_access.check_access(1, 'LOAD_DATA');
EXEC pkg_access.check_access(5, 'CREATE_PROJECT');
EXEC pkg_access.check_access(4, 'CREATE_PROJECT');