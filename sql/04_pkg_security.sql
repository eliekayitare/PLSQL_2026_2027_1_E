-- =====================================================================
-- 04_pkg_security.sql  (run as RSAMS)
-- PKG_ERR       : custom exceptions + one place that raises them with a
--                 clear, user-readable message.
-- PKG_SECURITY  : login / logout, password hashing, server-side role and
--                 active-account checks used by EVERY action (Rules 5, 6),
--                 and the audit writer used by triggers and packages (Rule 8).
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_err AS
  -- security
  e_not_logged_in      EXCEPTION; c_not_logged_in      CONSTANT PLS_INTEGER := -20001;
  e_account_inactive   EXCEPTION; c_account_inactive   CONSTANT PLS_INTEGER := -20002;
  e_not_authorized     EXCEPTION; c_not_authorized     CONSTANT PLS_INTEGER := -20003;
  e_bad_credentials    EXCEPTION; c_bad_credentials    CONSTANT PLS_INTEGER := -20004;
  e_direct_dml         EXCEPTION; c_direct_dml         CONSTANT PLS_INTEGER := -20005;
  -- data rules
  e_not_found          EXCEPTION; c_not_found          CONSTANT PLS_INTEGER := -20010;
  e_duplicate_key      EXCEPTION; c_duplicate_key      CONSTANT PLS_INTEGER := -20011;
  e_invalid_value      EXCEPTION; c_invalid_value      CONSTANT PLS_INTEGER := -20012;
  e_missing_parent     EXCEPTION; c_missing_parent     CONSTANT PLS_INTEGER := -20013;
  e_has_children       EXCEPTION; c_has_children       CONSTANT PLS_INTEGER := -20014;
  -- user administration
  e_user_rule          EXCEPTION; c_user_rule          CONSTANT PLS_INTEGER := -20020;
  -- audit / prediction
  e_audit_immutable    EXCEPTION; c_audit_immutable    CONSTANT PLS_INTEGER := -20030;
  e_prediction_invalid EXCEPTION; c_prediction_invalid CONSTANT PLS_INTEGER := -20040;
  -- chatbot
  e_chat_blocked       EXCEPTION; c_chat_blocked       CONSTANT PLS_INTEGER := -20050;

  PRAGMA EXCEPTION_INIT(e_not_logged_in,      -20001);
  PRAGMA EXCEPTION_INIT(e_account_inactive,   -20002);
  PRAGMA EXCEPTION_INIT(e_not_authorized,     -20003);
  PRAGMA EXCEPTION_INIT(e_bad_credentials,    -20004);
  PRAGMA EXCEPTION_INIT(e_direct_dml,         -20005);
  PRAGMA EXCEPTION_INIT(e_not_found,          -20010);
  PRAGMA EXCEPTION_INIT(e_duplicate_key,      -20011);
  PRAGMA EXCEPTION_INIT(e_invalid_value,      -20012);
  PRAGMA EXCEPTION_INIT(e_missing_parent,     -20013);
  PRAGMA EXCEPTION_INIT(e_has_children,       -20014);
  PRAGMA EXCEPTION_INIT(e_user_rule,          -20020);
  PRAGMA EXCEPTION_INIT(e_audit_immutable,    -20030);
  PRAGMA EXCEPTION_INIT(e_prediction_invalid, -20040);
  PRAGMA EXCEPTION_INIT(e_chat_blocked,       -20050);

  -- Raise error p_code with a readable message (prefix shows the rule area)
  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_message IN VARCHAR2);
END pkg_err;
/

CREATE OR REPLACE PACKAGE BODY pkg_err AS
  PROCEDURE raise_error(p_code IN PLS_INTEGER, p_message IN VARCHAR2) IS
    l_prefix VARCHAR2(40);
  BEGIN
    l_prefix := CASE
                  WHEN p_code BETWEEN -20009 AND -20001 THEN 'ACCESS DENIED: '
                  WHEN p_code BETWEEN -20019 AND -20010 THEN 'DATA RULE VIOLATION: '
                  WHEN p_code BETWEEN -20029 AND -20020 THEN 'USER ADMIN RULE: '
                  WHEN p_code = -20030                  THEN 'AUDIT PROTECTION: '
                  WHEN p_code = -20040                  THEN 'PREDICTION RULE: '
                  WHEN p_code = -20050                  THEN 'CHATBOT: '
                  ELSE 'ERROR: '
                END;
    RAISE_APPLICATION_ERROR(p_code, l_prefix || p_message);
  END raise_error;
END pkg_err;
/

CREATE OR REPLACE PACKAGE pkg_security AS
  -- session state (one Oracle session = one logged-in application user)
  g_bulk_load  BOOLEAN := FALSE;   -- TRUE only while PKG_ETL loads data

  PROCEDURE login (p_username IN VARCHAR2, p_password IN VARCHAR2);
  PROCEDURE logout;

  FUNCTION hash_password (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION current_username RETURN VARCHAR2;
  FUNCTION current_role     RETURN VARCHAR2;
  FUNCTION is_logged_in     RETURN BOOLEAN;

  -- Raises -20001/-20002/-20003 unless the logged-in user is ACTIVE and
  -- holds one of the roles in p_roles (comma separated, e.g. 'ADMIN,ANALYST').
  -- The account is re-read from APP_USERS on every call, so deactivating a
  -- user takes effect immediately - even in an already open session.
  PROCEDURE require_role (p_roles IN VARCHAR2);

  -- Used by statement-level guard triggers on the core tables.
  PROCEDURE assert_data_change_allowed (p_table IN VARCHAR2);

  -- Immutable audit writer (autonomous so failed actions are still logged)
  PROCEDURE audit_event (p_action      IN VARCHAR2,
                         p_object_name IN VARCHAR2,
                         p_object_key  IN VARCHAR2 DEFAULT NULL,
                         p_old_values  IN VARCHAR2 DEFAULT NULL,
                         p_new_values  IN VARCHAR2 DEFAULT NULL,
                         p_details     IN VARCHAR2 DEFAULT NULL,
                         p_autonomous  IN BOOLEAN  DEFAULT FALSE);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  c_max_failed_logins CONSTANT PLS_INTEGER := 5;

  g_user_id   app_users.user_id%TYPE;
  g_username  app_users.username%TYPE;
  g_role      roles.role_code%TYPE;

  -- --------------------------------------------------------------------
  PROCEDURE write_audit (p_action VARCHAR2, p_object_name VARCHAR2, p_object_key VARCHAR2,
                         p_old VARCHAR2, p_new VARCHAR2, p_details VARCHAR2,
                         p_actor VARCHAR2) IS
  BEGIN
    INSERT INTO audit_log (actor, actor_role, action, object_name, object_key,
                           old_values, new_values, details)
    VALUES (NVL(p_actor, 'DB:' || USER), g_role, p_action, p_object_name, p_object_key,
            SUBSTR(p_old, 1, 4000), SUBSTR(p_new, 1, 4000), SUBSTR(p_details, 1, 1000));
  END write_audit;

  PROCEDURE write_audit_autonomous (p_action VARCHAR2, p_object_name VARCHAR2, p_object_key VARCHAR2,
                                    p_old VARCHAR2, p_new VARCHAR2, p_details VARCHAR2,
                                    p_actor VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    write_audit(p_action, p_object_name, p_object_key, p_old, p_new, p_details, p_actor);
    COMMIT;
  END write_audit_autonomous;

  PROCEDURE audit_event (p_action      IN VARCHAR2,
                         p_object_name IN VARCHAR2,
                         p_object_key  IN VARCHAR2 DEFAULT NULL,
                         p_old_values  IN VARCHAR2 DEFAULT NULL,
                         p_new_values  IN VARCHAR2 DEFAULT NULL,
                         p_details     IN VARCHAR2 DEFAULT NULL,
                         p_autonomous  IN BOOLEAN  DEFAULT FALSE) IS
  BEGIN
    IF p_autonomous THEN
      write_audit_autonomous(p_action, p_object_name, p_object_key, p_old_values, p_new_values, p_details, g_username);
    ELSE
      write_audit(p_action, p_object_name, p_object_key, p_old_values, p_new_values, p_details, g_username);
    END IF;
  END audit_event;

  -- --------------------------------------------------------------------
  FUNCTION hash_password (p_username IN VARCHAR2, p_password IN VARCHAR2) RETURN VARCHAR2 IS
    l_hash VARCHAR2(64);
  BEGIN
    -- salted SHA-256 (username is the salt); STANDARD_HASH needs no extra grants
    SELECT RAWTOHEX(STANDARD_HASH('RSAMS#' || LOWER(p_username) || '#' || p_password, 'SHA256'))
      INTO l_hash FROM dual;
    RETURN l_hash;
  END hash_password;

  -- --------------------------------------------------------------------
  PROCEDURE lock_account (p_user_id NUMBER, p_username VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE app_users SET is_active = 'N', updated_by = 'SYSTEM', updated_at = SYSTIMESTAMP
     WHERE user_id = p_user_id;
    INSERT INTO risk_alerts (alert_type, alert_level, reference_key, message)
    VALUES ('ACCOUNT_LOCKED', 'WARNING', p_username,
            'Account "' || p_username || '" was locked after ' || c_max_failed_logins || ' failed login attempts.');
    COMMIT;
  END lock_account;

  PROCEDURE register_failed_login (p_user_id NUMBER, p_username VARCHAR2, p_new_count NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE app_users SET failed_logins = p_new_count WHERE user_id = p_user_id;
    COMMIT;
  END register_failed_login;

  PROCEDURE login (p_username IN VARCHAR2, p_password IN VARCHAR2) IS
    l_user  app_users%ROWTYPE;
    l_role  roles.role_code%TYPE;
  BEGIN
    logout;
    BEGIN
      SELECT * INTO l_user FROM app_users WHERE username = LOWER(TRIM(p_username));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        write_audit_autonomous('LOGIN_FAILED', 'APP_USERS', LOWER(p_username), NULL, NULL,
                               'Unknown username', LOWER(p_username));
        pkg_err.raise_error(pkg_err.c_bad_credentials, 'Invalid username or password.');
    END;

    IF l_user.is_active = 'N' THEN
      write_audit_autonomous('LOGIN_FAILED', 'APP_USERS', l_user.username, NULL, NULL,
                             'Inactive account tried to log in', l_user.username);
      pkg_err.raise_error(pkg_err.c_account_inactive,
        'Account "' || l_user.username || '" is inactive. Contact an administrator.');
    END IF;

    IF l_user.password_hash <> hash_password(l_user.username, p_password) THEN
      register_failed_login(l_user.user_id, l_user.username, l_user.failed_logins + 1);
      write_audit_autonomous('LOGIN_FAILED', 'APP_USERS', l_user.username, NULL, NULL,
                             'Wrong password (attempt ' || (l_user.failed_logins + 1) || ')', l_user.username);
      IF l_user.failed_logins + 1 >= c_max_failed_logins THEN
        lock_account(l_user.user_id, l_user.username);
        pkg_err.raise_error(pkg_err.c_account_inactive,
          'Too many failed attempts. Account "' || l_user.username || '" is now locked.');
      END IF;
      pkg_err.raise_error(pkg_err.c_bad_credentials, 'Invalid username or password.');
    END IF;

    SELECT r.role_code INTO l_role FROM roles r WHERE r.role_id = l_user.role_id;

    g_user_id  := l_user.user_id;
    g_username := l_user.username;
    g_role     := l_role;
    DBMS_SESSION.SET_IDENTIFIER(l_user.username);

    UPDATE app_users SET failed_logins = 0, last_login = SYSTIMESTAMP WHERE user_id = l_user.user_id;
    write_audit('LOGIN', 'APP_USERS', l_user.username, NULL, NULL, 'Successful login as ' || l_role, g_username);
    COMMIT;
  END login;

  PROCEDURE logout IS
  BEGIN
    IF g_username IS NOT NULL THEN
      write_audit_autonomous('LOGOUT', 'APP_USERS', g_username, NULL, NULL, NULL, g_username);
    END IF;
    g_user_id := NULL; g_username := NULL; g_role := NULL; g_bulk_load := FALSE;
    DBMS_SESSION.CLEAR_IDENTIFIER;
  END logout;

  FUNCTION current_username RETURN VARCHAR2 IS BEGIN RETURN g_username; END;
  FUNCTION current_role     RETURN VARCHAR2 IS BEGIN RETURN g_role;     END;
  FUNCTION is_logged_in     RETURN BOOLEAN  IS BEGIN RETURN g_username IS NOT NULL; END;

  -- --------------------------------------------------------------------
  PROCEDURE require_role (p_roles IN VARCHAR2) IS
    l_active  app_users.is_active%TYPE;
    l_role    roles.role_code%TYPE;
  BEGIN
    IF g_username IS NULL THEN
      pkg_err.raise_error(pkg_err.c_not_logged_in, 'You must log in first (PKG_SECURITY.LOGIN).');
    END IF;

    BEGIN
      SELECT u.is_active, r.role_code INTO l_active, l_role
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.user_id = g_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        logout;
        pkg_err.raise_error(pkg_err.c_not_logged_in, 'Your account no longer exists.');
    END;

    IF l_active = 'N' THEN                                                    -- Rule 6
      pkg_err.raise_error(pkg_err.c_account_inactive,
        'Account "' || g_username || '" is inactive and cannot perform system operations.');
    END IF;

    g_role := l_role;  -- pick up role changes made by an administrator
    IF INSTR(',' || UPPER(REPLACE(p_roles, ' ')) || ',', ',' || l_role || ',') = 0 THEN   -- Rule 5
      audit_event('ACCESS_DENIED', 'SECURITY', g_username, NULL, NULL,
                  'Role ' || l_role || ' tried an action reserved for ' || p_roles, TRUE);
      pkg_err.raise_error(pkg_err.c_not_authorized,
        'Role ' || l_role || ' is not allowed to do this. Required role: ' || p_roles || '.');
    END IF;
  END require_role;

  PROCEDURE assert_data_change_allowed (p_table IN VARCHAR2) IS
  BEGIN
    IF g_username IS NULL THEN
      pkg_err.raise_error(pkg_err.c_direct_dml,
        'Direct changes to ' || p_table || ' are blocked. Log in and use the PKG_DATA_OPS / PKG_ETL procedures.');
    END IF;
    require_role('DATA_OFFICER');
  END assert_data_change_allowed;
END pkg_security;
/
