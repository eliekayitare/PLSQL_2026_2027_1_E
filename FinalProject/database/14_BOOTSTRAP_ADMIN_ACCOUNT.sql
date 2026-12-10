-- ============================================================
-- NTAIMS - INITIAL ADMINISTRATOR BOOTSTRAP
-- Creates the first SYSTEM_ADMINISTRATOR account.
-- One-time setup only.
-- Replace the placeholder email and password hash before use.
-- Never commit real account credentials.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_user_id APP_USERS.USER_ID%TYPE;
    v_role_id ROLES.ROLE_ID%TYPE;
BEGIN
    SELECT ROLE_ID
    INTO v_role_id
    FROM ROLES
    WHERE ROLE_NAME = 'SYSTEM_ADMINISTRATOR';

    INSERT INTO APP_USERS (
        USERNAME,
        EMAIL,
        PASSWORD_HASH,
        ACCOUNT_STATUS,
        CREATED_AT
    )
    VALUES (
        'nta_admin',
        'admin@example.com',
        '$argon2id$REPLACE_WITH_HASH_GENERATED_LOCALLY',
        'ACTIVE',
        SYSTIMESTAMP
    )
    RETURNING USER_ID INTO v_user_id;

    INSERT INTO USER_ROLES (
        USER_ID,
        ROLE_ID,
        ASSIGNED_AT
    )
    VALUES (
        v_user_id,
        v_role_id,
        SYSTIMESTAMP
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('INITIAL ADMINISTRATOR CREATED');
    DBMS_OUTPUT.PUT_LINE('User ID: ' || v_user_id);
    DBMS_OUTPUT.PUT_LINE('Username: nta_admin');
    DBMS_OUTPUT.PUT_LINE('Role: SYSTEM_ADMINISTRATOR');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/