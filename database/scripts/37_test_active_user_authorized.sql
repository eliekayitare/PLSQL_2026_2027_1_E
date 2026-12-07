/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Test authorized access for an active user
*/

SET SERVEROUTPUT ON;

DECLARE
    v_user_id app_users.user_id%TYPE;
BEGIN
    SELECT user_id
    INTO v_user_id
    FROM app_users
    WHERE username = 'test_active';

    security_pkg.require_permission(
        p_user_id => v_user_id,
        p_permission_code => 'VIEW_PRICE_DATA'
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Active user is authorized to view price data.'
    );
END;
/