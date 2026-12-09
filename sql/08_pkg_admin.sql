-- =====================================================================
-- 08_pkg_admin.sql  (run as RSAMS)
-- ADMINISTRATOR actions: manage accounts, assign roles, control access.
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_admin AS
  -- one-time setup: creates the first administrator, refuses if any user exists
  PROCEDURE bootstrap_admin (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2);

  PROCEDURE create_user  (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_email IN VARCHAR2,
                          p_password IN VARCHAR2, p_role_code IN VARCHAR2);
  PROCEDURE assign_role  (p_username IN VARCHAR2, p_role_code IN VARCHAR2);
  PROCEDURE set_active   (p_username IN VARCHAR2, p_active IN VARCHAR2);
  PROCEDURE reset_password (p_username IN VARCHAR2, p_new_password IN VARCHAR2);

  FUNCTION  list_users RETURN SYS_REFCURSOR;
  FUNCTION  get_audit_log (p_object IN VARCHAR2 DEFAULT NULL, p_actor IN VARCHAR2 DEFAULT NULL,
                           p_limit IN PLS_INTEGER DEFAULT 500) RETURN SYS_REFCURSOR;
  PROCEDURE print_users;
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

  FUNCTION role_id_of (p_role_code IN VARCHAR2) RETURN NUMBER IS
    l_id roles.role_id%TYPE;
  BEGIN
    SELECT role_id INTO l_id FROM roles WHERE role_code = UPPER(TRIM(p_role_code));
    RETURN l_id;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    pkg_err.raise_error(pkg_err.c_invalid_value, 'Role "' || p_role_code || '" does not exist. Use ADMIN, DATA_OFFICER or ANALYST.');
  END role_id_of;

  PROCEDURE check_password (p_password IN VARCHAR2) IS
  BEGIN
    IF p_password IS NULL OR LENGTH(p_password) < 8
       OR NOT REGEXP_LIKE(p_password, '[0-9]') OR NOT REGEXP_LIKE(p_password, '[A-Za-z]') THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'Password must have at least 8 characters, with letters and digits.');
    END IF;
  END check_password;

  FUNCTION user_exists (p_username IN VARCHAR2) RETURN BOOLEAN IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM app_users WHERE username = LOWER(TRIM(p_username));
    RETURN l_n > 0;
  END user_exists;

  FUNCTION active_admins RETURN PLS_INTEGER IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM app_users u JOIN roles r ON r.role_id = u.role_id
     WHERE r.role_code = 'ADMIN' AND u.is_active = 'Y';
    RETURN l_n;
  END active_admins;

  -- ------------------------------------------------------------------
  PROCEDURE bootstrap_admin (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2) IS
    l_n    PLS_INTEGER;
    l_role NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM app_users;
    IF l_n > 0 THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'Bootstrap refused: users already exist. Log in as an administrator.');
    END IF;
    check_password(p_password);
    l_role := role_id_of('ADMIN');   -- private function: call it in PL/SQL, not inside the SQL
    INSERT INTO app_users (username, full_name, password_hash, role_id)
    VALUES (LOWER(TRIM(p_username)), p_full_name,
            pkg_security.hash_password(p_username, p_password), l_role);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: first administrator "' || LOWER(p_username) || '" created.');
  END bootstrap_admin;

  PROCEDURE create_user (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_email IN VARCHAR2,
                         p_password IN VARCHAR2, p_role_code IN VARCHAR2) IS
    l_role NUMBER;
  BEGIN
    pkg_security.require_role('ADMIN');
    IF p_username IS NULL OR NOT REGEXP_LIKE(LOWER(TRIM(p_username)), '^[a-z][a-z0-9_.]{2,29}$') THEN
      pkg_err.raise_error(pkg_err.c_user_rule,
        'Username must be 3-30 characters: a letter first, then letters, digits, "_" or ".".');
    END IF;
    IF user_exists(p_username) THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'Username "' || LOWER(p_username) || '" is already taken.');
    END IF;
    IF p_full_name IS NULL THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'Full name is required.');
    END IF;
    IF p_email IS NOT NULL AND NOT REGEXP_LIKE(p_email, '^[^@ ]+@[^@ ]+\.[^@ ]+$') THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'Email "' || p_email || '" is not valid.');
    END IF;
    check_password(p_password);
    l_role := role_id_of(p_role_code);
    INSERT INTO app_users (username, full_name, email, password_hash, role_id)
    VALUES (LOWER(TRIM(p_username)), p_full_name, p_email,
            pkg_security.hash_password(p_username, p_password), l_role);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: user "' || LOWER(p_username) || '" created with role ' || UPPER(p_role_code) || '.');
  END create_user;

  PROCEDURE assign_role (p_username IN VARCHAR2, p_role_code IN VARCHAR2) IS
    l_role     NUMBER;
    l_old_role roles.role_code%TYPE;
  BEGIN
    pkg_security.require_role('ADMIN');
    l_role := role_id_of(p_role_code);
    BEGIN
      SELECT r.role_code INTO l_old_role FROM app_users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.username = LOWER(TRIM(p_username));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'User "' || p_username || '" not found.');
    END;
    IF l_old_role = 'ADMIN' AND UPPER(p_role_code) <> 'ADMIN' AND active_admins <= 1 THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'Cannot remove the ADMIN role from the last active administrator.');
    END IF;
    UPDATE app_users SET role_id = l_role WHERE username = LOWER(TRIM(p_username));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: "' || LOWER(p_username) || '" now has role ' || UPPER(p_role_code) || '.');
  END assign_role;

  PROCEDURE set_active (p_username IN VARCHAR2, p_active IN VARCHAR2) IS
    l_role   roles.role_code%TYPE;
    l_active app_users.is_active%TYPE := UPPER(TRIM(p_active));
  BEGIN
    pkg_security.require_role('ADMIN');
    IF l_active NOT IN ('Y','N') OR l_active IS NULL THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Active flag must be Y or N.');
    END IF;
    BEGIN
      SELECT r.role_code INTO l_role FROM app_users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.username = LOWER(TRIM(p_username));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'User "' || p_username || '" not found.');
    END;
    IF l_active = 'N' AND LOWER(TRIM(p_username)) = pkg_security.current_username THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'You cannot deactivate your own account.');
    END IF;
    IF l_active = 'N' AND l_role = 'ADMIN' AND active_admins <= 1 THEN
      pkg_err.raise_error(pkg_err.c_user_rule, 'Cannot deactivate the last active administrator.');
    END IF;
    UPDATE app_users SET is_active = l_active WHERE username = LOWER(TRIM(p_username));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: "' || LOWER(p_username) || '" is now ' ||
                         CASE l_active WHEN 'Y' THEN 'ACTIVE' ELSE 'INACTIVE' END || '.');
  END set_active;

  PROCEDURE reset_password (p_username IN VARCHAR2, p_new_password IN VARCHAR2) IS
  BEGIN
    pkg_security.require_role('ADMIN');
    check_password(p_new_password);
    UPDATE app_users
       SET password_hash = pkg_security.hash_password(p_username, p_new_password), failed_logins = 0
     WHERE username = LOWER(TRIM(p_username));
    IF SQL%ROWCOUNT = 0 THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'User "' || p_username || '" not found.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: password reset for "' || LOWER(p_username) || '".');
  END reset_password;

  -- ------------------------------------------------------------------
  FUNCTION list_users RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN');
    OPEN l_rc FOR
      SELECT u.user_id, u.username, u.full_name, u.email, r.role_code, u.is_active,
             u.failed_logins, u.last_login, u.created_by, u.created_at
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
       ORDER BY u.user_id;
    RETURN l_rc;
  END list_users;

  FUNCTION get_audit_log (p_object IN VARCHAR2 DEFAULT NULL, p_actor IN VARCHAR2 DEFAULT NULL,
                          p_limit IN PLS_INTEGER DEFAULT 500) RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,ANALYST');
    OPEN l_rc FOR
      SELECT audit_id, event_time, actor, actor_role, action, object_name, object_key,
             old_values, new_values, details
        FROM audit_log
       WHERE (p_object IS NULL OR object_name = UPPER(p_object))
         AND (p_actor  IS NULL OR actor = LOWER(p_actor))
       ORDER BY audit_id DESC
       FETCH FIRST p_limit ROWS ONLY;
    RETURN l_rc;
  END get_audit_log;

  PROCEDURE print_users IS
    CURSOR c_users IS
      SELECT u.username, u.full_name, r.role_code, u.is_active, u.last_login
        FROM app_users u JOIN roles r ON r.role_id = u.role_id ORDER BY r.role_id, u.username;
  BEGIN
    pkg_security.require_role('ADMIN');
    DBMS_OUTPUT.PUT_LINE(RPAD('Username', 18) || RPAD('Full name', 28) || RPAD('Role', 14) || 'Active');
    FOR u IN c_users LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(u.username, 18) || RPAD(u.full_name, 28) || RPAD(u.role_code, 14) || u.is_active);
    END LOOP;
  END print_users;
END pkg_admin;
/
