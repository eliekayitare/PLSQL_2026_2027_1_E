CREATE OR REPLACE PACKAGE pkg_security AS
  -- Returns the user_id when the user may do the action, otherwise raises an error
  FUNCTION check_access (p_username VARCHAR2, p_action VARCHAR2) RETURN NUMBER;
  FUNCTION manages_park (p_user_id NUMBER, p_park_id NUMBER) RETURN BOOLEAN;
  PROCEDURE require_park (p_user_id NUMBER, p_park_id NUMBER);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

  FUNCTION check_access (p_username VARCHAR2, p_action VARCHAR2) RETURN NUMBER IS
    v_user_id  app_users.user_id%TYPE;
    v_role_id  app_users.role_id%TYPE;
    v_status   app_users.status%TYPE;
    v_allowed  PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT user_id, role_id, status
        INTO v_user_id, v_role_id, v_status
        FROM app_users
       WHERE username = LOWER(p_username);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'Unknown user: ' || p_username);
    END;

    -- Rule 1: an inactive user can do nothing
    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001, 'User ' || p_username || ' is inactive');
    END IF;

    -- Rule 2: the role must allow the action
    SELECT COUNT(*) INTO v_allowed
      FROM role_permissions
     WHERE role_id = v_role_id AND action_code = UPPER(p_action);

    IF v_allowed = 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
        'User ' || p_username || ' is not allowed to do ' || UPPER(p_action));
    END IF;

    RETURN v_user_id;
  END check_access;

  -- Rule 3: admins manage every park, rangers only their assigned parks
  FUNCTION manages_park (p_user_id NUMBER, p_park_id NUMBER) RETURN BOOLEAN IS
    v_role  roles.role_name%TYPE;
    v_n     PLS_INTEGER;
  BEGIN
    SELECT r.role_name INTO v_role
      FROM app_users u JOIN roles r ON r.role_id = u.role_id
     WHERE u.user_id = p_user_id;

    IF v_role = 'ADMIN' THEN
      RETURN TRUE;
    END IF;

    SELECT COUNT(*) INTO v_n
      FROM user_park_assignments
     WHERE user_id = p_user_id AND park_id = p_park_id;

    RETURN v_n > 0 AND v_role = 'RANGER';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN FALSE;
  END manages_park;

  PROCEDURE require_park (p_user_id NUMBER, p_park_id NUMBER) IS
  BEGIN
    IF NOT manages_park(p_user_id, p_park_id) THEN
      RAISE_APPLICATION_ERROR(-20002, 'You are not assigned to this park');
    END IF;
  END require_park;

END pkg_security;
/

SELECT object_type, status FROM user_objects
WHERE object_name = 'PKG_SECURITY' ORDER BY object_type;

