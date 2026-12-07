/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Verify rejection of unknown users
*/

SET SERVEROUTPUT ON;

BEGIN
    BEGIN
        security_pkg.require_permission(
            p_user_id => -999,
            p_permission_code => 'VIEW_PRICE_DATA'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Unknown user was incorrectly authorized.'
        );

    EXCEPTION
        WHEN security_pkg.e_user_not_found THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Unknown user was correctly rejected.'
            );
    END;
END;
/
