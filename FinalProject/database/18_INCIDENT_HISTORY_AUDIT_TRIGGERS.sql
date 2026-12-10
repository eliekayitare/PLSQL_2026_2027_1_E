
-- ============================================================
-- NTAIMS
-- File: 18_INCIDENT_HISTORY_AUDIT_TRIGGERS.sql
-- Purpose: Automatically record incident status changes.
-- Business Rule: 6
-- ============================================================

SET SERVEROUTPUT ON;

-- 1. Create a secure application context.
-- Only the trusted incident package can set its values.

BEGIN
    EXECUTE IMMEDIATE
        'CREATE CONTEXT NTAIMS_CTX USING NTAIMS_INCIDENT_MGMT_PKG';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -44303 THEN
            RAISE;
        END IF;
END;
/

-- 2. Update the incident management package body.
-- Existing public procedures remain unchanged.

CREATE OR REPLACE PACKAGE BODY NTAIMS_INCIDENT_MGMT_PKG AS

    PROCEDURE SET_ACTOR(P_USER_ID IN NUMBER) IS
    BEGIN
        DBMS_SESSION.SET_CONTEXT(
            'NTAIMS_CTX',
            'USER_ID',
            TO_CHAR(P_USER_ID)
        );
    END SET_ACTOR;

    PROCEDURE CLEAR_ACTOR IS
    BEGIN
        DBMS_SESSION.SET_CONTEXT(
            'NTAIMS_CTX',
            'USER_ID',
            NULL
        );
    END CLEAR_ACTOR;


    PROCEDURE ASSIGN_INCIDENT(
        P_INCIDENT_ID      IN NUMBER,
        P_ASSIGNED_USER_ID IN NUMBER,
        P_ACTION_USER_ID   IN NUMBER
    ) IS
        V_CURRENT_STATUS INCIDENTS.INCIDENT_STATUS%TYPE;
    BEGIN
        -- Verify acting user.
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_ACTION_USER_ID,
            'SECURITY_ANALYST'
        );

        -- Verify assigned user.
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

        -- Make the verified actor available to the trigger.
        SET_ACTOR(P_ACTION_USER_ID);

        UPDATE INCIDENTS
        SET ASSIGNED_USER_ID = P_ASSIGNED_USER_ID,
            INCIDENT_STATUS = 'UNDER_INVESTIGATION'
        WHERE INCIDENT_ID = P_INCIDENT_ID;

        -- Clear the context after the update.
        CLEAR_ACTOR;

        DBMS_OUTPUT.PUT_LINE(
            'Incident successfully assigned.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            CLEAR_ACTOR;
            RAISE_APPLICATION_ERROR(
                -20022,
                'Incident not found.'
            );

        WHEN OTHERS THEN
            CLEAR_ACTOR;
            RAISE;
    END ASSIGN_INCIDENT;


    PROCEDURE CLOSE_INCIDENT(
        P_INCIDENT_ID IN NUMBER,
        P_USER_ID     IN NUMBER
    ) IS
        V_CURRENT_STATUS INCIDENTS.INCIDENT_STATUS%TYPE;
    BEGIN
        -- Verify acting user.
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

        -- Make the verified actor available to the trigger.
        SET_ACTOR(P_USER_ID);

        UPDATE INCIDENTS
        SET INCIDENT_STATUS = 'CLOSED',
            CLOSED_AT = SYSTIMESTAMP
        WHERE INCIDENT_ID = P_INCIDENT_ID;

        -- Clear the context after the update.
        CLEAR_ACTOR;

        DBMS_OUTPUT.PUT_LINE(
            'Incident successfully closed.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            CLEAR_ACTOR;
            RAISE_APPLICATION_ERROR(
                -20024,
                'Incident not found.'
            );

        WHEN OTHERS THEN
            CLEAR_ACTOR;
            RAISE;
    END CLOSE_INCIDENT;

END NTAIMS_INCIDENT_MGMT_PKG;
/

-- 3. Automatically record every incident status change.

CREATE OR REPLACE TRIGGER TRG_INCIDENT_STATUS_AUDIT
AFTER UPDATE OF INCIDENT_STATUS ON INCIDENTS
FOR EACH ROW
DECLARE
    V_USER_ID NUMBER;
    V_CONTEXT_USER_ID VARCHAR2(100);
BEGIN
    IF :OLD.INCIDENT_STATUS <> :NEW.INCIDENT_STATUS THEN

        -- Retrieve the verified application user.
        V_CONTEXT_USER_ID :=
            SYS_CONTEXT('NTAIMS_CTX', 'USER_ID');

        IF V_CONTEXT_USER_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20030,
                'Incident status changes must use the incident management package.'
            );
        END IF;

        V_USER_ID := TO_NUMBER(V_CONTEXT_USER_ID);

        -- Record incident history.
        INSERT INTO INCIDENT_HISTORY (
            INCIDENT_ID,
            CHANGED_BY,
            OLD_STATUS,
            NEW_STATUS,
            CHANGE_NOTE,
            CHANGED_AT
        )
        VALUES (
            :NEW.INCIDENT_ID,
            V_USER_ID,
            :OLD.INCIDENT_STATUS,
            :NEW.INCIDENT_STATUS,
            'Status changed through NTAIMS incident management package.',
            SYSTIMESTAMP
        );

        -- Record general audit information.
        INSERT INTO AUDIT_LOGS (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            OLD_VALUES,
            NEW_VALUES,
            ACTION_DATE
        )
        VALUES (
            V_USER_ID,
            'INCIDENT_STATUS_CHANGED',
            'INCIDENTS',
            TO_CHAR(:NEW.INCIDENT_ID),
            'INCIDENT_STATUS=' || :OLD.INCIDENT_STATUS,
            'INCIDENT_STATUS=' || :NEW.INCIDENT_STATUS,
            SYSTIMESTAMP
        );

    END IF;
END;
/

-- 4. Verify compilation.

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'NTAIMS_INCIDENT_MGMT_PKG',
    'TRG_INCIDENT_STATUS_AUDIT'
)
ORDER BY OBJECT_TYPE;

-- ============================================================
-- END OF SCRIPT
-- ============================================================
