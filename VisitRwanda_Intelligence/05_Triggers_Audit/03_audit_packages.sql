
-- =====================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 05: TRIGGERS AND AUDIT HISTORY
-- STEP 3: AUDIT PACKAGE
-- =====================================================

SET SERVEROUTPUT ON;

-- PACKAGE SPECIFICATION
CREATE OR REPLACE PACKAGE VR_AUDIT_PKG AS

    PROCEDURE PR_LOG_CHANGE (
        P_TABLE_NAME  IN VARCHAR2,
        P_RECORD_ID   IN VARCHAR2,
        P_ACTION_TYPE IN VARCHAR2,
        P_OLD_VALUES  IN CLOB,
        P_NEW_VALUES  IN CLOB
    );

END VR_AUDIT_PKG;
/

-- PACKAGE BODY
CREATE OR REPLACE PACKAGE BODY VR_AUDIT_PKG AS

    PROCEDURE PR_LOG_CHANGE (
        P_TABLE_NAME  IN VARCHAR2,
        P_RECORD_ID   IN VARCHAR2,
        P_ACTION_TYPE IN VARCHAR2,
        P_OLD_VALUES  IN CLOB,
        P_NEW_VALUES  IN CLOB
    )
    AS
        L_APP_USER_ID APP_USERS.APP_USER_ID%TYPE;
        L_USERNAME    APP_USERS.USERNAME%TYPE;
    BEGIN
        -- Validate the authenticated application session.
        L_APP_USER_ID := APP_AUTH_PKG.FN_CURRENT_USER_ID;

        -- Retrieve the authenticated username.
        SELECT USERNAME
        INTO L_USERNAME
        FROM APP_USERS
        WHERE APP_USER_ID = L_APP_USER_ID
          AND ACCOUNT_STATUS = 'ACTIVE';

        -- Validate required audit information.
        IF P_TABLE_NAME IS NULL
           OR P_RECORD_ID IS NULL
           OR P_ACTION_TYPE IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20091,
                'Required audit information is missing.'
            );
        END IF;

        IF UPPER(P_ACTION_TYPE) NOT IN (
            'INSERT',
            'UPDATE',
            'DELETE'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20092,
                'Invalid audit action type.'
            );
        END IF;

        -- Record the database change.
        INSERT INTO VR_AUDIT_HISTORY (
            TABLE_NAME,
            RECORD_ID,
            ACTION_TYPE,
            OLD_VALUES,
            NEW_VALUES,
            APP_USER_ID,
            USERNAME,
            ACTION_DATE
        )
        VALUES (
            UPPER(P_TABLE_NAME),
            P_RECORD_ID,
            UPPER(P_ACTION_TYPE),
            P_OLD_VALUES,
            P_NEW_VALUES,
            L_APP_USER_ID,
            L_USERNAME,
            SYSTIMESTAMP
        );

    END PR_LOG_CHANGE;

END VR_AUDIT_PKG;
/

-- VERIFY PACKAGE COMPILATION
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'VR_AUDIT_PKG'
ORDER BY OBJECT_TYPE;
