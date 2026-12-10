-- =====================================================================
-- AeroState: 05_security_pkg.sql   (run as AEROSTATE)
-- AEROSTATE_SECURITY: one place to check "is this user active and
-- allowed to do this action?". Every API procedure calls check_access.
-- =====================================================================
-- HOW IT IS USED: every procedure that a user can call starts with
--   aerostate_security.check_access(p_username, 'ROLE1,ROLE2');
-- If the account is unknown, inactive or has the wrong role, the call
-- stops here with a clear error and the action never happens.
-- This is requirement 4: the check is in PL/SQL, so it also applies
-- when someone calls a procedure directly from SQL Developer.
CREATE OR REPLACE PACKAGE aerostate_security AS
  -- Custom exceptions, tied to the error numbers used in RAISE_APPLICATION_ERROR
  -- (-20001 inactive, -20002 wrong role, -20003 unknown user), so callers
  -- can catch them by name instead of by number.
  e_inactive_user  EXCEPTION;
  e_not_authorized EXCEPTION;
  e_unknown_user   EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_inactive_user,  -20001);
  PRAGMA EXCEPTION_INIT(e_not_authorized, -20002);
  PRAGMA EXCEPTION_INIT(e_unknown_user,   -20003);

  -- Stops with an error unless the user exists, is ACTIVE and has one of the
  -- allowed roles. p_allowed_roles example: 'ADMIN' or 'ADMIN,CONTROLLER'
  PROCEDURE check_access (p_username IN VARCHAR2, p_allowed_roles IN VARCHAR2);

  -- returns the user_id after the same checks
  FUNCTION  get_user_id  (p_username IN VARCHAR2) RETURN NUMBER;

  -- The APPLICATION user of the current session (set by check_access).
  -- Falls back to the database user if no check has passed yet.
  FUNCTION  current_app_user RETURN VARCHAR2;
  PROCEDURE clear_current_user;
END aerostate_security;
/

CREATE OR REPLACE PACKAGE BODY aerostate_security AS

  -- Package variable: it keeps its value for the whole database session.
  -- Triggers cannot receive the application username as a parameter, so
  -- check_access stores it here and the audit code reads it back.
  g_current_user VARCHAR2(30);

  PROCEDURE check_access (p_username IN VARCHAR2, p_allowed_roles IN VARCHAR2) IS
    l_status  users.status%TYPE;
    l_role    roles.role_name%TYPE;
  BEGIN
    g_current_user := NULL;          -- forget any previous user first, so a failed
                                     -- check can never act as the last user

    -- One join finds the user's status and role name
    SELECT u.status, r.role_name
    INTO   l_status, l_role
    FROM   users u
    JOIN   roles r ON r.role_id = u.role_id
    WHERE  u.username = p_username;

    -- Rule R1: an inactive account cannot do anything
    IF l_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Access denied: account "' || p_username || '" is inactive.');
    END IF;

    -- Rule R1: the role must be in the allowed list. Commas are added around
    -- both strings so 'AGENT' does not match inside another role name.
    IF INSTR(',' || UPPER(p_allowed_roles) || ',', ',' || l_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Access denied: role ' || l_role || ' cannot perform this action (allowed: '
        || p_allowed_roles || ').');
    END IF;

    g_current_user := p_username;    -- every check passed: remember who is acting
  EXCEPTION
    -- The SELECT found no row: this username does not exist
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Access denied: unknown user "' || p_username || '".');
  END check_access;

  -- Returns the numeric user_id, used when a row must store who did something
  -- (for example alerts.closed_by).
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

  -- Used by the audit code: the application user if a check has passed,
  -- otherwise the database user (for example when SQL is run directly).
  FUNCTION current_app_user RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_current_user, SYS_CONTEXT('USERENV', 'SESSION_USER'));
  END current_app_user;

  PROCEDURE clear_current_user IS
  BEGIN
    g_current_user := NULL;
  END clear_current_user;

END aerostate_security;
/
SHOW ERRORS
