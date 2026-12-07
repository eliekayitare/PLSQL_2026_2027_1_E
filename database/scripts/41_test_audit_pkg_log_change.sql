/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Test the AUDIT_PKG logging procedure
*/

SET SERVEROUTPUT ON;

BEGIN
    audit_pkg.log_change(
        p_user_id           => 1,
        p_actor_username    => 'test_active',
        p_action_type       => 'INSERT',
        p_object_name       => 'SECURITY_TEST',
        p_record_key        => 'TEST-001',
        p_old_values        => NULL,
        p_new_values        => TO_CLOB(
            '{"test_status":"created"}'
        ),
        p_event_description => 'Testing audit package logging'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Audit record inserted successfully.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/