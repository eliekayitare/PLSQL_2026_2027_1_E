-- PKG_SECURITY (body)
CREATE OR REPLACE PACKAGE BODY pkg_security AS

  -- The logged-in user of THIS session. Package variables live per session, and only
  -- login (after the password check) can set them.
  g_user_id     system_user.user_id%TYPE;
  g_username    system_user.username%TYPE;
  g_role        system_user.role%TYPE;
  g_district_id system_user.district_id%TYPE;
  c_service_user CONSTANT VARCHAR2(30) := 'uhis_scheduler';   -- phase 9: the scheduler job's account

  ---------------------------------------------------------------- passwords
  -- Stored as  salt$hash  where hash = SHA-256(salt || password), 64 hex characters.
  -- The random salt makes two equal passwords give two different hashes.
  FUNCTION hash_password (p_password VARCHAR2, p_salt VARCHAR2) RETURN VARCHAR2 IS
    l_hash VARCHAR2(64);
  BEGIN
    SELECT RAWTOHEX(STANDARD_HASH(p_salt || p_password, 'SHA256')) INTO l_hash FROM dual;
    RETURN p_salt || '$' || l_hash;
  END hash_password;

  FUNCTION new_hash (p_password VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN hash_password(p_password, DBMS_RANDOM.STRING('X', 16));
  END new_hash;

  FUNCTION password_matches (p_password VARCHAR2, p_stored VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN hash_password(p_password, SUBSTR(p_stored, 1, INSTR(p_stored, '$') - 1)) = p_stored;
  END password_matches;

  PROCEDURE check_strength (p_password VARCHAR2) IS
  BEGIN
    IF LENGTH(p_password) < 8 OR p_password IS NULL
       OR NOT REGEXP_LIKE(p_password, '[A-Za-z]') OR NOT REGEXP_LIKE(p_password, '[0-9]') THEN
      pkg_errors.raise_error(pkg_errors.c_weak_password);
    END IF;
  END check_strength;

  ---------------------------------------------------------------- users
  PROCEDURE insert_user (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2,
                         p_role VARCHAR2, p_district_code NUMBER) IS
    l_username    system_user.username%TYPE := LOWER(TRIM(p_username));
    l_role        system_user.role%TYPE     := UPPER(TRIM(p_role));
    l_district_id location.location_id%TYPE;
    l_hash        system_user.password_hash%TYPE;
  BEGIN
    IF NOT REGEXP_LIKE(l_username, '^[a-z][a-z0-9_]{2,29}$') THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data,
        'username: 3-30 characters, letters, digits or _, starting with a letter');
    END IF;
    IF l_role NOT IN ('ANALYST', 'DISTRICT_OFFICER', 'BUDGET_OFFICER', 'ADMIN', 'AUDITOR') THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'unknown role ' || l_role);
    END IF;
    IF TRIM(p_full_name) IS NULL THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'full name is required');
    END IF;
    check_strength(p_password);

    IF l_role = 'DISTRICT_OFFICER' THEN
      BEGIN
        SELECT location_id INTO l_district_id
          FROM location WHERE location_type = 'DISTRICT' AND location_code = p_district_code;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          pkg_errors.raise_error(pkg_errors.c_bad_user_data,
            'a district officer needs a valid district code (11-57), got ' || NVL(TO_CHAR(p_district_code), 'none'));
      END;
    END IF;

    -- a private package function cannot be called inside SQL (PLS-00231): hash first
    l_hash := new_hash(p_password);
    BEGIN
      INSERT INTO system_user (username, password_hash, full_name, role, district_id)
      VALUES (l_username, l_hash, TRIM(p_full_name), l_role, l_district_id);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'username ' || l_username || ' is taken');
    END;
    pkg_audit.log_action('USER_CREATED', 'SYSTEM_USER', l_username, NULL,
                         'role=' || l_role || CASE WHEN p_district_code IS NOT NULL
                                                   THEN ' district=' || p_district_code END);
    COMMIT;
  END insert_user;

  PROCEDURE create_first_admin (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2) IS
    l_admins PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_admins FROM system_user WHERE role = 'ADMIN';
    IF l_admins > 0 THEN
      pkg_errors.raise_error(pkg_errors.c_admin_exists);
    END IF;
    insert_user(p_username, p_password, p_full_name, 'ADMIN', NULL);
  END create_first_admin;

  ---------------------------------------------------------------- session
  PROCEDURE clear_session IS
  BEGIN
    g_user_id := NULL; g_username := NULL; g_role := NULL; g_district_id := NULL;
    DBMS_SESSION.SET_IDENTIFIER(NULL);
  END clear_session;

  PROCEDURE login (p_username VARCHAR2, p_password VARCHAR2) IS
    l_user system_user%ROWTYPE;
  BEGIN
    clear_session;
    BEGIN
      SELECT * INTO l_user FROM system_user WHERE username = LOWER(TRIM(p_username));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN l_user.user_id := NULL;   -- unknown user
    END;

    -- unknown user and wrong password get the SAME answer: no hint which usernames exist
    -- the service account of the scheduler job never logs in with a password (phase 9)
    IF l_user.user_id IS NULL OR l_user.username = c_service_user
       OR NOT password_matches(p_password, l_user.password_hash) THEN
      pkg_audit.log_action('LOGIN_FAILED', 'SYSTEM_USER', SUBSTR(LOWER(TRIM(p_username)), 1, 60));
      pkg_errors.raise_error(pkg_errors.c_login_failed);
    END IF;
    IF l_user.status <> 'ACTIVE' THEN
      pkg_audit.log_action('LOGIN_REFUSED', 'SYSTEM_USER', l_user.username, NULL, 'status=' || l_user.status);
      pkg_errors.raise_error(pkg_errors.c_inactive_user);
    END IF;

    g_user_id     := l_user.user_id;
    g_username    := l_user.username;
    g_role        := l_user.role;
    g_district_id := l_user.district_id;
    DBMS_SESSION.SET_IDENTIFIER(g_username);     -- visible to the DBA in V$SESSION
    pkg_audit.log_action('LOGIN', 'SYSTEM_USER', g_username, NULL, 'role=' || g_role);
  END login;

  PROCEDURE logout IS
  BEGIN
    IF g_username IS NOT NULL THEN
      pkg_audit.log_action('LOGOUT', 'SYSTEM_USER', g_username);
    END IF;
    clear_session;
  END logout;

  PROCEDURE start_system_session ACCESSIBLE BY (PACKAGE pkg_pipeline) IS
    l_user system_user%ROWTYPE;
  BEGIN
    BEGIN
      SELECT * INTO l_user FROM system_user WHERE username = c_service_user;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_errors.raise_error(pkg_errors.c_login_failed, 'service account uhis_scheduler missing: run setup_auto_load.sql');
    END;
    IF l_user.status <> 'ACTIVE' THEN
      pkg_errors.raise_error(pkg_errors.c_inactive_user, 'uhis_scheduler is INACTIVE: automation is switched off');
    END IF;
    g_user_id     := l_user.user_id;
    g_username    := l_user.username;
    g_role        := l_user.role;
    g_district_id := l_user.district_id;
    DBMS_SESSION.SET_IDENTIFIER(g_username);
    pkg_audit.log_action('LOGIN', 'SYSTEM_USER', g_username, NULL, 'role=' || g_role || ', scheduler job (no password)');
  END start_system_session;

  FUNCTION current_username    RETURN VARCHAR2 IS BEGIN RETURN g_username;    END;
  FUNCTION current_user_id     RETURN NUMBER   IS BEGIN RETURN g_user_id;     END;
  FUNCTION current_role        RETURN VARCHAR2 IS BEGIN RETURN g_role;        END;
  FUNCTION current_district_id RETURN NUMBER   IS BEGIN RETURN g_district_id; END;

  ---------------------------------------------------------------- checks
  -- Name of the procedure that called require_role / require_district (for the audit).
  FUNCTION caller_name RETURN VARCHAR2 IS
  BEGIN
    -- depth 1 = caller_name, 2 = require_role, 3 = the procedure being protected
    IF UTL_CALL_STACK.DYNAMIC_DEPTH >= 3 THEN
      RETURN UTL_CALL_STACK.CONCATENATE_SUBPROGRAM(UTL_CALL_STACK.SUBPROGRAM(3));
    END IF;
    RETURN 'anonymous block';
  END caller_name;

  PROCEDURE require_role (p_roles VARCHAR2) IS
    l_status system_user.status%TYPE;
    l_role   system_user.role%TYPE;
  BEGIN
    IF g_username IS NULL THEN
      pkg_errors.raise_error(pkg_errors.c_not_logged_in);
    END IF;

    -- read status and role again: a deactivation or role change counts at once
    SELECT status, role INTO l_status, l_role FROM system_user WHERE user_id = g_user_id;
    IF l_status <> 'ACTIVE' THEN
      pkg_audit.log_action('ACCESS_DENIED', NULL, caller_name, NULL, 'account inactive');
      clear_session;
      pkg_errors.raise_error(pkg_errors.c_inactive_user);
    END IF;
    g_role := l_role;

    IF INSTR(',' || REPLACE(UPPER(p_roles), ' ') || ',', ',' || l_role || ',') = 0 THEN
      pkg_audit.log_action('ACCESS_DENIED', NULL, caller_name, NULL,
                           'role ' || l_role || ', needs ' || UPPER(p_roles));
      pkg_errors.raise_error(pkg_errors.c_not_authorised, 'needs ' || UPPER(p_roles));
    END IF;
  END require_role;

  PROCEDURE require_district (p_district_id NUMBER) IS
  BEGIN
    IF g_username IS NULL THEN
      pkg_errors.raise_error(pkg_errors.c_not_logged_in);
    END IF;
    IF g_role = 'DISTRICT_OFFICER' AND NOT (p_district_id = g_district_id) THEN
      pkg_audit.log_action('ACCESS_DENIED', 'LOCATION', caller_name, NULL,
                           'own district ' || g_district_id || ', asked ' || NVL(TO_CHAR(p_district_id), 'all'));
      pkg_errors.raise_error(pkg_errors.c_wrong_district);
    END IF;
  END require_district;

  ---------------------------------------------------------------- administration
  PROCEDURE create_user (p_username VARCHAR2, p_password VARCHAR2, p_full_name VARCHAR2,
                         p_role VARCHAR2, p_district_code NUMBER DEFAULT NULL) IS
  BEGIN
    require_role('ADMIN');
    insert_user(p_username, p_password, p_full_name, p_role, p_district_code);
  END create_user;

  PROCEDURE set_status (p_username VARCHAR2, p_status VARCHAR2) IS
    l_old system_user.status%TYPE;
  BEGIN
    require_role('ADMIN');
    IF LOWER(TRIM(p_username)) = g_username THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'an administrator cannot change their own status');
    END IF;
    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'status must be ACTIVE or INACTIVE');
    END IF;
    BEGIN
      SELECT status INTO l_old FROM system_user WHERE username = LOWER(TRIM(p_username)) FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'unknown user ' || p_username);
    END;
    UPDATE system_user SET status = UPPER(p_status) WHERE username = LOWER(TRIM(p_username));
    pkg_audit.log_action('USER_STATUS', 'SYSTEM_USER', LOWER(TRIM(p_username)), l_old, UPPER(p_status));
    COMMIT;
  END set_status;

  PROCEDURE reset_password (p_username VARCHAR2, p_new_password VARCHAR2) IS
    l_user system_user.username%TYPE := LOWER(TRIM(p_username));
    l_hash system_user.password_hash%TYPE;
  BEGIN
    require_role('ADMIN');
    -- an administrator changes their own password with change_password (old password needed)
    IF l_user = g_username THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'use change_password for your own account');
    END IF;
    IF l_user = c_service_user THEN          -- knowing its password would allow logging in as it
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'the scheduler account has no usable password: deactivate it to stop the automation');
    END IF;
    check_strength(p_new_password);
    l_hash := new_hash(p_new_password);              -- hash first (PLS-00231)
    UPDATE system_user SET password_hash = l_hash WHERE username = l_user;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'unknown user ' || p_username);
    END IF;
    pkg_audit.log_action('PASSWORD_RESET', 'SYSTEM_USER', l_user, NULL, 'by ' || g_username);  -- never the password
    COMMIT;
  END reset_password;

  PROCEDURE delete_user (p_username VARCHAR2) IS
    l_user system_user.username%TYPE := LOWER(TRIM(p_username));
    -- a named exception for Oracle's "child record found": a foreign key points to this user
    e_has_records EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_has_records, -2292);
  BEGIN
    require_role('ADMIN');
    IF l_user = c_service_user THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'the scheduler account is needed by the automatic load: deactivate it instead');
    END IF;
    IF l_user = g_username THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'an administrator cannot delete their own account');
    END IF;
    DELETE FROM system_user WHERE username = l_user;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_user_data, 'unknown user ' || p_username);
    END IF;
    pkg_audit.log_action('USER_DELETE', 'SYSTEM_USER', l_user, NULL, 'by ' || g_username);
    COMMIT;
  EXCEPTION
    WHEN e_has_records THEN
      ROLLBACK;
      pkg_errors.raise_error(pkg_errors.c_bad_user_data,
        l_user || ' has records in UHIS (scenarios, approvals...): deactivate the account instead');
  END delete_user;

  PROCEDURE change_password (p_old_password VARCHAR2, p_new_password VARCHAR2) IS
    l_stored system_user.password_hash%TYPE;
  BEGIN
    IF g_username IS NULL THEN
      pkg_errors.raise_error(pkg_errors.c_not_logged_in);
    END IF;
    SELECT password_hash INTO l_stored FROM system_user WHERE user_id = g_user_id;
    IF NOT password_matches(p_old_password, l_stored) THEN
      pkg_audit.log_action('PASSWORD_REFUSED', 'SYSTEM_USER', g_username);
      pkg_errors.raise_error(pkg_errors.c_login_failed, 'old password is wrong');
    END IF;
    check_strength(p_new_password);
    l_stored := new_hash(p_new_password);           -- hash first (PLS-00231)
    UPDATE system_user SET password_hash = l_stored WHERE user_id = g_user_id;
    pkg_audit.log_action('PASSWORD_CHANGED', 'SYSTEM_USER', g_username);   -- never the password itself
    COMMIT;
  END change_password;

END pkg_security;
/
SHOW ERRORS PACKAGE BODY pkg_security
