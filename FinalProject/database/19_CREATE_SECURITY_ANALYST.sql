-- ============================================================
-- NTAIMS
-- File: 19_CREATE_SECURITY_ANALYST.sql
-- Purpose: Create an active Security Analyst account.
-- Replace the placeholder email and password hash before use.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    V_NEW_USER_ID NUMBER;
BEGIN
    NTAIMS_ACCOUNT_MGMT_PKG.CREATE_USER(
        P_ACTOR_USER_ID => 1,
        P_USERNAME      => 'nta_analyst',
        P_EMAIL         => 'analyst@example.com',
        P_PASSWORD_HASH => '$argon2id$REPLACE_WITH_HASH_GENERATED_LOCALLY',
        P_ROLE_NAME     => 'SECURITY_ANALYST',
        P_NEW_USER_ID   => V_NEW_USER_ID
    );

    DBMS_OUTPUT.PUT_LINE(
        'SECURITY ANALYST CREATED. USER ID: ' || V_NEW_USER_ID
    );
END;
/