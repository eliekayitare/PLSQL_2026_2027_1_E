/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Verify that inactive users are denied access
*/

SET SERVEROUTPUT ON;

DECLARE
    v_user_id app_users.user_id%TYPE;
BEGIN
    SELECT user_id
    INTO v_user_id
    FROM app_users
    WHERE username = 'test_inactive';

    BEGIN
        security_pkg.require_permission(
            p_user_id => v_user_id,
            p_permission_code => 'VIEW_PRICE_DATA'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Inactive user was incorrectly authorized.'
        );

    EXCEPTION
        WHEN security_pkg.e_user_inactive THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Inactive user was correctly denied access.'
            );
    END;
END;
/