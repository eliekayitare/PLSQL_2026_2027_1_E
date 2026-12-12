CREATE OR REPLACE PACKAGE SM_SECURITY_PKG AS

    PROCEDURE ASSERT_ACTIVE_USER;

    PROCEDURE ASSERT_ROLE(
        P_ROLE_NAME IN VARCHAR2
    );

    PROCEDURE ASSERT_ADMIN;

    PROCEDURE ASSERT_ANALYST_OR_ADMIN;

    PROCEDURE DEACTIVATE_USER(
        P_TARGET_USER_ID IN NUMBER
    );

    PROCEDURE ASSIGN_ROLE(
        P_TARGET_USER_ID IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    );

END SM_SECURITY_PKG;
/

SHOW ERRORS PACKAGE SM_SECURITY_PKG;


CREATE OR REPLACE PACKAGE BODY SM_SECURITY_PKG AS

    ------------------------------------------------
    -- GET THE LOGGED-IN USER FROM THE SESSION
    ------------------------------------------------
    FUNCTION GET_CURRENT_USER_ID
    RETURN NUMBER
    IS
        V_CLIENT_ID VARCHAR2(64);
    BEGIN
        V_CLIENT_ID := SYS_CONTEXT(
            'USERENV',
            'CLIENT_IDENTIFIER'
        );

        IF V_CLIENT_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'No authenticated user session found.'
            );
        END IF;

        RETURN TO_NUMBER(V_CLIENT_ID);

    EXCEPTION
        WHEN VALUE_ERROR THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Invalid authenticated user identifier.'
            );
    END GET_CURRENT_USER_ID;


    ------------------------------------------------
    -- RULE 1: ONLY ACTIVE USERS CAN PERFORM ACTIONS
    ------------------------------------------------
    PROCEDURE ASSERT_ACTIVE_USER
    IS
        V_STATUS VARCHAR2(15);
        V_USER_ID NUMBER;
    BEGIN
        V_USER_ID := GET_CURRENT_USER_ID;

        SELECT ACCOUNT_STATUS
        INTO V_STATUS
        FROM SM_USERS
        WHERE USER_ID = V_USER_ID;

        IF V_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Access denied. Your account is inactive.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'Access denied. User account does not exist.'
            );
    END ASSERT_ACTIVE_USER;


    ------------------------------------------------
    -- CHECK WHETHER USER HAS A REQUIRED ROLE
    ------------------------------------------------
     
PROCEDURE ASSERT_ROLE(
    P_ROLE_NAME IN VARCHAR2
)
IS
    V_ROLE_NAME VARCHAR2(30);
    V_USER_ID NUMBER;
BEGIN
    IF P_ROLE_NAME IS NULL OR TRIM(P_ROLE_NAME) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20012,
            'A valid role name must be provided.'
        );
    END IF;

    ASSERT_ACTIVE_USER;

    V_USER_ID := GET_CURRENT_USER_ID;

    SELECT R.ROLE_NAME
    INTO V_ROLE_NAME
    FROM SM_USERS U
    JOIN SM_ROLES R
      ON R.ROLE_ID = U.ROLE_ID
    WHERE U.USER_ID = V_USER_ID;

    IF V_ROLE_NAME <> UPPER(TRIM(P_ROLE_NAME)) THEN
        RAISE_APPLICATION_ERROR(
            -20005,
            'Access denied. Required role: '
            || UPPER(TRIM(P_ROLE_NAME))
        );
    END IF;
END ASSERT_ROLE;

    ------------------------------------------------
    -- RULE 2: ADMINISTRATOR ACCESS
    ------------------------------------------------
    PROCEDURE ASSERT_ADMIN
    IS
    BEGIN
        ASSERT_ROLE('ADMIN');
    END ASSERT_ADMIN;


    ------------------------------------------------
    -- RULE 8: ANALYST OR ADMIN ACCESS
    ------------------------------------------------
        PROCEDURE ASSERT_ANALYST_OR_ADMIN
    IS
        V_ROLE_NAME VARCHAR2(30);
        V_USER_ID NUMBER;
    BEGIN
        ASSERT_ACTIVE_USER;

        V_USER_ID := GET_CURRENT_USER_ID;

        SELECT R.ROLE_NAME
        INTO V_ROLE_NAME
        FROM SM_USERS U
        JOIN SM_ROLES R
          ON R.ROLE_ID = U.ROLE_ID
        WHERE U.USER_ID = V_USER_ID;

        IF V_ROLE_NAME NOT IN ('ANALYST', 'ADMIN') THEN
            RAISE_APPLICATION_ERROR(
                -20006,
                'Access denied. Only analysts and administrators '
                || 'can access restricted reports.'
            );
        END IF;
    END ASSERT_ANALYST_OR_ADMIN;

    ------------------------------------------------
    -- RULE 2: ONLY ADMIN CAN DEACTIVATE ACCOUNTS
    ------------------------------------------------
    PROCEDURE DEACTIVATE_USER(
        P_TARGET_USER_ID IN NUMBER
    )
    IS
    BEGIN
        ASSERT_ADMIN;

        IF P_TARGET_USER_ID = GET_CURRENT_USER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20007,
                'An administrator cannot deactivate their own account.'
            );
        END IF;

        UPDATE SM_USERS
        SET ACCOUNT_STATUS = 'INACTIVE'
        WHERE USER_ID = P_TARGET_USER_ID;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20008,
                'The target user account does not exist.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'User account ' || P_TARGET_USER_ID
            || ' successfully deactivated.'
        );
    END DEACTIVATE_USER;


    ------------------------------------------------
    -- RULE 2: ONLY ADMIN CAN ASSIGN USER ROLES
    ------------------------------------------------
    PROCEDURE ASSIGN_ROLE(
        P_TARGET_USER_ID IN NUMBER,
        P_ROLE_NAME IN VARCHAR2
    )
    IS
        V_ROLE_ID NUMBER;
    BEGIN
        ASSERT_ADMIN;

        IF P_TARGET_USER_ID = GET_CURRENT_USER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20009,
                'An administrator cannot change their own role.'
            );
        END IF;

        SELECT ROLE_ID
        INTO V_ROLE_ID
        FROM SM_ROLES
        WHERE ROLE_NAME = UPPER(TRIM(P_ROLE_NAME));

        UPDATE SM_USERS
        SET ROLE_ID = V_ROLE_ID
        WHERE USER_ID = P_TARGET_USER_ID;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'The target user account does not exist.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Role successfully assigned to user '
            || P_TARGET_USER_ID
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'Invalid role or target user account.'
            );
    END ASSIGN_ROLE;

END SM_SECURITY_PKG;
/

SHOW ERRORS PACKAGE BODY SM_SECURITY_PKG;




SELECT ROLE_ID, ROLE_NAME
FROM SM_ROLES
ORDER BY ROLE_ID;



INSERT INTO SM_USERS (
    USER_ID,
    ROLE_ID,
    FULL_NAME,
    EMAIL,
    PASSWORD_HASH,
    ACCOUNT_STATUS,
    CREATED_AT
) VALUES (
    9001,
    4,
    'Test Administrator',
    'admin.test@skillmatch.local',
    'TEST_HASH_ADMIN',
    'ACTIVE',
    SYSTIMESTAMP
);

INSERT INTO SM_USERS (
    USER_ID,
    ROLE_ID,
    FULL_NAME,
    EMAIL,
    PASSWORD_HASH,
    ACCOUNT_STATUS,
    CREATED_AT
) VALUES (
    9002,
    3,
    'Test Analyst',
    'analyst.test@skillmatch.local',
    'TEST_HASH_ANALYST',
    'ACTIVE',
    SYSTIMESTAMP
);

INSERT INTO SM_USERS (
    USER_ID,
    ROLE_ID,
    FULL_NAME,
    EMAIL,
    PASSWORD_HASH,
    ACCOUNT_STATUS,
    CREATED_AT
) VALUES (
    9003,
    1,
    'Test Jobseeker',
    'jobseeker.test@skillmatch.local',
    'TEST_HASH_JOBSEEKER',
    'ACTIVE',
    SYSTIMESTAMP
);

COMMIT;

SELECT
    U.USER_ID,
    U.FULL_NAME,
    U.EMAIL,
    R.ROLE_NAME,
    U.ACCOUNT_STATUS
FROM SM_USERS U
JOIN SM_ROLES R
    ON R.ROLE_ID = U.ROLE_ID
ORDER BY U.USER_ID;





SET SERVEROUTPUT ON;

BEGIN
    DBMS_SESSION.SET_IDENTIFIER('9001');

    SM_SECURITY_PKG.ASSERT_ACTIVE_USER;
    DBMS_OUTPUT.PUT_LINE('TEST 1 PASSED: Active user accepted.');

    SM_SECURITY_PKG.ASSERT_ADMIN;
    DBMS_OUTPUT.PUT_LINE('TEST 2 PASSED: Admin access granted.');

    DBMS_SESSION.CLEAR_IDENTIFIER;
END;
/






SET SERVEROUTPUT ON;

BEGIN
    DBMS_SESSION.SET_IDENTIFIER('9002');

    SM_SECURITY_PKG.ASSERT_ACTIVE_USER;
    DBMS_OUTPUT.PUT_LINE('TEST 3 PASSED: Active analyst accepted.');

    SM_SECURITY_PKG.ASSERT_ANALYST_OR_ADMIN;
    DBMS_OUTPUT.PUT_LINE('TEST 4 PASSED: Analyst access granted.');

    BEGIN
        SM_SECURITY_PKG.ASSERT_ADMIN;
        DBMS_OUTPUT.PUT_LINE('TEST 5 FAILED: Analyst received admin access.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20005 THEN
                DBMS_OUTPUT.PUT_LINE('TEST 5 PASSED: Analyst correctly denied admin access.');
            ELSE
                RAISE;
            END IF;
    END;

    DBMS_SESSION.CLEAR_IDENTIFIER;
END;
/





SET SERVEROUTPUT ON;

BEGIN
    DBMS_SESSION.SET_IDENTIFIER('9003');

    SM_SECURITY_PKG.ASSERT_ACTIVE_USER;
    DBMS_OUTPUT.PUT_LINE('TEST 6 PASSED: Active jobseeker accepted.');

    BEGIN
        SM_SECURITY_PKG.ASSERT_ANALYST_OR_ADMIN;
        DBMS_OUTPUT.PUT_LINE('TEST 7 FAILED: Jobseeker received analyst access.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20006 THEN
                DBMS_OUTPUT.PUT_LINE('TEST 7 PASSED: Jobseeker denied analyst access.');
            ELSE
                RAISE;
            END IF;
    END;

    BEGIN
        SM_SECURITY_PKG.ASSERT_ADMIN;
        DBMS_OUTPUT.PUT_LINE('TEST 8 FAILED: Jobseeker received admin access.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20005 THEN
                DBMS_OUTPUT.PUT_LINE('TEST 8 PASSED: Jobseeker denied admin access.');
            ELSE
                RAISE;
            END IF;
    END;

    DBMS_SESSION.CLEAR_IDENTIFIER;
END;
/
