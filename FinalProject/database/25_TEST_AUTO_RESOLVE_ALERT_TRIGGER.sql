
/*
===============================================================================
PROJECT: NTAIMS
FILE: 25_TEST_AUTO_RESOLVE_ALERT_TRIGGER.sql

PURPOSE:
Verify that closing an incident automatically changes its
related alert status to RESOLVED.

TEST APPROACH:
1. Create a temporary alert.
2. Create a temporary incident assigned to an active Security Analyst.
3. Close the incident using the incident management package.
4. Verify that the alert is automatically resolved.
5. Roll back all temporary records.

IMPORTANT:
No existing traffic record is modified.
===============================================================================
*/

SET SERVEROUTPUT ON;

DECLARE
    v_traffic_id    NUMBER;
    v_alert_id      NUMBER;
    v_incident_id   NUMBER;
    v_alert_status  VARCHAR2(30);
    v_incident_status VARCHAR2(30);
    v_analyst_id    NUMBER := 3;

BEGIN
    -- STEP 1: Select an existing traffic record without modifying it.
    SELECT MIN(TRAFFIC_ID)
    INTO v_traffic_id
    FROM TRAFFIC_RECORDS;

    -- STEP 2: Create a temporary alert.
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

    -- STEP 3: Create a temporary incident assigned to the analyst.
    INSERT INTO INCIDENTS (
        ALERT_ID,
        ASSIGNED_USER_ID,
        INCIDENT_TITLE,
        INCIDENT_DESCRIPTION,
        INCIDENT_STATUS,
        CREATED_AT
    )
    VALUES (
        v_alert_id,
        v_analyst_id,
        'Temporary automatic alert resolution test',
        'Temporary record used to test automatic alert resolution.',
        'OPEN',
        SYSTIMESTAMP
    )
    RETURNING INCIDENT_ID INTO v_incident_id;

    DBMS_OUTPUT.PUT_LINE('Temporary alert ID: ' || v_alert_id);
    DBMS_OUTPUT.PUT_LINE('Temporary incident ID: ' || v_incident_id);

    -- STEP 4: Close the incident through the authorized package.
    -- This should automatically fire TRG_AUTO_RESOLVE_ALERT.
    NTAIMS_INCIDENT_MGMT_PKG.CLOSE_INCIDENT(
        v_incident_id,
        v_analyst_id
    );

    -- STEP 5: Verify the incident and related alert statuses.
    SELECT INCIDENT_STATUS
    INTO v_incident_status
    FROM INCIDENTS
    WHERE INCIDENT_ID = v_incident_id;

    SELECT ALERT_STATUS
    INTO v_alert_status
    FROM ALERTS
    WHERE ALERT_ID = v_alert_id;

    DBMS_OUTPUT.PUT_LINE(
        'Incident status: ' || v_incident_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Related alert status: ' || v_alert_status
    );

    -- STEP 6: Confirm that both statuses are correct.
    IF v_incident_status = 'CLOSED'
       AND v_alert_status = 'RESOLVED'
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Closing the incident automatically resolved its alert.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20063,
            'TEST FAILED: Incident or alert status is incorrect.'
        );
    END IF;

    -- STEP 7: Remove all temporary test records.
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'ROLLBACK COMPLETE: Temporary test records removed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('TEST FAILED: ' || SQLERRM);
        RAISE;
END;
/
