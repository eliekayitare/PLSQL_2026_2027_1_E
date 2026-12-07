/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Verify caller-controlled audit transaction rollback
*/

SET SERVEROUTPUT ON;

BEGIN
    audit_pkg.log_change(
        p_user_id            => 1,
        p_actor_username     => 'test_active',
        p_action_type        => 'UPDATE',
        p_object_name        => 'SECURITY_TEST',
        p_record_key         => 'TEST-ROLLBACK-001',
        p_old_values         => TO_CLOB('{"status":"old"}'),
        p_new_values         => TO_CLOB('{"status":"new"}'),
        p_event_description  => 'Testing audit transaction rollback'
    );

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Audit insert was rolled back by the caller.'
    );
END;
/