-- =====================================================================
-- AeroState: 05_security_pkg.sql   (run as AEROSTATE)
-- AEROSTATE_SECURITY: one place to check "is this user active and
-- allowed to do this action?". Every API procedure calls check_access.
-- =====================================================================
CREATE OR REPLACE PACKAGE aerostate_security AS
  e_inactive_user  EXCEPTION;
  e_not_authorized EXCEPTION;
  e_unknown_user   EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_inactive_user,  -20001);
  PRAGMA EXCEPTION_INIT(e_not_authorized, -20002);
  PRAGMA EXCEPTION_INIT(e_unknown_user,   -20003);

  -- p_allowed_roles example: 'ADMIN' or 'ADMIN,CONTROLLER'
  PROCEDURE check_access (p_username IN VARCHAR2, p_allowed_roles IN VARCHAR2);

  -- returns the user_id after the same checks
  FUNCTION  get_user_id  (p_username IN VARCHAR2) RETURN NUMBER;
END aerostate_security;
/

CREATE OR REPLACE PACKAGE BODY aerostate_security AS

  PROCEDURE check_access (p_username IN VARCHAR2, p_allowed_roles IN VARCHAR2) IS
    l_status  users.status%TYPE;
    l_role    roles.role_name%TYPE;
  BEGIN
    SELECT u.status, r.role_name
    INTO   l_status, l_role
    FROM   users u
    JOIN   roles r ON r.role_id = u.role_id
    WHERE  u.username = p_username;

    IF l_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Access denied: account "' || p_username || '" is inactive.');
    END IF;

    IF INSTR(',' || UPPER(p_allowed_roles) || ',', ',' || l_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Access denied: role ' || l_role || ' cannot perform this action (allowed: '
        || p_allowed_roles || ').');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Access denied: unknown user "' || p_username || '".');
  END check_access;

  FUNCTION get_user_id (p_username IN VARCHAR2) RETURN NUMBER IS
    l_id users.user_id%TYPE;
  BEGIN
    SELECT user_id INTO l_id FROM users WHERE username = p_username;
    RETURN l_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Access denied: unknown user "' || p_username || '".');
  END get_user_id;

END aerostate_security;
/
SHOW ERRORS
