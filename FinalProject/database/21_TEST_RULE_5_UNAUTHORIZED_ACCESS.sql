
/*
===============================================================================
PROJECT: NTAIMS
FILE: 21_TEST_RULE_5_UNAUTHORIZED_ACCESS.sql

PURPOSE:
Test Business Rule 5: Only users assigned the SECURITY_ANALYST role
may investigate incidents and update their investigation status.

TEST USERS:
  USER_ID 1 = SYSTEM_ADMINISTRATOR
  USER_ID 2 = SECURITY_ANALYST

TEST APPROACH:
  1. Create a temporary alert and incident.
  2. Attempt to assign the incident using the administrator account.
  3. Attempt to close the incident using the administrator account.
  4. Confirm both actions are rejected.
  5. Confirm the incident remains OPEN.
  6. Roll back all temporary records.

IMPORTANT:
This test does not modify real traffic records.
===============================================================================
*/

SET SERVEROUTPUT ON;

DECLARE
    v_traffic_id       NUMBER;
    v_alert_id         NUMBER;
    v_incident_id      NUMBER;
    v_incident_status  VARCHAR2(30);
    v_assign_blocked   BOOLEAN := FALSE;
    v_close_blocked    BOOLEAN := FALSE;

BEGIN
    -- STEP 1: Select an existing traffic record without modifying it.
    SELECT MIN(TRAFFIC_ID)
    INTO v_traffic_id
    FROM TRAFFIC_RECORDS;

    -- STEP 2: Create a temporary alert for the test incident.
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

    -- STEP 3: Create an incident assigned to the Security Analyst.
    INSERT INTO INCIDENTS (
        ALERT_ID,
        ASSIGNED_USER_ID,
        INCIDENT_TITLE,
        INCIDENT_STATUS,
        CREATED_AT
    )
    VALUES (
        v_alert_id,
        3,
        'Temporary unauthorized access test',
        'OPEN',
        SYSTIMESTAMP
    )
    RETURNING INCIDENT_ID INTO v_incident_id;

    DBMS_OUTPUT.PUT_LINE('Temporary incident ID: ' || v_incident_id);

    /*
       STEP 4: Try assigning the incident using USER_ID 1.

       The administrator does not have the SECURITY_ANALYST role.
       The package should reject this operation with error -20003.
    */
    BEGIN
        NTAIMS_INCIDENT_MGMT_PKG.ASSIGN_INCIDENT(
            v_incident_id,
            2,
            1
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Administrator was allowed to assign the incident.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20003 THEN
                v_assign_blocked := TRUE;
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Administrator blocked from assigning incidents.'
                );
            ELSE
                RAISE;
            END IF;
    END;

    /*
       STEP 5: Try closing the incident using USER_ID 1.

       Only a Security Analyst should be allowed to close incidents.
    */
    BEGIN
        NTAIMS_INCIDENT_MGMT_PKG.CLOSE_INCIDENT(
            v_incident_id,
            1
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Administrator was allowed to close the incident.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20003 THEN
                v_close_blocked := TRUE;
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Administrator blocked from closing incidents.'
                );
            ELSE
                RAISE;
            END IF;
    END;

    /*
       STEP 6: Verify that the incident status was not changed.
    */
    SELECT INCIDENT_STATUS
    INTO v_incident_status
    FROM INCIDENTS
    WHERE INCIDENT_ID = v_incident_id;

    DBMS_OUTPUT.PUT_LINE(
        'Incident status after attempts: ' || v_incident_status
    );

    /*
       STEP 7: Confirm the complete test result.
    */
    IF v_assign_blocked
       AND v_close_blocked
       AND v_incident_status = 'OPEN'
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Business Rule 5 authorization test passed.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20051,
            'TEST FAILED: Unauthorized access was not fully blocked.'
        );
    END IF;

    -- STEP 8: Remove all temporary test records.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'ROLLBACK COMPLETE: Temporary test data removed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('TEST FAILED: ' || SQLERRM);
        RAISE;
END;
/
