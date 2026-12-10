
-- ============================================================
-- NTAIMS USER SECURITY PACKAGE
-- File: 09_USER_SECURITY_PACKAGE.sql
-- Purpose: Validate user accounts and role permissions.
-- Schema: NTAIMS
-- ============================================================

-- 1. PACKAGE SPECIFICATION
-- Declares the procedures that other packages can use.

CREATE OR REPLACE PACKAGE NTAIMS_USER_SECURITY_PKG AS

    -- Checks whether a user account exists and is ACTIVE.
    PROCEDURE CHECK_ACTIVE_USER (
        P_USER_ID IN NUMBER
    );

    -- Checks whether a user has the required role.
    PROCEDURE CHECK_USER_ROLE (
        P_USER_ID   IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    );

END NTAIMS_USER_SECURITY_PKG;
/

-- 2. PACKAGE BODY
-- Contains the actual implementation.

CREATE OR REPLACE PACKAGE BODY NTAIMS_USER_SECURITY_PKG AS

    -- --------------------------------------------------------
    -- PROCEDURE 1: CHECK_ACTIVE_USER
    -- --------------------------------------------------------

    PROCEDURE CHECK_ACTIVE_USER (
        P_USER_ID IN NUMBER
    )
    IS
        V_ACCOUNT_STATUS APP_USERS.ACCOUNT_STATUS%TYPE;
    BEGIN
        -- Find the user's account status.
        SELECT ACCOUNT_STATUS
        INTO V_ACCOUNT_STATUS
        FROM APP_USERS
        WHERE USER_ID = P_USER_ID;

        -- Reject inactive accounts.
        IF V_ACCOUNT_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'Access denied: User account is inactive.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Access denied: User account does not exist.'
            );
    END CHECK_ACTIVE_USER;


    -- --------------------------------------------------------
    -- PROCEDURE 2: CHECK_USER_ROLE
    -- --------------------------------------------------------

    PROCEDURE CHECK_USER_ROLE (
        P_USER_ID   IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    )
    IS
        V_ROLE_COUNT NUMBER;
    BEGIN
        -- First, make sure the user account is active.
        CHECK_ACTIVE_USER(P_USER_ID);

        -- Check whether the user has the required role.
        SELECT COUNT(*)
        INTO V_ROLE_COUNT
        FROM USER_ROLES UR
        JOIN ROLES R
            ON UR.ROLE_ID = R.ROLE_ID
        WHERE UR.USER_ID = P_USER_ID
          AND R.ROLE_NAME = UPPER(TRIM(P_ROLE_NAME));

        -- Reject users without the required role.
        IF V_ROLE_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Access denied: Required role not assigned to user.'
            );
        END IF;

    END CHECK_USER_ROLE;

END NTAIMS_USER_SECURITY_PKG;
/

-- 3. DISPLAY PACKAGE COMPILATION STATUS

SELECT OBJECT_NAME,
       OBJECT_TYPE,
       STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'NTAIMS_USER_SECURITY_PKG'
ORDER BY OBJECT_TYPE;
