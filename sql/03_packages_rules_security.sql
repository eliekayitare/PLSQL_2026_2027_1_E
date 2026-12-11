SET DEFINE OFF;
-- ============================================================================
-- INSY 8311 Final Project: Refugee Displacement Tracker
-- File: 03_packages_rules_security.sql
-- Purpose:
--   1. pkg_rules    : Centralized business rule thresholds & custom exceptions
--                     (easy to modify live in Step 14 of the final demo!)
--   2. pkg_security : Role-based access control, active-account check,
--                     assigned-country scope check, and app-user tracking.
-- ============================================================================

-- ============================================================================
-- PACKAGE 1: pkg_rules (Spec only — constants & named exceptions)
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_rules AS
    -- Rule thresholds (edit any constant here and recompile for live rule changes)
    c_min_count             CONSTANT NUMBER := 0;      -- Rule R1: counts must be >= 0
    c_min_year              CONSTANT NUMBER := 1951;   -- Rule R2: valid UNHCR year range
    c_max_year              CONSTANT NUMBER := 2030;
    c_alert_pct_threshold   CONSTANT NUMBER := 25;     -- Rule R5: YoY surge alert > 25%
    c_alert_abs_threshold   CONSTANT NUMBER := 1000;   -- Rule R5: AND >= 1,000 refugees
    c_pred_breach_pct       CONSTANT NUMBER := 20;     -- Rule R6: > 20% above 2026 forecast
    c_approval_jump_pct     CONSTANT NUMBER := 50;     -- Rule R7: > 50% jump requires admin approval

    -- Custom application exceptions (-20001 to -20015)
    e_user_not_found        EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_not_found,      -20001);

    e_account_inactive      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_account_inactive,    -20002);

    e_permission_denied     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_permission_denied,   -20003);

    e_country_scope_denied  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_country_scope_denied,-20004);

    e_negative_count        EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_negative_count,      -20005);

    e_required_field_null   EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_required_field_null, -20006);

    e_invalid_year          EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_year,        -20007);

    e_approval_required     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_approval_required,   -20008);

    e_record_not_found      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_record_not_found,    -20009);

    e_invalid_status        EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_status,      -20010);
END pkg_rules;
/

-- ============================================================================
-- PACKAGE 2: pkg_security (Access control + current app-user session state)
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_security AS
    -- Set / get current application username (used by audit triggers so AUDIT_LOG
    -- records 'officer_kigali' or 'admin_kelly' instead of only the Oracle DB user)
    PROCEDURE set_app_user(p_username IN VARCHAR2);
    FUNCTION  get_app_user RETURN VARCHAR2;

    -- Central access check called by EVERY user-facing procedure in PL/SQL
    PROCEDURE check_access(
        p_user_id        IN NUMBER,
        p_action_code    IN VARCHAR2,
        p_target_country IN VARCHAR2 DEFAULT NULL
    );

    -- Helper function returning a user's role name
    FUNCTION get_user_role(p_user_id IN NUMBER) RETURN VARCHAR2;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
    g_current_app_user VARCHAR2(50) := USER;

    PROCEDURE set_app_user(p_username IN VARCHAR2) IS
    BEGIN
        g_current_app_user := NVL(TRIM(p_username), USER);
    END set_app_user;

    FUNCTION get_app_user RETURN VARCHAR2 IS
    BEGIN
        RETURN NVL(g_current_app_user, USER);
    END get_app_user;

    FUNCTION get_user_role(p_user_id IN NUMBER) RETURN VARCHAR2 IS
        v_role_name roles.role_name%TYPE;
    BEGIN
        SELECT r.role_name
          INTO v_role_name
          FROM app_users u
          JOIN roles r ON r.role_id = u.role_id
         WHERE u.user_id = p_user_id;
        RETURN v_role_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'User ID ' || p_user_id || ' does not exist (Rule R3).');
    END get_user_role;

    PROCEDURE check_access(
        p_user_id        IN NUMBER,
        p_action_code    IN VARCHAR2,
        p_target_country IN VARCHAR2 DEFAULT NULL
    ) IS
        v_username         app_users.username%TYPE;
        v_status           app_users.status%TYPE;
        v_role_id          app_users.role_id%TYPE;
        v_role_name        roles.role_name%TYPE;
        v_assigned_country app_users.assigned_country_code%TYPE;
        v_perm_cnt         NUMBER;
    BEGIN
        -- 1. Verify user exists
        BEGIN
            SELECT u.username, u.status, u.role_id, r.role_name, u.assigned_country_code
              INTO v_username, v_status, v_role_id, v_role_name, v_assigned_country
              FROM app_users u
              JOIN roles r ON r.role_id = u.role_id
             WHERE u.user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20001, 'User ID ' || p_user_id || ' does not exist.');
        END;

        -- 2. Rule R3: Inactive accounts cannot perform any action
        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Account "' || v_username || '" is INACTIVE. Contact the administrator (Rule R3).'
            );
        END IF;

        -- 3. Verify role has permission for the requested action
        SELECT COUNT(*)
          INTO v_perm_cnt
          FROM role_permissions
         WHERE role_id = v_role_id
           AND action_code = UPPER(p_action_code);

        IF v_perm_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Role ' || v_role_name || ' is not permitted to perform ' || UPPER(p_action_code) || ' (Rule R4).'
            );
        END IF;

        -- 4. Rule R4b: Field officers may only modify records for their assigned asylum country
        IF v_role_name = 'FIELD_OFFICER'
           AND p_target_country IS NOT NULL
           AND UPPER(p_action_code) IN ('SUBMIT_RECORD', 'UPDATE_RECORD', 'RESOLVE_ALERT')
        THEN
            IF v_assigned_country IS NULL OR UPPER(p_target_country) <> v_assigned_country THEN
                RAISE_APPLICATION_ERROR(
                    -20004,
                    'Field Officer "' || v_username || '" is assigned to ' || NVL(v_assigned_country, 'NONE')
                    || ' and cannot modify records for ' || UPPER(p_target_country) || ' (Rule R4).'
                );
            END IF;
        END IF;

        -- Record verified application user in session state for audit triggers
        set_app_user(v_username);
    END check_access;
END pkg_security;
/

PROMPT 03_packages_rules_security.sql completed.
