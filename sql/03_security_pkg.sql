SET DEFINE OFF
-- =====================================================================
-- File    : 03_security_pkg.sql
-- Purpose : Users, roles and access control.  EVERY action in the system
--           (from SQL Developer or any other client) first calls
--           agri_security_pkg.verify_access(user_id, action_code).
--
-- Error codes used in the whole project
--   -20001 user not found            -20002 account inactive
--   -20003 action not allowed (role) -20004 invalid role / status value
--   -20005 invalid input              -20006 cannot change own account
--   -20007 last active administrator
--   -20010..-20029 business rules (agri_ops_pkg / triggers)
--   -20030..-20039 ETL              -20040..-20049 analytics / forecast
--   -20050..-20059 AI assistant
-- =====================================================================
CREATE OR REPLACE PACKAGE agri_security_pkg AS

    -- custom exceptions (callers can catch them by name)
    e_user_not_found   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_user_not_found,   -20001);
    e_inactive_user    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_inactive_user,    -20002);
    e_not_authorized   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_authorized,   -20003);
    e_invalid_role     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_role,     -20004);
    e_invalid_input    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_input,    -20005);

    -- user id of the person currently acting (read by the audit triggers)
    FUNCTION current_user_id RETURN NUMBER;

    -- raises -20001 / -20002 / -20003 when the user may not perform p_action
    PROCEDURE verify_access(p_user_id IN NUMBER, p_action IN VARCHAR2);

    -- raises -20001 / -20002 when the user does not exist or is INACTIVE
    PROCEDURE verify_active(p_user_id IN NUMBER);

    -- 'Y' / 'N' without raising (used to build the menu)
    FUNCTION has_permission(p_user_id IN NUMBER, p_action IN VARCHAR2) RETURN VARCHAR2;

    FUNCTION get_role(p_user_id IN NUMBER) RETURN VARCHAR2;

    -- writes to AUDIT_LOG in its own transaction (survives a rollback)
    PROCEDURE log_event(p_user_id IN NUMBER, p_table IN VARCHAR2, p_record_id IN NUMBER,
                        p_action IN VARCHAR2, p_details IN VARCHAR2);

    -- ADMIN actions
    PROCEDURE create_user(p_admin_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                          p_role_code IN VARCHAR2, p_new_user_id OUT NUMBER);
    PROCEDURE set_account_status(p_admin_id IN NUMBER, p_target_user_id IN NUMBER, p_new_status IN VARCHAR2);
    PROCEDURE change_role(p_admin_id IN NUMBER, p_target_user_id IN NUMBER, p_new_role IN VARCHAR2);
    PROCEDURE grant_permission(p_admin_id IN NUMBER, p_role_code IN VARCHAR2, p_action IN VARCHAR2);
    PROCEDURE revoke_permission(p_admin_id IN NUMBER, p_role_code IN VARCHAR2, p_action IN VARCHAR2);
END agri_security_pkg;
/

CREATE OR REPLACE PACKAGE BODY agri_security_pkg AS

    g_current_user_id NUMBER;

    FUNCTION current_user_id RETURN NUMBER IS
    BEGIN
        RETURN g_current_user_id;
    END current_user_id;

    PROCEDURE log_event(p_user_id IN NUMBER, p_table IN VARCHAR2, p_record_id IN NUMBER,
                        p_action IN VARCHAR2, p_details IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        v_uid NUMBER;
    BEGIN
        -- only keep the FK if the user really exists
        SELECT MAX(user_id) INTO v_uid FROM system_users WHERE user_id = p_user_id;
        INSERT INTO audit_log (table_name, record_id, action_type, new_values, performed_by)
        VALUES (p_table, p_record_id, SUBSTR(p_action, 1, 30), SUBSTR(p_details, 1, 1000), v_uid);
        COMMIT;
    END log_event;

    PROCEDURE verify_access(p_user_id IN NUMBER, p_action IN VARCHAR2) IS
        v_user   system_users%ROWTYPE;
        v_cnt    NUMBER;
    BEGIN
        IF p_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access denied: no user id was given.');
        END IF;

        BEGIN
            SELECT * INTO v_user FROM system_users WHERE user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                log_event(NULL, 'SYSTEM_USERS', p_user_id, 'DENIED_UNKNOWN_USER',
                          'Unknown user id ' || p_user_id || ' tried ' || p_action);
                RAISE_APPLICATION_ERROR(-20001, 'Access denied: user id ' || p_user_id || ' does not exist.');
        END;

        IF v_user.account_status <> 'ACTIVE' THEN
            log_event(p_user_id, 'SYSTEM_USERS', p_user_id, 'DENIED_INACTIVE',
                      v_user.username || ' (inactive) tried ' || p_action);
            RAISE_APPLICATION_ERROR(-20002, 'Access denied: the account "' || v_user.username ||
                                    '" is INACTIVE and cannot perform any action.');
        END IF;

        SELECT COUNT(*) INTO v_cnt
          FROM role_permissions
         WHERE role_code = v_user.role_code
           AND action_code = UPPER(p_action);

        IF v_cnt = 0 THEN
            log_event(p_user_id, 'SYSTEM_USERS', p_user_id, 'DENIED_ROLE',
                      v_user.username || ' (' || v_user.role_code || ') tried ' || p_action);
            RAISE_APPLICATION_ERROR(-20003, 'Access denied: role ' || v_user.role_code ||
                                    ' is not allowed to perform ' || UPPER(p_action) || '.');
        END IF;

        g_current_user_id := p_user_id;   -- remembered for the audit triggers
    END verify_access;

    PROCEDURE verify_active(p_user_id IN NUMBER) IS
        v_status system_users.account_status%TYPE;
        v_name   system_users.username%TYPE;
    BEGIN
        SELECT account_status, username INTO v_status, v_name FROM system_users WHERE user_id = p_user_id;
        IF v_status <> 'ACTIVE' THEN
            log_event(p_user_id, 'SYSTEM_USERS', p_user_id, 'DENIED_INACTIVE', v_name || ' (inactive) opened the menu');
            RAISE_APPLICATION_ERROR(-20002, 'Access denied: the account "' || v_name || '" is INACTIVE and cannot perform any action.');
        END IF;
        g_current_user_id := p_user_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access denied: user id ' || p_user_id || ' does not exist.');
    END verify_active;

    FUNCTION has_permission(p_user_id IN NUMBER, p_action IN VARCHAR2) RETURN VARCHAR2 IS
        v_cnt NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_cnt
          FROM system_users u
          JOIN role_permissions rp ON rp.role_code = u.role_code
         WHERE u.user_id = p_user_id
           AND u.account_status = 'ACTIVE'
           AND rp.action_code = UPPER(p_action);
        RETURN CASE WHEN v_cnt > 0 THEN 'Y' ELSE 'N' END;
    END has_permission;

    FUNCTION get_role(p_user_id IN NUMBER) RETURN VARCHAR2 IS
        v_role system_users.role_code%TYPE;
    BEGIN
        SELECT role_code INTO v_role FROM system_users WHERE user_id = p_user_id;
        RETURN v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END get_role;

    PROCEDURE check_role_exists(p_role IN VARCHAR2) IS
        v_cnt NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_cnt FROM roles WHERE role_code = UPPER(p_role);
        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Invalid role "' || p_role || '". Valid roles are in table ROLES.');
        END IF;
    END check_role_exists;

    PROCEDURE create_user(p_admin_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2,
                          p_role_code IN VARCHAR2, p_new_user_id OUT NUMBER) IS
    BEGIN
        verify_access(p_admin_id, 'MANAGE_USERS');
        check_role_exists(p_role_code);

        IF NOT REGEXP_LIKE(TRIM(p_username), '^[A-Za-z][A-Za-z0-9_]{2,49}$') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Invalid username "' || p_username ||
                '": use 3-50 letters, digits or _ and start with a letter.');
        END IF;
        IF TRIM(p_full_name) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20005, 'Full name is required.');
        END IF;

        INSERT INTO system_users (username, full_name, role_code)
        VALUES (LOWER(TRIM(p_username)), TRIM(p_full_name), UPPER(p_role_code))
        RETURNING user_id INTO p_new_user_id;
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20005, 'Username "' || LOWER(TRIM(p_username)) || '" already exists.');
    END create_user;

    PROCEDURE set_account_status(p_admin_id IN NUMBER, p_target_user_id IN NUMBER, p_new_status IN VARCHAR2) IS
    BEGIN
        verify_access(p_admin_id, 'MANAGE_USERS');
        IF UPPER(p_new_status) NOT IN ('ACTIVE','INACTIVE') THEN
            RAISE_APPLICATION_ERROR(-20004, 'Invalid status "' || p_new_status || '". Use ACTIVE or INACTIVE.');
        END IF;
        IF p_target_user_id = p_admin_id THEN
            RAISE_APPLICATION_ERROR(-20006, 'You cannot change the status of your own account.');
        END IF;

        UPDATE system_users SET account_status = UPPER(p_new_status) WHERE user_id = p_target_user_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20001, 'User id ' || p_target_user_id || ' does not exist.');
        END IF;
        COMMIT;
    END set_account_status;

    PROCEDURE change_role(p_admin_id IN NUMBER, p_target_user_id IN NUMBER, p_new_role IN VARCHAR2) IS
    BEGIN
        verify_access(p_admin_id, 'MANAGE_USERS');
        check_role_exists(p_new_role);
        IF p_target_user_id = p_admin_id THEN
            RAISE_APPLICATION_ERROR(-20006, 'You cannot change your own role.');
        END IF;
        UPDATE system_users SET role_code = UPPER(p_new_role) WHERE user_id = p_target_user_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20001, 'User id ' || p_target_user_id || ' does not exist.');
        END IF;
        COMMIT;
    END change_role;

    PROCEDURE grant_permission(p_admin_id IN NUMBER, p_role_code IN VARCHAR2, p_action IN VARCHAR2) IS
    BEGIN
        verify_access(p_admin_id, 'MANAGE_USERS');
        check_role_exists(p_role_code);
        INSERT INTO role_permissions (role_code, action_code) VALUES (UPPER(p_role_code), UPPER(p_action));
        log_event(p_admin_id, 'ROLE_PERMISSIONS', NULL, 'GRANT_PERMISSION', UPPER(p_role_code) || ' += ' || UPPER(p_action));
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20005, UPPER(p_role_code) || ' already has permission ' || UPPER(p_action) || '.');
    END grant_permission;

    PROCEDURE revoke_permission(p_admin_id IN NUMBER, p_role_code IN VARCHAR2, p_action IN VARCHAR2) IS
    BEGIN
        verify_access(p_admin_id, 'MANAGE_USERS');
        DELETE FROM role_permissions WHERE role_code = UPPER(p_role_code) AND action_code = UPPER(p_action);
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20005, UPPER(p_role_code) || ' does not have permission ' || UPPER(p_action) || '.');
        END IF;
        log_event(p_admin_id, 'ROLE_PERMISSIONS', NULL, 'REVOKE_PERMISSION', UPPER(p_role_code) || ' -= ' || UPPER(p_action));
        COMMIT;
    END revoke_permission;

END agri_security_pkg;
/
SHOW ERRORS
PROMPT === 03_security_pkg.sql completed ===
