
-- =========================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 01_security_pkg.sql
-- PURPOSE: Centralized application security management
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- =========================================================

SET SERVEROUTPUT ON
SET DEFINE OFF

PROMPT
PROMPT ==========================================
PROMPT CREATING SECURITY PACKAGE
PROMPT ==========================================

CREATE OR REPLACE PACKAGE SECURITY_PKG AS

    FUNCTION IS_ACTIVE_USER(
        P_USER_ID IN NUMBER
    ) RETURN NUMBER;

    FUNCTION HAS_ROLE(
        P_USER_ID IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    ) RETURN NUMBER;

    PROCEDURE REQUIRE_ROLE(
        P_USER_ID IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    );

    PROCEDURE LOG_ACTION(
        P_USER_ID IN NUMBER,
        P_ACTION_TYPE IN VARCHAR2,
        P_TABLE_NAME IN VARCHAR2,
        P_DETAILS IN VARCHAR2
    );

END SECURITY_PKG;
/

SHOW ERRORS PACKAGE SECURITY_PKG

PROMPT
PROMPT ==========================================
PROMPT CREATING SECURITY PACKAGE BODY
PROMPT ==========================================

CREATE OR REPLACE PACKAGE BODY SECURITY_PKG AS

    -- Check whether the user account is ACTIVE.
    FUNCTION IS_ACTIVE_USER(
        P_USER_ID IN NUMBER
    ) RETURN NUMBER
    IS
        V_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO V_COUNT
        FROM APP_USERS
        WHERE USER_ID = P_USER_ID
          AND ACCOUNT_STATUS = 'ACTIVE';

        IF V_COUNT > 0 THEN
            RETURN 1;
        ELSE
            RETURN 0;
        END IF;
    END IS_ACTIVE_USER;


    -- Check whether an active user has a required role.
    FUNCTION HAS_ROLE(
        P_USER_ID IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    ) RETURN NUMBER
    IS
        V_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO V_COUNT
        FROM APP_USERS U
        JOIN USER_ROLES UR
            ON U.USER_ID = UR.USER_ID
        JOIN APP_ROLES R
            ON UR.ROLE_ID = R.ROLE_ID
        WHERE U.USER_ID = P_USER_ID
          AND U.ACCOUNT_STATUS = 'ACTIVE'
          AND UPPER(R.ROLE_NAME) = UPPER(P_ROLE_NAME);

        IF V_COUNT > 0 THEN
            RETURN 1;
        ELSE
            RETURN 0;
        END IF;
    END HAS_ROLE;


    -- Stop an operation if the account or role is invalid.
    PROCEDURE REQUIRE_ROLE(
        P_USER_ID IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    )
    IS
    BEGIN
        IF IS_ACTIVE_USER(P_USER_ID) = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'Access denied: user account is not active.'
            );
        END IF;

        IF HAS_ROLE(P_USER_ID, P_ROLE_NAME) = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Access denied: required role ' ||
                P_ROLE_NAME || ' not assigned.'
            );
        END IF;
    END REQUIRE_ROLE;


    -- Record a security-related action.
    PROCEDURE LOG_ACTION(
        P_USER_ID IN NUMBER,
        P_ACTION_TYPE IN VARCHAR2,
        P_TABLE_NAME IN VARCHAR2,
        P_DETAILS IN VARCHAR2
    )
    IS
    BEGIN
        INSERT INTO AUDIT_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            ACTION_DATE,
            DETAILS
        )
        VALUES (
            P_USER_ID,
            P_ACTION_TYPE,
            P_TABLE_NAME,
            SYSTIMESTAMP,
            P_DETAILS
        );
    END LOG_ACTION;

END SECURITY_PKG;
/

SHOW ERRORS PACKAGE BODY SECURITY_PKG

PROMPT
PROMPT ==========================================
PROMPT SECURITY PACKAGE VERIFICATION
PROMPT ==========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'SECURITY_PKG'
ORDER BY OBJECT_TYPE;

