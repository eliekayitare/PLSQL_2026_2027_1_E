-- Hehe n'ubusinzi Rwanda: web session extensions to PKG_RW_SECURITY.
-- Execute as HEHE_RW in XEPDB1 after 18a_rw_web_sessions.sql.
-- Existing public procedures and password verification are preserved.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'HEHE_RW'
       OR UPPER(SYS_CONTEXT('USERENV', 'SERVICE_NAME')) NOT LIKE 'XEPDB1%' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW in XEPDB1.');
    END IF;
END;
/

CREATE OR REPLACE PACKAGE pkg_rw_security AS
    PROCEDURE create_first_admin(p_username VARCHAR2, p_password VARCHAR2, p_name VARCHAR2);
    PROCEDURE create_user(p_username VARCHAR2, p_password VARCHAR2,
        p_name VARCHAR2, p_role VARCHAR2, p_district NUMBER DEFAULT NULL);
    PROCEDURE login(p_username VARCHAR2, p_password VARCHAR2);
    PROCEDURE logout;
    PROCEDURE reset_password(p_username VARCHAR2, p_password VARCHAR2);
    FUNCTION current_user_id RETURN NUMBER;
    PROCEDURE check_role(p_role VARCHAR2);
    PROCEDURE check_district(p_district NUMBER);
    PROCEDURE login_session(p_username VARCHAR2, p_password VARCHAR2,
        p_token OUT VARCHAR2, p_expires_at OUT TIMESTAMP WITH TIME ZONE);
    PROCEDURE authenticate_session(p_token VARCHAR2);
    PROCEDURE logout_session(p_token VARCHAR2);
END pkg_rw_security;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_rw_security AS
    g_user_id NUMBER;
    c_session_hours CONSTANT PLS_INTEGER := 8;

    FUNCTION hash_password(p_password VARCHAR2, p_salt RAW) RETURN RAW IS
        v_key RAW(32767); v_u RAW(32); v_hash RAW(32);
    BEGIN
        v_key := UTL_I18N.STRING_TO_RAW(p_password, 'AL32UTF8');
        v_u := DBMS_CRYPTO.MAC(UTL_RAW.CONCAT(p_salt, HEXTORAW('00000001')), DBMS_CRYPTO.HMAC_SH256, v_key);
        v_hash := v_u;
        FOR i IN 2 .. 600000 LOOP
            v_u := DBMS_CRYPTO.MAC(v_u, DBMS_CRYPTO.HMAC_SH256, v_key);
            v_hash := UTL_RAW.BIT_XOR(v_hash, v_u);
        END LOOP;
        RETURN v_hash;
    END;

    FUNCTION hash_token(p_token VARCHAR2) RETURN RAW IS
    BEGIN
        RETURN DBMS_CRYPTO.HASH(UTL_I18N.STRING_TO_RAW(p_token, 'AL32UTF8'), DBMS_CRYPTO.HASH_SH256);
    END;

    FUNCTION current_user_id RETURN NUMBER IS
        v_status app_users.status%TYPE;
    BEGIN
        IF g_user_id IS NULL THEN RAISE_APPLICATION_ERROR(-20002, 'Please log in first.'); END IF;
        SELECT status INTO v_status FROM app_users WHERE user_id = g_user_id;
        IF v_status <> 'ACTIVE' THEN RAISE_APPLICATION_ERROR(-20003, 'Account is inactive.'); END IF;
        RETURN g_user_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20002, 'Account not found.');
    END;

    PROCEDURE check_role(p_role VARCHAR2) IS
        v_id NUMBER; v_role roles.role_name%TYPE;
    BEGIN
        v_id := current_user_id;
        SELECT r.role_name INTO v_role FROM app_users u JOIN roles r ON r.role_id = u.role_id WHERE u.user_id = v_id;
        IF p_role IS NULL OR v_role <> UPPER(TRIM(p_role)) THEN RAISE_APPLICATION_ERROR(-20004, 'You do not have permission.'); END IF;
    END;

    PROCEDURE check_district(p_district NUMBER) IS
        v_id NUMBER; v_district NUMBER;
    BEGIN
        check_role('OFFICER'); v_id := current_user_id;
        SELECT district_id INTO v_district FROM app_users WHERE user_id = v_id;
        IF p_district IS NULL OR v_district IS NULL OR v_district <> p_district THEN
            RAISE_APPLICATION_ERROR(-20005, 'You can only manage your assigned district.');
        END IF;
    END;

    PROCEDURE insert_user(p_username VARCHAR2, p_password VARCHAR2,
        p_name VARCHAR2, p_role VARCHAR2, p_district NUMBER) IS
        v_role_id NUMBER; v_salt RAW(32); v_password_hash RAW(32); v_count NUMBER;
    BEGIN
        IF TRIM(p_username) IS NULL OR TRIM(p_name) IS NULL THEN RAISE_APPLICATION_ERROR(-20006, 'Username and full name are required.'); END IF;
        IF p_password IS NULL OR LENGTH(p_password) < 12 THEN RAISE_APPLICATION_ERROR(-20007, 'Password must contain at least 12 characters.'); END IF;
        SELECT role_id INTO v_role_id FROM roles WHERE role_name = UPPER(TRIM(p_role));
        IF UPPER(TRIM(p_role)) = 'OFFICER' THEN
            SELECT COUNT(*) INTO v_count FROM districts WHERE district_id = p_district;
            IF v_count = 0 THEN RAISE_APPLICATION_ERROR(-20008, 'Choose a valid district for the officer.'); END IF;
        ELSIF p_district IS NOT NULL THEN RAISE_APPLICATION_ERROR(-20008, 'Only officers have an assigned district.'); END IF;
        v_salt := DBMS_CRYPTO.RANDOMBYTES(32); v_password_hash := hash_password(p_password, v_salt);
        INSERT INTO app_users (username, password_hash, password_salt, full_name, role_id, district_id)
        VALUES (LOWER(TRIM(p_username)), v_password_hash, v_salt, TRIM(p_name), v_role_id, p_district);
    EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20009, 'Invalid role.');
              WHEN DUP_VAL_ON_INDEX THEN RAISE_APPLICATION_ERROR(-20010, 'Username already exists.');
    END;

    PROCEDURE create_first_admin(p_username VARCHAR2, p_password VARCHAR2, p_name VARCHAR2) IS v_count NUMBER;
    BEGIN
        IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'HEHE_RW' THEN RAISE_APPLICATION_ERROR(-20004, 'Only the owner can initialize the administrator.'); END IF;
        LOCK TABLE app_users IN EXCLUSIVE MODE; SELECT COUNT(*) INTO v_count FROM app_users;
        IF v_count <> 0 THEN RAISE_APPLICATION_ERROR(-20011, 'First administrator has already been initialized.'); END IF;
        insert_user(p_username, p_password, p_name, 'ADMIN', NULL);
    END;

    PROCEDURE create_user(p_username VARCHAR2, p_password VARCHAR2, p_name VARCHAR2,
        p_role VARCHAR2, p_district NUMBER DEFAULT NULL) IS
    BEGIN check_role('ADMIN'); insert_user(p_username, p_password, p_name, p_role, p_district); END;

    PROCEDURE login(p_username VARCHAR2, p_password VARCHAR2) IS
        v_id NUMBER; v_hash RAW(32); v_salt RAW(32); v_status app_users.status%TYPE;
    BEGIN
        g_user_id := NULL;
        SELECT user_id, password_hash, password_salt, status INTO v_id, v_hash, v_salt, v_status
        FROM app_users WHERE username = LOWER(TRIM(p_username));
        IF p_password IS NULL OR hash_password(p_password, v_salt) <> v_hash THEN RAISE_APPLICATION_ERROR(-20012, 'Invalid username or password.'); END IF;
        IF v_status <> 'ACTIVE' THEN RAISE_APPLICATION_ERROR(-20003, 'Account is inactive.'); END IF;
        g_user_id := v_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20012, 'Invalid username or password.');
    END;

    PROCEDURE reset_password(p_username VARCHAR2, p_password VARCHAR2) IS
        v_salt RAW(32); v_hash RAW(32); v_target NUMBER; v_actor NUMBER;
    BEGIN
        check_role('ADMIN'); v_actor := current_user_id;
        IF p_password IS NULL OR LENGTH(p_password) < 12 THEN RAISE_APPLICATION_ERROR(-20007, 'Password must contain at least 12 characters.'); END IF;
        SELECT user_id INTO v_target FROM app_users WHERE username = LOWER(TRIM(p_username));
        v_salt := DBMS_CRYPTO.RANDOMBYTES(32); v_hash := hash_password(p_password, v_salt);
        UPDATE app_users SET password_hash = v_hash, password_salt = v_salt WHERE user_id = v_target;
        UPDATE rw_web_sessions SET revoked_at = SYSTIMESTAMP WHERE user_id = v_target AND revoked_at IS NULL;
        INSERT INTO audit_log (user_id, action, table_name, record_id) VALUES (v_actor, 'PASSWORD_RESET', 'APP_USERS', v_target);
    EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20014, 'Account not found.');
    END;

    PROCEDURE login_session(p_username VARCHAR2, p_password VARCHAR2,
        p_token OUT VARCHAR2, p_expires_at OUT TIMESTAMP WITH TIME ZONE) IS
        v_hash RAW(32); v_user_id NUMBER;
    BEGIN
        p_token := NULL; p_expires_at := NULL; login(p_username, p_password); v_user_id := current_user_id;
        p_token := RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(32)); v_hash := hash_token(p_token);
        p_expires_at := SYSTIMESTAMP + NUMTODSINTERVAL(c_session_hours, 'HOUR');
        INSERT INTO rw_web_sessions (token_hash, user_id, expires_at) VALUES (v_hash, v_user_id, p_expires_at);
        COMMIT;
    EXCEPTION WHEN OTHERS THEN g_user_id := NULL; ROLLBACK; p_token := NULL; p_expires_at := NULL; RAISE;
    END;

    PROCEDURE authenticate_session(p_token VARCHAR2) IS
        v_user_id NUMBER; v_expires TIMESTAMP WITH TIME ZONE; v_revoked TIMESTAMP WITH TIME ZONE;
        v_token_hash RAW(32);
    BEGIN
        g_user_id := NULL;
        IF p_token IS NULL OR LENGTH(p_token) <> 64 THEN RAISE_APPLICATION_ERROR(-20002, 'Please log in first.'); END IF;
        v_token_hash := hash_token(p_token);
        SELECT user_id, expires_at, revoked_at INTO v_user_id, v_expires, v_revoked
        FROM rw_web_sessions WHERE token_hash = v_token_hash;
        IF v_revoked IS NOT NULL OR v_expires <= SYSTIMESTAMP THEN RAISE_APPLICATION_ERROR(-20002, 'Please log in first.'); END IF;
        g_user_id := v_user_id; v_user_id := current_user_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN g_user_id := NULL; RAISE_APPLICATION_ERROR(-20002, 'Please log in first.');
              WHEN OTHERS THEN g_user_id := NULL; RAISE;
    END;

    PROCEDURE logout_session(p_token VARCHAR2) IS
        v_token_hash RAW(32);
    BEGIN
        g_user_id := NULL;
        IF p_token IS NOT NULL THEN
            v_token_hash := hash_token(p_token);
            UPDATE rw_web_sessions SET revoked_at = SYSTIMESTAMP
            WHERE token_hash = v_token_hash AND revoked_at IS NULL;
            COMMIT;
        END IF;
    END;

    PROCEDURE logout IS BEGIN g_user_id := NULL; END;
END pkg_rw_security;
/
SHOW ERRORS

DECLARE v_invalid NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_invalid FROM user_objects WHERE object_name = 'PKG_RW_SECURITY' AND status <> 'VALID';
    IF v_invalid > 0 THEN RAISE_APPLICATION_ERROR(-20013, 'Security package compilation failed.'); END IF;
    DBMS_OUTPUT.PUT_LINE('Web security package compiled successfully.');
END;
/
