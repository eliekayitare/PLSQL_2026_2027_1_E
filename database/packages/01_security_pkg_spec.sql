/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Define the security package specification
*/

CREATE OR REPLACE PACKAGE security_pkg AS

    -- Security error codes
    c_user_not_found CONSTANT PLS_INTEGER := -20001;
    c_user_inactive CONSTANT PLS_INTEGER := -20002;
    c_permission_denied CONSTANT PLS_INTEGER := -20003;

    -- Custom exceptions
    e_user_not_found EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_not_found, -20001);

    e_user_inactive EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_inactive, -20002);

    e_permission_denied EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_permission_denied, -20003);

    -- Check whether a user exists and is active
    PROCEDURE assert_active_user (
        p_user_id IN app_users.user_id%TYPE
    );

    -- Check whether a user has a specific permission
    FUNCTION has_permission (
        p_user_id IN app_users.user_id%TYPE,
        p_permission_code IN permissions.permission_code%TYPE
    ) RETURN BOOLEAN;

    -- Require a user to have a specific permission
    PROCEDURE require_permission (
        p_user_id IN app_users.user_id%TYPE,
        p_permission_code IN permissions.permission_code%TYPE
    );

END security_pkg;
/