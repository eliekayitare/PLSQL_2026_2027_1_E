
-- =====================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 04: USER ACCESS
-- TEST: CREATE APPLICATION USER
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Administrator password: '

ACCEPT v_new_username CHAR PROMPT 'Enter new Data Officer username: '

ACCEPT v_new_password CHAR HIDE PROMPT 'Enter new Data Officer password: '

BEGIN

    -- Login as Administrator
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    -- Create a Data Officer account
    PR_CREATE_APP_USER(
        P_USERNAME  => '&v_new_username',
        P_PASSWORD  => '&v_new_password',
        P_ROLE_NAME => 'DATA OFFICER'
    );

    COMMIT;

    -- Logout
    APP_AUTH_PKG.PR_LOGOUT;

EXCEPTION
    WHEN OTHERS THEN

        ROLLBACK;

        APP_AUTH_PKG.PR_LOGOUT;

        RAISE;

END;
/

UNDEFINE v_admin_password
UNDEFINE v_new_username
UNDEFINE v_new_password

SET VERIFY ON


-- =====================================================
-- VISITRWANDA INTELLIGENCE
-- TEST: ADMINISTRATOR SELF-DEACTIVATION PROTECTION
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Administrator password: '

BEGIN

    -- 1. Login first
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    -- 2. Attempt to deactivate own account
    BEGIN

        PR_UPDATE_USER_STATUS(
            P_APP_USER_ID => 1,
            P_NEW_STATUS  => 'INACTIVE'
        );

        DBMS_OUTPUT.PUT_LINE(
            'TEST FAILED: Administrator deactivated own account.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE = -20063 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'TEST PASSED: Administrator cannot deactivate own account.'
                );
            ELSE
                RAISE;
            END IF;

    END;

    -- 3. Logout
    APP_AUTH_PKG.PR_LOGOUT;

END;
/

UNDEFINE v_admin_password
SET VERIFY ON

-- =====================================================
-- TEST: PREVENT SELF-DEACTIVATION
-- =====================================================

SET SERVEROUTPUT ON

BEGIN

    PR_UPDATE_USER_STATUS(
        P_APP_USER_ID => 1,
        P_NEW_STATUS  => 'INACTIVE'
    );

EXCEPTION
    WHEN OTHERS THEN

        IF SQLCODE = -20063 THEN
            DBMS_OUTPUT.PUT_LINE(
                'TEST PASSED: Administrator cannot deactivate own account.'
            );
        ELSE
            RAISE;
        END IF;

END;
/

-- =====================================================
-- TEST: PREVENT DEACTIVATION OF LAST ADMINISTRATOR
-- =====================================================

BEGIN

    PR_UPDATE_USER_STATUS(
        P_APP_USER_ID => 1,
        P_NEW_STATUS  => 'INACTIVE'
    );

EXCEPTION
    WHEN OTHERS THEN

        IF SQLCODE = -20064 THEN
            DBMS_OUTPUT.PUT_LINE(
                'TEST PASSED: Last active Administrator is protected.'
            );
        ELSE
            RAISE;
        END IF;

END;
/

ROLLBACK;

-- =====================================================
-- INSPECTION: CURRENT APPLICATION USERS AND ROLES
-- =====================================================

SELECT
    U.APP_USER_ID,
    U.USERNAME,
    R.ROLE_NAME,
    U.ACCOUNT_STATUS,
    U.CREATED_AT
FROM APP_USERS U
JOIN APP_ROLES R
    ON U.ROLE_ID = R.ROLE_ID
ORDER BY U.APP_USER_ID;

-- Count active administrators
SELECT
    COUNT(*) AS ACTIVE_ADMINISTRATORS
FROM APP_USERS U
JOIN APP_ROLES R
    ON U.ROLE_ID = R.ROLE_ID
WHERE R.ROLE_NAME = 'ADMINISTRATOR'
  AND U.ACCOUNT_STATUS = 'ACTIVE';

-- =====================================================
-- LOGIN AND CREATE TEMPORARY ADMINISTRATOR
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Roxane Administrator password: '
ACCEPT v_test_admin_password CHAR HIDE PROMPT 'Enter temporary password (minimum 12 characters): '

BEGIN
    -- Authenticate as the existing Administrator
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    -- Create the temporary Administrator
    PR_CREATE_APP_USER(
        P_USERNAME  => 'TEST_ADMIN',
        P_PASSWORD  => '&v_test_admin_password',
        P_ROLE_NAME => 'ADMINISTRATOR'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'TEST SETUP PASSED: Temporary Administrator created.'
    );

    APP_AUTH_PKG.PR_LOGOUT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        APP_AUTH_PKG.PR_LOGOUT;
        RAISE;
END;
/

UNDEFINE v_admin_password
UNDEFINE v_test_admin_password
SET VERIFY ON

-- =====================================================
-- VERIFY ACTIVE ADMINISTRATORS
-- =====================================================

SELECT
    U.APP_USER_ID,
    U.USERNAME,
    R.ROLE_NAME,
    U.ACCOUNT_STATUS
FROM APP_USERS U
JOIN APP_ROLES R
    ON U.ROLE_ID = R.ROLE_ID
WHERE R.ROLE_NAME = 'ADMINISTRATOR'
ORDER BY U.APP_USER_ID;

SELECT
    COUNT(*) AS ACTIVE_ADMINISTRATORS
FROM APP_USERS U
JOIN APP_ROLES R
    ON U.ROLE_ID = R.ROLE_ID
WHERE R.ROLE_NAME = 'ADMINISTRATOR'
  AND U.ACCOUNT_STATUS = 'ACTIVE';

-- =====================================================
-- TEST: DEACTIVATE SECOND ADMINISTRATOR
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Roxane Administrator password: '

BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    PR_UPDATE_USER_STATUS(
        P_APP_USER_ID => 3,
        P_NEW_STATUS  => 'INACTIVE'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'TEST PASSED: Second Administrator deactivated successfully.'
    );

    APP_AUTH_PKG.PR_LOGOUT;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        APP_AUTH_PKG.PR_LOGOUT;
        RAISE;
END;
/

UNDEFINE v_admin_password
SET VERIFY ON

-- =====================================================
-- TEST: ASSIGN AND RESTORE APPLICATION USER ROLE
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Roxane Administrator password: '

BEGIN
    -- Login as Administrator
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    -- Temporarily assign Tourism Analyst role to Isaro
    PR_ASSIGN_USER_ROLE(
        P_APP_USER_ID => 2,
        P_ROLE_NAME   => 'TOURISM ANALYST'
    );

    COMMIT;

    APP_AUTH_PKG.PR_LOGOUT;

END;
/

UNDEFINE v_admin_password
SET VERIFY ON

-- Verify the temporary role assignment
SELECT
    U.APP_USER_ID,
    U.USERNAME,
    R.ROLE_NAME,
    U.ACCOUNT_STATUS
FROM APP_USERS U
JOIN APP_ROLES R
    ON U.ROLE_ID = R.ROLE_ID
WHERE U.APP_USER_ID = 2;

-- =====================================================
-- RESTORE ISARO'S ORIGINAL ROLE
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Roxane Administrator password: '

BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    PR_ASSIGN_USER_ROLE(
        P_APP_USER_ID => 2,
        P_ROLE_NAME   => 'DATA OFFICER'
    );

    COMMIT;

    APP_AUTH_PKG.PR_LOGOUT;
END;
/

UNDEFINE v_admin_password
SET VERIFY ON

-- Verify restored role
SELECT
    U.APP_USER_ID,
    U.USERNAME,
    R.ROLE_NAME,
    U.ACCOUNT_STATUS
FROM APP_USERS U
JOIN APP_ROLES R
    ON U.ROLE_ID = R.ROLE_ID
WHERE U.APP_USER_ID = 2;

-- =====================================================
-- TEST: ASSIGN PERMISSION TO APPLICATION ROLE
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Roxane Administrator password: '

BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    PR_ASSIGN_ROLE_PERMISSION(
        P_ROLE_NAME       => 'TOURISM BUSINESS USER',
        P_PERMISSION_NAME => 'DELETE_RECORD'
    );

    COMMIT;

    APP_AUTH_PKG.PR_LOGOUT;

END;
/

UNDEFINE v_admin_password
SET VERIFY ON

-- Verify the temporary permission assignment
SELECT
    R.ROLE_NAME,
    P.PERMISSION_NAME
FROM APP_ROLE_PERMISSIONS RP
JOIN APP_ROLES R
    ON RP.ROLE_ID = R.ROLE_ID
JOIN APP_PERMISSIONS P
    ON RP.PERMISSION_ID = P.PERMISSION_ID
WHERE R.ROLE_NAME = 'TOURISM BUSINESS USER'
  AND P.PERMISSION_NAME = 'DELETE_RECORD';

-- =====================================================
-- TEST: REMOVE TEMPORARY ROLE PERMISSION
-- =====================================================

SET VERIFY OFF
SET SERVEROUTPUT ON

ACCEPT v_admin_password CHAR HIDE PROMPT 'Enter Roxane Administrator password: '

BEGIN
    APP_AUTH_PKG.PR_LOGIN(
        P_USERNAME => 'Roxane',
        P_PASSWORD => '&v_admin_password'
    );

    PR_REMOVE_ROLE_PERMISSION(
        P_ROLE_NAME       => 'TOURISM BUSINESS USER',
        P_PERMISSION_NAME => 'DELETE_RECORD'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'TEST PASSED: Temporary permission removed.'
    );

    APP_AUTH_PKG.PR_LOGOUT;

END;
/

UNDEFINE v_admin_password
SET VERIFY ON

-- Verify permission removal
SELECT
    R.ROLE_NAME,
    P.PERMISSION_NAME
FROM APP_ROLE_PERMISSIONS RP
JOIN APP_ROLES R
    ON RP.ROLE_ID = R.ROLE_ID
JOIN APP_PERMISSIONS P
    ON RP.PERMISSION_ID = P.PERMISSION_ID
WHERE R.ROLE_NAME = 'TOURISM BUSINESS USER'
ORDER BY P.PERMISSION_NAME;

