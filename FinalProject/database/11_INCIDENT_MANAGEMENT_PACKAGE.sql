
-- ============================================================
-- NTAIMS INCIDENT MANAGEMENT PACKAGE
-- Purpose:
-- 1. Assign incidents to active Security Analysts.
-- 2. Close incidents and record the closure timestamp.
-- ============================================================

CREATE OR REPLACE PACKAGE NTAIMS_INCIDENT_MGMT_PKG AS

    PROCEDURE ASSIGN_INCIDENT(
        P_INCIDENT_ID      IN NUMBER,
        P_ASSIGNED_USER_ID IN NUMBER,
        P_ACTION_USER_ID   IN NUMBER
    );

    PROCEDURE CLOSE_INCIDENT(
        P_INCIDENT_ID IN NUMBER,
        P_USER_ID     IN NUMBER
    );

END NTAIMS_INCIDENT_MGMT_PKG;
/

CREATE OR REPLACE PACKAGE BODY NTAIMS_INCIDENT_MGMT_PKG AS

    PROCEDURE ASSIGN_INCIDENT(
        P_INCIDENT_ID      IN NUMBER,
        P_ASSIGNED_USER_ID IN NUMBER,
        P_ACTION_USER_ID   IN NUMBER
    ) IS
        V_CURRENT_STATUS INCIDENTS.INCIDENT_STATUS%TYPE;
    BEGIN
        -- Verify that the person performing the action
        -- is an active Security Analyst.
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_ACTION_USER_ID,
            'SECURITY_ANALYST'
        );

        -- Verify that the person receiving the incident
        -- is also an active Security Analyst.
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_ASSIGNED_USER_ID,
            'SECURITY_ANALYST'
        );

        SELECT INCIDENT_STATUS
        INTO V_CURRENT_STATUS
        FROM INCIDENTS
        WHERE INCIDENT_ID = P_INCIDENT_ID
        FOR UPDATE;

        IF V_CURRENT_STATUS = 'CLOSED' THEN
            RAISE_APPLICATION_ERROR(
                -20021,
                'A closed incident cannot be reassigned.'
            );
        END IF;

        UPDATE INCIDENTS
        SET ASSIGNED_USER_ID = P_ASSIGNED_USER_ID,
            INCIDENT_STATUS = 'UNDER_INVESTIGATION'
        WHERE INCIDENT_ID = P_INCIDENT_ID;

        DBMS_OUTPUT.PUT_LINE(
            'Incident successfully assigned.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20022,
                'Incident not found.'
            );
    END ASSIGN_INCIDENT;


    PROCEDURE CLOSE_INCIDENT(
        P_INCIDENT_ID IN NUMBER,
        P_USER_ID     IN NUMBER
    ) IS
        V_CURRENT_STATUS INCIDENTS.INCIDENT_STATUS%TYPE;
    BEGIN
        -- Verify that the person closing the incident
        -- is an active Security Analyst.
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_USER_ID,
            'SECURITY_ANALYST'
        );

        SELECT INCIDENT_STATUS
        INTO V_CURRENT_STATUS
        FROM INCIDENTS
        WHERE INCIDENT_ID = P_INCIDENT_ID
        FOR UPDATE;

        IF V_CURRENT_STATUS = 'CLOSED' THEN
            RAISE_APPLICATION_ERROR(
                -20023,
                'This incident is already closed.'
            );
        END IF;

        UPDATE INCIDENTS
        SET INCIDENT_STATUS = 'CLOSED',
            CLOSED_AT = SYSTIMESTAMP
        WHERE INCIDENT_ID = P_INCIDENT_ID;

        DBMS_OUTPUT.PUT_LINE(
            'Incident successfully closed.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20024,
                'Incident not found.'
            );
    END CLOSE_INCIDENT;

END NTAIMS_INCIDENT_MGMT_PKG;
/
