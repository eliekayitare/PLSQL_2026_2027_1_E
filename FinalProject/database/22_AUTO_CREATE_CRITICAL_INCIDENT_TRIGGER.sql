
/*
===============================================================================
PROJECT: NTAIMS
FILE: 22_AUTO_CREATE_CRITICAL_INCIDENT_TRIGGER.sql

PURPOSE:
Automatically create an incident whenever a CRITICAL alert is inserted.

AUTOMATIC ACTION:
1. Detect a newly inserted CRITICAL alert.
2. Find an active user with the SECURITY_ANALYST role.
3. Create an incident linked to the alert.
4. Assign the incident to that Security Analyst.

BUSINESS BENEFIT:
Critical threats automatically enter the incident investigation process.

IMPORTANT:
If no active Security Analyst exists, the alert insertion is rejected.
===============================================================================
*/

CREATE OR REPLACE TRIGGER TRG_AUTO_CREATE_CRITICAL_INCIDENT
AFTER INSERT ON ALERTS
FOR EACH ROW
WHEN (NEW.SEVERITY = 'CRITICAL')
DECLARE
    -- Stores the ID of an active Security Analyst.
    v_analyst_id NUMBER;

BEGIN
    /*
       STEP 1: Find an active Security Analyst.

       MIN(USER_ID) ensures a single analyst is selected
       when multiple active analysts are available.
    */
    SELECT MIN(U.USER_ID)
    INTO v_analyst_id
    FROM APP_USERS U
    JOIN USER_ROLES UR
        ON U.USER_ID = UR.USER_ID
    JOIN ROLES R
        ON UR.ROLE_ID = R.ROLE_ID
    WHERE U.ACCOUNT_STATUS = 'ACTIVE'
      AND R.ROLE_NAME = 'SECURITY_ANALYST';

    /*
       STEP 2: Ensure an eligible analyst exists.
    */
    IF v_analyst_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20060,
            'Cannot create critical incident: no active Security Analyst exists.'
        );
    END IF;

    /*
       STEP 3: Automatically create an incident.

       The incident starts with OPEN status and is assigned
       to the selected Security Analyst.
    */
    INSERT INTO INCIDENTS (
        ALERT_ID,
        ASSIGNED_USER_ID,
        INCIDENT_TITLE,
        INCIDENT_DESCRIPTION,
        INCIDENT_STATUS,
        CREATED_AT
    )
    VALUES (
        :NEW.ALERT_ID,
        v_analyst_id,
        'Critical Security Alert #' || :NEW.ALERT_ID,
        'Automatically created because a critical threat alert was generated.',
        'OPEN',
        SYSTIMESTAMP
    );

END;
/
