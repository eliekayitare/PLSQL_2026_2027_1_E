-- ===========================================
-- PACKAGE : pkg_security
-- Phase   : 4 - who may do what
-- Rules   : S1 (user exists), S2 / R1 (account active), S3 / R6 (role allowed)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON

-- audit_log must also accept refused decisions
ALTER TABLE audit_log DROP CONSTRAINT ck_audit_action;
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_action
    CHECK (action IN ('INSERT', 'UPDATE', 'DELETE', 'DENIED'));

CREATE OR REPLACE PACKAGE pkg_security AS
    -- returns the user_id when allowed, otherwise raises a clear error
    FUNCTION  check_access(p_username IN VARCHAR2, p_action IN VARCHAR2)
              RETURN app_users.user_id%TYPE;
    -- the application user doing the current action (used by the audit triggers)
    FUNCTION  get_current_user RETURN VARCHAR2;
    
        -- forgets the application user once an action is finished
    PROCEDURE clear_current_user;
    
    -- writes a decision to AUDIT_LOG even if the action is rolled back
    PROCEDURE log_decision(p_table  IN VARCHAR2,
                           p_action IN VARCHAR2,
                           p_record IN VARCHAR2,
                           p_detail IN VARCHAR2);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
    -- private: set by check_access, read by the audit triggers
    g_current_user app_users.username%TYPE;

    FUNCTION get_current_user RETURN VARCHAR2 IS
    BEGIN
        RETURN NVL(g_current_user, USER);
    END get_current_user;
    
    PROCEDURE clear_current_user IS
    BEGIN
        g_current_user := NULL;
    END clear_current_user;

    PROCEDURE log_decision(p_table  IN VARCHAR2,
                           p_action IN VARCHAR2,
                           p_record IN VARCHAR2,
                           p_detail IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO audit_log (table_name, action, record_id, new_value, changed_by)
        VALUES (p_table, p_action, p_record, SUBSTR(p_detail, 1, 4000), get_current_user);
        COMMIT;
    END log_decision;

    FUNCTION check_access(p_username IN VARCHAR2, p_action IN VARCHAR2)
             RETURN app_users.user_id%TYPE IS
        v_name    app_users.username%TYPE := LOWER(TRIM(p_username));
        v_action  VARCHAR2(30)            := UPPER(TRIM(p_action));
        v_user    app_users%ROWTYPE;
        v_role    roles.role_name%TYPE;
        v_allowed PLS_INTEGER;
    BEGIN
        -- S1: the user must exist
        BEGIN
            SELECT * INTO v_user FROM app_users WHERE username = v_name;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                g_current_user := NULL;
                log_decision('APP_USERS', 'DENIED', v_name, v_action || ' refused: user not found');
                pkg_errors.raise_error(pkg_errors.c_err_user_not_found, 'username ' || v_name);
        END;

        g_current_user := v_user.username;

        SELECT role_name INTO v_role FROM roles WHERE role_id = v_user.role_id;

        -- S2 / R1: an inactive account cannot do any action
        IF v_user.is_active <> 'Y' THEN
            log_decision('APP_USERS', 'DENIED', v_user.user_id,
                         v_action || ' refused: account ' || v_name || ' is inactive');
            pkg_errors.raise_error(pkg_errors.c_err_user_inactive,
                                   v_name || ' cannot ' || v_action);
        END IF;

        -- S3 / R6: the role must have this action in ROLE_PERMISSIONS
        SELECT COUNT(*) INTO v_allowed
        FROM   role_permissions
        WHERE  role_id     = v_user.role_id
        AND    action_code = v_action;

        IF v_allowed = 0 THEN
            log_decision('APP_USERS', 'DENIED', v_user.user_id,
                         v_action || ' refused: role ' || v_role || ' is not allowed');
            pkg_errors.raise_error(pkg_errors.c_err_not_allowed,
                                   v_role || ' ' || v_name || ' cannot ' || v_action);
        END IF;

        RETURN v_user.user_id;
    END check_access;
END pkg_security;
/

-- Package test
DECLARE
    PROCEDURE expect(p_test IN VARCHAR2, p_user IN VARCHAR2,
                     p_action IN VARCHAR2, p_code IN PLS_INTEGER) IS
        v_id app_users.user_id%TYPE;
    BEGIN
        v_id := pkg_security.check_access(p_user, p_action);
        IF p_code IS NULL THEN
            DBMS_OUTPUT.PUT_LINE(p_test || ' PASS: ' || p_user || ' may ' || p_action ||
                                 ' (user_id ' || v_id || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE(p_test || ' FAIL: no error raised');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = p_code THEN
                DBMS_OUTPUT.PUT_LINE(p_test || ' PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(p_test || ' FAIL: ' || SQLERRM);
            END IF;
    END expect;
BEGIN
    expect('Test 1', 'rider_jean',  'RENT_BIKE',       NULL);
    expect('Test 2', 'mgr_nicolas', 'CHANGE_CAPACITY', NULL);
    expect('Test 3', 'rider_jean',  'CHANGE_CAPACITY', pkg_errors.c_err_not_allowed);
    expect('Test 4', 'tech_aline',  'RENT_BIKE',       pkg_errors.c_err_not_allowed);
    expect('Test 5', 'rider_old',   'RENT_BIKE',       pkg_errors.c_err_user_inactive);
    expect('Test 6', 'tech_eric',   'MARK_BROKEN',     pkg_errors.c_err_user_inactive);
    expect('Test 7', 'ghost',       'RENT_BIKE',       pkg_errors.c_err_user_not_found);
END;
/

-- the refused decisions were recorded
SELECT audit_id, record_id, new_value, changed_by,
       TO_CHAR(changed_at, 'HH24:MI:SS') AS at_time
FROM   audit_log
WHERE  action = 'DENIED'
ORDER  BY audit_id;