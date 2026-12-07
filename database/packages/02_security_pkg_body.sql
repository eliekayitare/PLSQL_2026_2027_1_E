/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Implement user and permission validation
*/

CREATE OR REPLACE PACKAGE BODY security_pkg AS

    /*
       Procedure: assert_active_user
       Purpose: Verify that a user exists and is active
    */
    PROCEDURE assert_active_user (
        p_user_id IN app_users.user_id%TYPE
    )
    IS
        v_is_active app_users.is_active%TYPE;
    BEGIN
        SELECT is_active
        INTO v_is_active
        FROM app_users
        WHERE user_id = p_user_id;

        IF v_is_active <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                c_user_inactive,
                'Access denied: This user account is inactive.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                c_user_not_found,
                'Access denied: User does not exist.'
            );
    END assert_active_user;


    /*
       Function: has_permission
       Purpose: Check whether an active user has a permission
    */
    FUNCTION has_permission (
        p_user_id IN app_users.user_id%TYPE,
        p_permission_code IN permissions.permission_code%TYPE
    ) RETURN BOOLEAN
    IS
        v_permission_count NUMBER;
    BEGIN
        assert_active_user(p_user_id);

        SELECT COUNT(*)
        INTO v_permission_count
        FROM user_role_assignments ura
        JOIN role_permissions rp
            ON rp.role_id = ura.role_id
        JOIN permissions p
            ON p.permission_id = rp.permission_id
        WHERE ura.user_id = p_user_id
          AND p.permission_code = p_permission_code;

        RETURN v_permission_count > 0;
    END has_permission;


    /*
       Procedure: require_permission
       Purpose: Reject users without the required permission
    */
    PROCEDURE require_permission (
        p_user_id IN app_users.user_id%TYPE,
        p_permission_code IN permissions.permission_code%TYPE
    )
    IS
    BEGIN
        IF NOT has_permission(p_user_id, p_permission_code) THEN
            RAISE_APPLICATION_ERROR(
                c_permission_denied,
                'Access denied: Required permission is missing.'
            );
        END IF;
    END require_permission;

END security_pkg;
/