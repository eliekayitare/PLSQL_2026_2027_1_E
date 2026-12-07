/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Verify that users without a permission are denied access
*/

SET SERVEROUTPUT ON;

DECLARE
    v_user_id app_users.user_id%TYPE;
BEGIN
    SELECT user_id
    INTO v_user_id
    FROM app_users
    WHERE username = 'test_active';

    BEGIN
        security_pkg.require_permission(
            p_user_id => v_user_id,
            p_permission_code => 'RUN_FORECAST'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: User without permission was incorrectly authorized.'
        );

    EXCEPTION
        WHEN security_pkg.e_permission_denied THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: User without RUN_FORECAST permission was denied access.'
            );
    END;
END;
/