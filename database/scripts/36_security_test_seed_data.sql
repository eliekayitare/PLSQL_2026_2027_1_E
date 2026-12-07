/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Insert demonstration records for security package testing
*/

DECLARE
    v_active_user_id    app_users.user_id%TYPE;
    v_inactive_user_id  app_users.user_id%TYPE;

    v_role_id           roles.role_id%TYPE;

    v_view_permission_id permissions.permission_id%TYPE;
    v_forecast_permission_id permissions.permission_id%TYPE;

BEGIN
    -- 1. Create an active demonstration user
    INSERT INTO app_users (
        username,
        email,
        password_hash,
        full_name,
        is_active,
        created_at
    )
    VALUES (
        'test_active',
        'test_active@commodity.test',
        'NOT_A_REAL_PASSWORD_HASH',
        'Security Test Active User',
        'Y',
        SYSTIMESTAMP
    )
    RETURNING user_id INTO v_active_user_id;


    -- 2. Create an inactive demonstration user
    INSERT INTO app_users (
        username,
        email,
        password_hash,
        full_name,
        is_active,
        created_at
    )
    VALUES (
        'test_inactive',
        'test_inactive@commodity.test',
        'NOT_A_REAL_PASSWORD_HASH',
        'Security Test Inactive User',
        'N',
        SYSTIMESTAMP
    )
    RETURNING user_id INTO v_inactive_user_id;


    -- 3. Create a demonstration role
    INSERT INTO roles (
        role_name,
        role_description,
        created_at
    )
    VALUES (
        'TEST_ANALYST',
        'Demonstration role for security package testing',
        SYSTIMESTAMP
    )
    RETURNING role_id INTO v_role_id;


    -- 4. Create the permission granted to the role
    INSERT INTO permissions (
        permission_code,
        permission_name,
        permission_description,
        created_at
    )
    VALUES (
        'VIEW_PRICE_DATA',
        'View Price Data',
        'Allows viewing commodity price information',
        SYSTIMESTAMP
    )
    RETURNING permission_id INTO v_view_permission_id;


    -- 5. Create a permission NOT granted to the role
    INSERT INTO permissions (
        permission_code,
        permission_name,
        permission_description,
        created_at
    )
    VALUES (
        'RUN_FORECAST',
        'Run Forecast',
        'Allows running commodity price forecasts',
        SYSTIMESTAMP
    )
    RETURNING permission_id INTO v_forecast_permission_id;


    -- 6. Assign the demonstration role to both users
    INSERT INTO user_role_assignments (
        user_id,
        role_id,
        assigned_at
    )
    VALUES (
        v_active_user_id,
        v_role_id,
        SYSTIMESTAMP
    );

    INSERT INTO user_role_assignments (
        user_id,
        role_id,
        assigned_at
    )
    VALUES (
        v_inactive_user_id,
        v_role_id,
        SYSTIMESTAMP
    );


    -- 7. Grant only VIEW_PRICE_DATA to the demonstration role
    INSERT INTO role_permissions (
        role_id,
        permission_id,
        granted_at
    )
    VALUES (
        v_role_id,
        v_view_permission_id,
        SYSTIMESTAMP
    );


    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Security demonstration records inserted successfully.');
    DBMS_OUTPUT.PUT_LINE('Active user ID: ' || v_active_user_id);
    DBMS_OUTPUT.PUT_LINE('Inactive user ID: ' || v_inactive_user_id);
    DBMS_OUTPUT.PUT_LINE('Demonstration role ID: ' || v_role_id);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/