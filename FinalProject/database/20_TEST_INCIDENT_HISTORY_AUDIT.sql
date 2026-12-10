
/*
===============================================================================
PROJECT: NTAIMS
FILE: 20_TEST_INCIDENT_HISTORY_AUDIT.sql

PURPOSE:
Test Business Rule 6 by verifying that every incident status change
automatically creates:
  1. An incident history record.
  2. An audit log record.

TEST APPROACH:
  - Create a temporary alert and incident.
  - Use the Security Analyst account (USER_ID = 2).
  - Change the incident status twice through the management package.
  - Verify the generated history and audit records.
  - Roll back all temporary test data.

IMPORTANT:
This script does not modify or delete real traffic records.
===============================================================================
*/

SET SERVEROUTPUT ON;

DECLARE
    -- Variables used to store generated record IDs and verification counts.
    v_traffic_id    NUMBER;
    v_alert_id      NUMBER;
    v_incident_id   NUMBER;
    v_history_count NUMBER;
    v_audit_count   NUMBER;

BEGIN
    /*
       STEP 1: Select an existing traffic record.

       The traffic record is only referenced by the temporary alert.
       It is not modified.
    */
    SELECT MIN(TRAFFIC_ID)
    INTO v_traffic_id
    FROM TRAFFIC_RECORDS;

    /*
       STEP 2: Create a temporary alert.

       RULE_ID = 1 references an existing detection rule.
       Oracle automatically generates ALERT_ID.
    */
    INSERT INTO ALERTS (
        TRAFFIC_ID,
        RULE_ID,
        SEVERITY,
        ALERT_STATUS,
        GENERATED_AT
    )
    VALUES (
        v_traffic_id,
        1,
        'HIGH',
        'NEW',
        SYSTIMESTAMP
    )
    RETURNING ALERT_ID INTO v_alert_id;

    /*
       STEP 3: Create a temporary incident.

       The incident is assigned to Security Analyst USER_ID = 2.
       Its initial status is OPEN.
       Oracle automatically generates INCIDENT_ID.
    */
    INSERT INTO INCIDENTS (
        ALERT_ID,
        ASSIGNED_USER_ID,
        INCIDENT_TITLE,
        INCIDENT_STATUS,
        CREATED_AT
    )
    VALUES (
        v_alert_id,
        2,
        'Temporary audit trigger test',
        'OPEN',
        SYSTIMESTAMP
    )
    RETURNING INCIDENT_ID INTO v_incident_id;

    /*
       STEP 4: Test the first status change.

       ASSIGN_INCIDENT changes the status:
       OPEN -> UNDER_INVESTIGATION

       The incident audit trigger should automatically create
       one history record and one audit record.
    */
    NTAIMS_INCIDENT_MGMT_PKG.ASSIGN_INCIDENT(
        v_incident_id,
        2,
        2
    );

    /*
       STEP 5: Test the second status change.

       CLOSE_INCIDENT changes the status:
       UNDER_INVESTIGATION -> CLOSED

       The trigger should create another history record
       and another audit record.
    */
    NTAIMS_INCIDENT_MGMT_PKG.CLOSE_INCIDENT(
        v_incident_id,
        2
    );

    /*
       STEP 6: Verify the automatic records.

       Expected:
       - 2 records in INCIDENT_HISTORY.
       - 2 records in AUDIT_LOGS.
    */
    SELECT COUNT(*)
    INTO v_history_count
    FROM INCIDENT_HISTORY
    WHERE INCIDENT_ID = v_incident_id;

    SELECT COUNT(*)
    INTO v_audit_count
    FROM AUDIT_LOGS
    WHERE RECORD_ID = TO_CHAR(v_incident_id)
      AND ACTION_TYPE = 'INCIDENT_STATUS_CHANGED';

    DBMS_OUTPUT.PUT_LINE('Temporary incident ID: ' || v_incident_id);
    DBMS_OUTPUT.PUT_LINE('History records created: ' || v_history_count);
    DBMS_OUTPUT.PUT_LINE('Audit records created: ' || v_audit_count);

    /*
       STEP 7: Confirm whether the test passed.
    */
    IF v_history_count = 2 AND v_audit_count = 2 THEN
        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Incident history and audit trigger working.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20050,
            'TEST FAILED: Expected 2 history and 2 audit records.'
        );
    END IF;

    /*
       STEP 8: Roll back the test.

       All temporary records created by this test are removed.
       Existing traffic data remains unchanged.
    */
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'ROLLBACK COMPLETE: Temporary test data removed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        -- Ensure temporary test data is removed if an error occurs.
        ROLLBACK;

        DBMS_OUTPUT.PUT_LINE('TEST FAILED: ' || SQLERRM);

        RAISE;
END;
/
