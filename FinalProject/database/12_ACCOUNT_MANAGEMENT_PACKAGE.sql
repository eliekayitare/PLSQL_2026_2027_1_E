
-- ============================================================
-- NTAIMS ACCOUNT MANAGEMENT PACKAGE
-- Purpose:
-- 1. Create application user accounts.
-- 2. Assign a role to each new account.
-- 3. Activate or deactivate user accounts.
-- Only active System Administrators can perform these actions.
--
-- Passwords must be hashed by the application using Argon2id.
-- The database stores the encoded hash, never the plain password.
-- ============================================================

CREATE OR REPLACE PACKAGE NTAIMS_ACCOUNT_MGMT_PKG AS

    PROCEDURE CREATE_USER(
        P_ACTOR_USER_ID IN NUMBER,
        P_USERNAME      IN VARCHAR2,
        P_EMAIL         IN VARCHAR2,
        P_PASSWORD_HASH IN VARCHAR2,
        P_ROLE_NAME     IN VARCHAR2,
        P_NEW_USER_ID   OUT NUMBER
    );

    PROCEDURE SET_ACCOUNT_STATUS(
        P_ACTOR_USER_ID IN NUMBER,
        P_TARGET_USER_ID IN NUMBER,
        P_NEW_STATUS    IN VARCHAR2
    );

END NTAIMS_ACCOUNT_MGMT_PKG;
/

CREATE OR REPLACE PACKAGE BODY NTAIMS_ACCOUNT_MGMT_PKG AS

    PROCEDURE CREATE_USER(
        P_ACTOR_USER_ID IN NUMBER,
        P_USERNAME      IN VARCHAR2,
        P_EMAIL         IN VARCHAR2,
        P_PASSWORD_HASH IN VARCHAR2,
        P_ROLE_NAME     IN VARCHAR2,
        P_NEW_USER_ID   OUT NUMBER
    ) IS
        V_ROLE_ID ROLES.ROLE_ID%TYPE;
    BEGIN
        SAVEPOINT CREATE_ACCOUNT_SP;

        -- Only an active System Administrator can create accounts.
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_ACTOR_USER_ID,
            'SYSTEM_ADMINISTRATOR'
        );

        -- Check required information.
        IF TRIM(P_USERNAME) IS NULL
           OR TRIM(P_EMAIL) IS NULL
           OR P_PASSWORD_HASH IS NULL
           OR TRIM(P_ROLE_NAME) IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20031,
                'All account information is required.'
            );
        END IF;

        -- Accept only an encoded Argon2id password hash.
        IF SUBSTR(P_PASSWORD_HASH, 1, 10) <> '$argon2id$' THEN
            RAISE_APPLICATION_ERROR(
                -20032,
                'Password must be hashed using Argon2id.'
            );
        END IF;

        -- Find the role being assigned.
        BEGIN
            SELECT ROLE_ID
            INTO V_ROLE_ID
            FROM ROLES
            WHERE ROLE_NAME = UPPER(TRIM(P_ROLE_NAME));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20033,
                    'The requested role does not exist.'
                );
        END;

        -- Create the account.
        INSERT INTO APP_USERS (
            USERNAME,
            EMAIL,
            PASSWORD_HASH,
            ACCOUNT_STATUS,
            CREATED_AT
        )
        VALUES (
            TRIM(P_USERNAME),
            TRIM(P_EMAIL),
            P_PASSWORD_HASH,
            'ACTIVE',
            SYSTIMESTAMP
        )
        RETURNING USER_ID INTO P_NEW_USER_ID;

        -- Assign the selected role to the new account.
        INSERT INTO USER_ROLES (
            USER_ID,
            ROLE_ID,
            ASSIGNED_AT
        )
        VALUES (
            P_NEW_USER_ID,
            V_ROLE_ID,
            SYSTIMESTAMP
        );

        DBMS_OUTPUT.PUT_LINE(
            'Account created successfully. User ID: ' || P_NEW_USER_ID
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO CREATE_ACCOUNT_SP;
            RAISE_APPLICATION_ERROR(
                -20034,
                'Username or email already exists.'
            );

        WHEN OTHERS THEN
            ROLLBACK TO CREATE_ACCOUNT_SP;
            RAISE;
    END CREATE_USER;


    PROCEDURE SET_ACCOUNT_STATUS(
        P_ACTOR_USER_ID IN NUMBER,
        P_TARGET_USER_ID IN NUMBER,
        P_NEW_STATUS    IN VARCHAR2
    ) IS
    BEGIN
        SAVEPOINT CHANGE_ACCOUNT_STATUS_SP;

        -- Only an active System Administrator can change status.
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_ACTOR_USER_ID,
            'SYSTEM_ADMINISTRATOR'
        );

        IF UPPER(TRIM(P_NEW_STATUS)) NOT IN ('ACTIVE', 'INACTIVE') THEN
            RAISE_APPLICATION_ERROR(
                -20035,
                'Status must be ACTIVE or INACTIVE.'
            );
        END IF;

        UPDATE APP_USERS
        SET ACCOUNT_STATUS = UPPER(TRIM(P_NEW_STATUS))
        WHERE USER_ID = P_TARGET_USER_ID;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20036,
                'User account not found.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Account status updated successfully.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO CHANGE_ACCOUNT_STATUS_SP;
            RAISE;
    END SET_ACCOUNT_STATUS;

END NTAIMS_ACCOUNT_MGMT_PKG;
/
