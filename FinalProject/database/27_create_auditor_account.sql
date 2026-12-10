
-- ================================================================
-- PROJECT: NTAIMS
-- FILE: 27_create_auditor_account.sql
-- PURPOSE: Create an Auditor account using the account management
--          package, if the account does not already exist.
-- DATABASE: Oracle 21c XE
-- SCHEMA: NTAIMS
-- ================================================================

SET SERVEROUTPUT ON;

-- Enter a previously generated Argon2id password hash.
-- Do not save the actual hash in this script or Git.
ACCEPT auditor_password_hash CHAR HIDE PROMPT 'Enter Argon2id password hash: '

DECLARE
    v_new_user_id NUMBER;
    v_existing_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_existing_count
    FROM APP_USERS
    WHERE USERNAME = 'nta_auditor';

    IF v_existing_count = 0 THEN

        -- Create the Auditor account through the approved package.
        -- Actor ID 1 belongs to the System Administrator.

        NTAIMS_ACCOUNT_MGMT_PKG.CREATE_USER(
            P_ACTOR_USER_ID => 1,
            P_USERNAME      => 'nta_auditor',
            P_EMAIL         => 'nta.auditor@gmail.com',
            P_PASSWORD_HASH => '&&auditor_password_hash',
            P_ROLE_NAME     => 'AUDITOR',
            P_NEW_USER_ID   => v_new_user_id
        );

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Auditor account created successfully.');
        DBMS_OUTPUT.PUT_LINE('New User ID: ' || v_new_user_id);

    ELSE

        SELECT USER_ID
        INTO v_new_user_id
        FROM APP_USERS
        WHERE USERNAME = 'nta_auditor';

        DBMS_OUTPUT.PUT_LINE('The Auditor account already exists.');
        DBMS_OUTPUT.PUT_LINE('Existing User ID: ' || v_new_user_id);
        DBMS_OUTPUT.PUT_LINE('No duplicate account was created.');

    END IF;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ACCOUNT OPERATION FAILED: ' || SQLERRM);
        RAISE;
END;
/

-- Verify the Auditor account and assigned role.
SELECT
    U.USER_ID,
    U.USERNAME,
    U.EMAIL,
    U.ACCOUNT_STATUS,
    R.ROLE_NAME
FROM APP_USERS U
JOIN USER_ROLES UR
    ON U.USER_ID = UR.USER_ID
JOIN ROLES R
    ON UR.ROLE_ID = R.ROLE_ID
WHERE U.USERNAME = 'nta_auditor';

-- Check all application role assignments.
SELECT
    R.ROLE_NAME,
    COUNT(UR.USER_ID) AS ASSIGNED_USERS
FROM ROLES R
LEFT JOIN USER_ROLES UR
    ON R.ROLE_ID = UR.ROLE_ID
GROUP BY R.ROLE_NAME
ORDER BY R.ROLE_NAME;

UNDEFINE auditor_password_hash;
