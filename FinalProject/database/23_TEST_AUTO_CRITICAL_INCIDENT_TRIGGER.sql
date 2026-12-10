
/*
===============================================================================
PROJECT: NTAIMS
FILE: 23_TEST_AUTO_CRITICAL_INCIDENT_TRIGGER.sql

PURPOSE:
Verify that inserting a CRITICAL alert automatically creates
an incident and assigns it to an active Security Analyst.

TEST APPROACH:
1. Select an existing traffic record.
2. Insert a temporary CRITICAL alert.
3. Allow the trigger to create an incident automatically.
4. Verify the incident and its assigned analyst.
5. Roll back all temporary records.

IMPORTANT:
No existing traffic record is modified.
===============================================================================
*/

SET SERVEROUTPUT ON;

DECLARE
    v_traffic_id  NUMBER;
    v_alert_id    NUMBER;
    v_incident_id NUMBER;
    v_analyst_id  NUMBER;
    v_status      VARCHAR2(30);
    v_count       NUMBER;

BEGIN
    -- STEP 1: Select an existing traffic record without modifying it.
    SELECT MIN(TRAFFIC_ID)
    INTO v_traffic_id
    FROM TRAFFIC_RECORDS;

    -- STEP 2: Insert a temporary CRITICAL alert.
    -- This insertion automatically fires the new trigger.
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
        'CRITICAL',
        'NEW',
        SYSTIMESTAMP
    )
    RETURNING ALERT_ID INTO v_alert_id;

    DBMS_OUTPUT.PUT_LINE('Temporary alert ID: ' || v_alert_id);

    -- STEP 3: Find the incident automatically created by the trigger.
    SELECT COUNT(*)
    INTO v_count
    FROM INCIDENTS
    WHERE ALERT_ID = v_alert_id;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20061,
            'Expected exactly one automatically created incident.'
        );
    END IF;

    -- STEP 4: Retrieve the incident details.
    SELECT INCIDENT_ID, ASSIGNED_USER_ID, INCIDENT_STATUS
    INTO v_incident_id, v_analyst_id, v_status
    FROM INCIDENTS
    WHERE ALERT_ID = v_alert_id;

    DBMS_OUTPUT.PUT_LINE('Automatically created incident: ' || v_incident_id);
    DBMS_OUTPUT.PUT_LINE('Assigned analyst ID: ' || v_analyst_id);
    DBMS_OUTPUT.PUT_LINE('Initial incident status: ' || v_status);

    -- STEP 5: Verify the assigned user is the active Security Analyst.
    SELECT COUNT(*)
    INTO v_count
    FROM APP_USERS U
    JOIN USER_ROLES UR ON U.USER_ID = UR.USER_ID
    JOIN ROLES R ON UR.ROLE_ID = R.ROLE_ID
    WHERE U.USER_ID = v_analyst_id
      AND U.ACCOUNT_STATUS = 'ACTIVE'
      AND R.ROLE_NAME = 'SECURITY_ANALYST';

    IF v_count = 1 AND v_status = 'OPEN' THEN
        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Critical alert automatically created an incident assigned to an active Security Analyst.'
        );
    ELSE
        RAISE_APPLICATION_ERROR(
            -20062,
            'TEST FAILED: Incident assignment or status is incorrect.'
        );
    END IF;

    -- STEP 6: Roll back all temporary test records.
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
