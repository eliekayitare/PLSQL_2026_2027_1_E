CREATE OR REPLACE PACKAGE pkg_security AS
    e_unknown_user     EXCEPTION;
    e_inactive_account EXCEPTION;
    e_not_authorized   EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unknown_user, -20010);
    PRAGMA EXCEPTION_INIT(e_inactive_account, -20011);
    PRAGMA EXCEPTION_INIT(e_not_authorized, -20012);
    FUNCTION get_user_id (p_username IN VARCHAR2) RETURN NUMBER;
    PROCEDURE check_access (p_username IN VARCHAR2, p_action IN VARCHAR2);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

    FUNCTION get_user_id (p_username IN VARCHAR2) RETURN NUMBER IS
        v_id app_users.user_id%TYPE;
    BEGIN
        SELECT user_id INTO v_id
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20010, 'Access denied: user ' || p_username || ' does not exist.');
    END get_user_id;

    PROCEDURE check_access (p_username IN VARCHAR2, p_action IN VARCHAR2) IS
        v_status    app_users.account_status%TYPE;
        v_role_id   roles.role_id%TYPE;
        v_role_name roles.role_name%TYPE;
        v_allowed   NUMBER;
    BEGIN
        BEGIN
            SELECT u.account_status, r.role_id, r.role_name
            INTO v_status, v_role_id, v_role_name
            FROM app_users u
            JOIN roles r ON r.role_id = u.role_id
            WHERE LOWER(u.username) = LOWER(TRIM(p_username));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20010, 'Access denied: user ' || p_username || ' does not exist.');
        END;

        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20011, 'Access denied: the account ' || p_username || ' is inactive and cannot perform any action.');
        END IF;

        SELECT COUNT(*) INTO v_allowed
        FROM role_permissions
        WHERE action_code = UPPER(TRIM(p_action)) AND role_id = v_role_id;

        IF v_allowed = 0 THEN
            RAISE_APPLICATION_ERROR(-20012, 'Access denied: role ' || v_role_name || ' is not allowed to perform ' || UPPER(TRIM(p_action)) || '.');
        END IF;

        DBMS_SESSION.SET_IDENTIFIER(LOWER(TRIM(p_username)));
    END check_access;

END pkg_security;
/
