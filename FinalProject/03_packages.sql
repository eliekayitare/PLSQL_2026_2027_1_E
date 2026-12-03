-- ==========================================
-- FILE: 03_packages.sql
-- Purpose: Business Rules, Roles, and Access Control
-- ==========================================

CREATE OR REPLACE PACKAGE tariff_mgmt_pkg IS
    -- Error codes (Business Rules)
    c_err_inactive_user   CONSTANT PLS_INTEGER := -20001;
    c_err_unauthorized    CONSTANT PLS_INTEGER := -20002;
    c_err_high_tariff     CONSTANT PLS_INTEGER := -20003;

    -- Procedures
    PROCEDURE check_user_access(p_user_id IN NUMBER, p_required_role IN VARCHAR2);
    PROCEDURE create_alert(p_tariff_id IN NUMBER, p_message IN VARCHAR2);
    PROCEDURE log_action(p_action IN VARCHAR2, p_user IN VARCHAR2, p_details IN VARCHAR2);
    
    -- Functions
    FUNCTION get_user_role(p_user_id IN NUMBER) RETURN VARCHAR2;
    FUNCTION is_user_active(p_user_id IN NUMBER) RETURN BOOLEAN;
END tariff_mgmt_pkg;
/

CREATE OR REPLACE PACKAGE BODY tariff_mgmt_pkg IS

    -- 1. Check if user is active and has the right role
    PROCEDURE check_user_access(p_user_id IN NUMBER, p_required_role IN VARCHAR2) IS
        v_role VARCHAR2(20);
        v_active CHAR(1);
    BEGIN
        SELECT role, is_active INTO v_role, v_active 
        FROM users WHERE user_id = p_user_id;

        IF v_active = 'N' THEN
            RAISE_APPLICATION_ERROR(c_err_inactive_user, 'User account is inactive.');
        END IF;

        -- Admin can do everything, Analyst can do everything except manage users
        IF p_required_role = 'Admin' AND v_role <> 'Admin' THEN
            RAISE_APPLICATION_ERROR(c_err_unauthorized, 'Only Admins can perform this action.');
        ELSIF p_required_role = 'Analyst' AND v_role NOT IN ('Admin', 'Analyst') THEN
            RAISE_APPLICATION_ERROR(c_err_unauthorized, 'Only Analysts and Admins can perform this action.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(c_err_inactive_user, 'User ID does not exist.');
    END check_user_access;

    -- 2. Get user role
    FUNCTION get_user_role(p_user_id IN NUMBER) RETURN VARCHAR2 IS
        v_role VARCHAR2(20);
    BEGIN
        SELECT role INTO v_role FROM users WHERE user_id = p_user_id;
        RETURN v_role;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'Unknown';
    END get_user_role;

    -- 3. Check if user is active
    FUNCTION is_user_active(p_user_id IN NUMBER) RETURN BOOLEAN IS
        v_active CHAR(1);
    BEGIN
        SELECT is_active INTO v_active FROM users WHERE user_id = p_user_id;
        RETURN (v_active = 'Y');
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN FALSE;
    END is_user_active;

    -- 4. Create an alert
    PROCEDURE create_alert(p_tariff_id IN NUMBER, p_message IN VARCHAR2) IS
    BEGIN
        INSERT INTO alerts (alert_id, tariff_id, alert_message)
        VALUES (seq_alert.NEXTVAL, p_tariff_id, p_message);
    END create_alert;

    -- 5. Log an action
    PROCEDURE log_action(p_action IN VARCHAR2, p_user IN VARCHAR2, p_details IN VARCHAR2) IS
    BEGIN
        INSERT INTO history_log (log_id, action_type, performed_by, action_details)
        VALUES (seq_log.NEXTVAL, p_action, p_user, p_details);
    END log_action;

END tariff_mgmt_pkg;
/
SHOW ERRORS