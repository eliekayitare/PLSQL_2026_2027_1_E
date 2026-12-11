
-- The business rules in ONE place: limits (constants),
-- error messages (custom exceptions) and  checks every
--   R1 only ACTIVE users can act 
--   R2 the role must allow the action 
--   R3 a quantity cannot be negative 
--   R4 required values cannot be empty 
--   R5 one row per farmer, plot and crop 
--   R6 loss cannot be more than the harvest 
--   R7 a plot must have an area above 0 
--   R8 loss above c_alert_loss_pct % of the harvest makes an
--      alert for an officer (trigger trg_loss_alert)

CREATE OR REPLACE PACKAGE pkg_rules AS
    -- Limits
    c_alert_loss_pct  CONSTANT NUMBER      := 5;   -- rule R8
    c_min_password    CONSTANT PLS_INTEGER := 8;

    -- Our own exceptions, each tied to an error number
    e_inactive_user     EXCEPTION;
    e_no_permission     EXCEPTION;
    e_bad_quantity      EXCEPTION;
    e_missing_value     EXCEPTION;
    e_duplicate         EXCEPTION;
    e_loss_above_harvest EXCEPTION;
    e_not_found         EXCEPTION;
    e_bad_area          EXCEPTION;
    e_login_failed      EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_inactive_user,      -20001);
    PRAGMA EXCEPTION_INIT(e_no_permission,      -20002);
    PRAGMA EXCEPTION_INIT(e_bad_quantity,       -20003);
    PRAGMA EXCEPTION_INIT(e_missing_value,      -20004);
    PRAGMA EXCEPTION_INIT(e_duplicate,          -20005);
    PRAGMA EXCEPTION_INIT(e_loss_above_harvest, -20006);
    PRAGMA EXCEPTION_INIT(e_not_found,          -20007);
    PRAGMA EXCEPTION_INIT(e_bad_area,           -20008);
    PRAGMA EXCEPTION_INIT(e_login_failed,       -20009);

    -- The user's role name ('FARMER' ...)
    FUNCTION role_of(p_user_id IN NUMBER) RETURN VARCHAR2;

    -- R1 + R2: stop if the user is inactive or may not do this
    PROCEDURE check_access(p_user_id IN NUMBER, p_action IN VARCHAR2);

    -- R3: stop if a quantity is negative (empty is allowed)
    PROCEDURE check_quantity(p_value IN NUMBER, p_name IN VARCHAR2);

    -- R4: stop if a required value is empty
    PROCEDURE check_required(p_value IN VARCHAR2, p_name IN VARCHAR2);
END pkg_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_rules AS

    FUNCTION role_of(p_user_id IN NUMBER) RETURN VARCHAR2 IS
        v_role VARCHAR2(20);
    BEGIN
        SELECT r.role_name INTO v_role
        FROM   app_users u JOIN roles r ON r.role_id = u.role_id
        WHERE  u.user_id = p_user_id;
        RETURN v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END role_of;

    PROCEDURE check_access(p_user_id IN NUMBER, p_action IN VARCHAR2) IS
        v_status  app_users.status%TYPE;
        v_role_id app_users.role_id%TYPE;
        v_allowed NUMBER;
    BEGIN
        BEGIN
            SELECT status, role_id INTO v_status, v_role_id
            FROM   app_users WHERE user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20007, 'Unknown user ' || p_user_id || '.');
        END;

        IF v_status <> 'ACTIVE' THEN                          -- R1
            RAISE_APPLICATION_ERROR(-20001,
                'Your account is inactive. Contact the admin.');
        END IF;

        SELECT COUNT(*) INTO v_allowed FROM role_permissions  -- R2
        WHERE  role_id = v_role_id AND action = p_action;
        IF v_allowed = 0 THEN
            RAISE_APPLICATION_ERROR(-20002,
                'Role ' || role_of(p_user_id) || ' cannot ' || p_action || '.');
        END IF;
    END check_access;

    PROCEDURE check_quantity(p_value IN NUMBER, p_name IN VARCHAR2) IS
    BEGIN
        IF p_value < 0 THEN                                   -- R3
            RAISE_APPLICATION_ERROR(-20003,
                p_name || ' cannot be negative (' || p_value || ').');
        END IF;
    END check_quantity;

    PROCEDURE check_required(p_value IN VARCHAR2, p_name IN VARCHAR2) IS
    BEGIN
        IF TRIM(p_value) IS NULL THEN                         -- R4
            RAISE_APPLICATION_ERROR(-20004, p_name || ' is required.');
        END IF;
    END check_required;

END pkg_rules;
/
