
-- ============================================================
-- PROJECT: Rwanda Elderly Care and Benefits Management System
-- REQUIREMENT 4: USERS, ROLES AND ACCESS CONTROL
-- STUDENT: Umwali Keza Kenia
-- ID: 29079
--
-- SECTION 1: USER AUTHENTICATION PACKAGE
-- Purpose: User registration, login, logout and session identity.
-- ============================================================

CREATE OR REPLACE PACKAGE RECBMS_AUTH_PKG AS

    /*
      Package: RECBMS_AUTH_PKG
      Public: Account registration, login, logout and session identity.
      Author: Umwali Keza Kenia
      ID: 29079
    */

    PROCEDURE REGISTER_USER(
        P_FULL_NAME      IN VARCHAR2,
        P_USERNAME       IN VARCHAR2,
        P_EMAIL          IN VARCHAR2,
        P_PASSWORD       IN VARCHAR2,
        P_ROLE_ID        IN NUMBER,
        P_PHONE_NUMBER   IN VARCHAR2 DEFAULT NULL,
        P_USER_ID        OUT NUMBER
    );

    PROCEDURE LOGIN_USER(
        P_USERNAME IN VARCHAR2,
        P_PASSWORD IN VARCHAR2
    );

    PROCEDURE LOGOUT_USER;

    FUNCTION GET_CURRENT_USER_ID
    RETURN NUMBER;

    FUNCTION IS_AUTHENTICATED
    RETURN BOOLEAN;

END RECBMS_AUTH_PKG;
/

CREATE OR REPLACE PACKAGE BODY RECBMS_AUTH_PKG AS

    /*
      Package: RECBMS_AUTH_PKG
      Purpose: Account registration and authentication.
      Password storage: Salted SHA-256 for coursework demonstration.
      Author: Umwali Keza Kenia
      ID: 29079
    */

    G_CURRENT_USER_ID NUMBER := NULL;
    G_CURRENT_USERNAME VARCHAR2(50) := NULL;


    FUNCTION HASH_VALUE(
        P_VALUE IN VARCHAR2
    ) RETURN VARCHAR2 IS
        V_HASH VARCHAR2(64);
    BEGIN
        EXECUTE IMMEDIATE
            'SELECT RAWTOHEX(STANDARD_HASH(:input_value, ''SHA256'')) FROM DUAL'
        INTO V_HASH
        USING P_VALUE;

        RETURN V_HASH;
    END HASH_VALUE;


    PROCEDURE REGISTER_USER(
        P_FULL_NAME      IN VARCHAR2,
        P_USERNAME       IN VARCHAR2,
        P_EMAIL          IN VARCHAR2,
        P_PASSWORD       IN VARCHAR2,
        P_ROLE_ID        IN NUMBER,
        P_PHONE_NUMBER   IN VARCHAR2,
        P_USER_ID        OUT NUMBER
    ) IS
        V_SALT           VARCHAR2(32);
        V_PASSWORD_HASH  VARCHAR2(255);
        V_ROLE_COUNT     NUMBER;
        V_USER_COUNT     NUMBER;
        V_CURRENT_ROLE   SYSTEM_USERS.ROLE_ID%TYPE;
        V_CURRENT_STATUS SYSTEM_USERS.ACCOUNT_STATUS%TYPE;
    BEGIN
        P_USER_ID := NULL;

        IF P_FULL_NAME IS NULL OR TRIM(P_FULL_NAME) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20001, 'Full name is required.');
        END IF;

        IF P_USERNAME IS NULL OR TRIM(P_USERNAME) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20002, 'Username is required.');
        END IF;

        IF P_EMAIL IS NULL
           OR INSTR(P_EMAIL, '@') <= 1
           OR INSTR(P_EMAIL, '.', INSTR(P_EMAIL, '@')) = 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'A valid email address is required.');
        END IF;

        IF P_PASSWORD IS NULL OR LENGTH(P_PASSWORD) < 8 THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'Password must contain at least 8 characters.'
            );
        END IF;

        SELECT COUNT(*)
        INTO V_ROLE_COUNT
        FROM ROLES
        WHERE ROLE_ID = P_ROLE_ID;

        IF V_ROLE_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Selected role does not exist.');
        END IF;

        SELECT COUNT(*)
        INTO V_USER_COUNT
        FROM SYSTEM_USERS;

        IF V_USER_COUNT = 0 THEN
            IF P_ROLE_ID <> 1 THEN
                RAISE_APPLICATION_ERROR(
                    -20013,
                    'The initial account must be an Administrator.'
                );
            END IF;
        ELSE
            IF G_CURRENT_USER_ID IS NULL THEN
                RAISE_APPLICATION_ERROR(
                    -20014,
                    'Login is required to register another account.'
                );
            END IF;

            BEGIN
                SELECT ROLE_ID, ACCOUNT_STATUS
                INTO V_CURRENT_ROLE, V_CURRENT_STATUS
                FROM SYSTEM_USERS
                WHERE USER_ID = G_CURRENT_USER_ID;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    G_CURRENT_USER_ID := NULL;
                    G_CURRENT_USERNAME := NULL;

                    RAISE_APPLICATION_ERROR(
                        -20015,
                        'Authenticated account no longer exists.'
                    );
            END;

            IF V_CURRENT_STATUS <> 'ACTIVE' THEN
                G_CURRENT_USER_ID := NULL;
                G_CURRENT_USERNAME := NULL;

                RAISE_APPLICATION_ERROR(
                    -20016,
                    'Inactive or suspended accounts cannot register users.'
                );
            END IF;

            IF V_CURRENT_ROLE <> 1 THEN
                RAISE_APPLICATION_ERROR(
                    -20017,
                    'Only an Administrator can register new accounts.'
                );
            END IF;
        END IF;

        V_SALT := DBMS_RANDOM.STRING('X', 32);

        V_PASSWORD_HASH :=
            V_SALT || ':' || HASH_VALUE(V_SALT || P_PASSWORD);

        INSERT INTO SYSTEM_USERS (
            ROLE_ID,
            FULL_NAME,
            USERNAME,
            EMAIL,
            PASSWORD_HASH,
            PHONE_NUMBER,
            ACCOUNT_STATUS,
            CREATED_AT
        )
        VALUES (
            P_ROLE_ID,
            TRIM(P_FULL_NAME),
            UPPER(TRIM(P_USERNAME)),
            LOWER(TRIM(P_EMAIL)),
            V_PASSWORD_HASH,
            P_PHONE_NUMBER,
            'ACTIVE',
            SYSTIMESTAMP
        )
        RETURNING USER_ID INTO P_USER_ID;

        DBMS_OUTPUT.PUT_LINE(
            'Account registered successfully. User ID: ' || P_USER_ID
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20007,
                'Username or email address is already registered.'
            );
    END REGISTER_USER;


    PROCEDURE LOGIN_USER(
        P_USERNAME IN VARCHAR2,
        P_PASSWORD IN VARCHAR2
    ) IS
        V_USER_ID       SYSTEM_USERS.USER_ID%TYPE;
        V_STATUS        SYSTEM_USERS.ACCOUNT_STATUS%TYPE;
        V_STORED_HASH   SYSTEM_USERS.PASSWORD_HASH%TYPE;
        V_SALT          VARCHAR2(32);
        V_EXPECTED_HASH VARCHAR2(64);
        V_SEPARATOR     PLS_INTEGER;
    BEGIN
        G_CURRENT_USER_ID := NULL;
        G_CURRENT_USERNAME := NULL;

        IF P_USERNAME IS NULL OR P_PASSWORD IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20008,
                'Username and password are required.'
            );
        END IF;

        SELECT
            USER_ID,
            ACCOUNT_STATUS,
            PASSWORD_HASH
        INTO
            V_USER_ID,
            V_STATUS,
            V_STORED_HASH
        FROM SYSTEM_USERS
        WHERE USERNAME = UPPER(TRIM(P_USERNAME));

        IF V_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20009,
                'Account is inactive or suspended. Access denied.'
            );
        END IF;

        V_SEPARATOR := INSTR(V_STORED_HASH, ':');

        IF V_SEPARATOR <> 33 THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'Stored password credentials are invalid.'
            );
        END IF;

        V_SALT := SUBSTR(V_STORED_HASH, 1, 32);

        V_EXPECTED_HASH := HASH_VALUE(V_SALT || P_PASSWORD);

        IF V_EXPECTED_HASH <> SUBSTR(V_STORED_HASH, 34) THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'Invalid username or password.'
            );
        END IF;

        G_CURRENT_USER_ID := V_USER_ID;
        G_CURRENT_USERNAME := UPPER(TRIM(P_USERNAME));

        DBMS_OUTPUT.PUT_LINE(
            'Login successful. Welcome ' || G_CURRENT_USERNAME
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            G_CURRENT_USER_ID := NULL;
            G_CURRENT_USERNAME := NULL;

            RAISE_APPLICATION_ERROR(
                -20012,
                'Invalid username or password.'
            );

        WHEN OTHERS THEN
            G_CURRENT_USER_ID := NULL;
            G_CURRENT_USERNAME := NULL;
            RAISE;
    END LOGIN_USER;


    PROCEDURE LOGOUT_USER IS
    BEGIN
        G_CURRENT_USER_ID := NULL;
        G_CURRENT_USERNAME := NULL;

        DBMS_OUTPUT.PUT_LINE('User logged out successfully.');
    END LOGOUT_USER;


    FUNCTION GET_CURRENT_USER_ID
    RETURN NUMBER IS
    BEGIN
        RETURN G_CURRENT_USER_ID;
    END GET_CURRENT_USER_ID;


    FUNCTION IS_AUTHENTICATED
    RETURN BOOLEAN IS
    BEGIN
        RETURN G_CURRENT_USER_ID IS NOT NULL;
    END IS_AUTHENTICATED;

END RECBMS_AUTH_PKG;
/


-- ============================================================
-- SECTION 2: RECBMS_SECURITY_PKG
-- PURPOSE: Enforce login, active-account and role checks.
-- ============================================================

CREATE OR REPLACE PACKAGE RECBMS_SECURITY_PKG AS

    PROCEDURE REQUIRE_LOGIN;

    PROCEDURE REQUIRE_ACTIVE_ACCOUNT;

    PROCEDURE REQUIRE_ROLE(
        P_REQUIRED_ROLE_ID IN NUMBER
    );

    PROCEDURE REQUIRE_ADMINISTRATOR;

    PROCEDURE REQUIRE_SOCIAL_WORKER;

    PROCEDURE REQUIRE_OLDER_PERSON;

    FUNCTION GET_CURRENT_ROLE_ID
        RETURN NUMBER;

END RECBMS_SECURITY_PKG;
/

CREATE OR REPLACE PACKAGE BODY RECBMS_SECURITY_PKG AS

    -- --------------------------------------------------------
    -- Check that a user is logged in.
    -- --------------------------------------------------------
    PROCEDURE REQUIRE_LOGIN IS
    BEGIN
        IF NOT RECBMS_AUTH_PKG.IS_AUTHENTICATED THEN
            RAISE_APPLICATION_ERROR(
                -20101,
                'Access denied. Please log in first.'
            );
        END IF;
    END REQUIRE_LOGIN;


    -- --------------------------------------------------------
    -- Check that the logged-in account is active.
    -- --------------------------------------------------------
    PROCEDURE REQUIRE_ACTIVE_ACCOUNT IS

        V_USER_ID       NUMBER;
        V_ACCOUNT_STATUS SYSTEM_USERS.ACCOUNT_STATUS%TYPE;

    BEGIN
        REQUIRE_LOGIN;

        V_USER_ID := RECBMS_AUTH_PKG.GET_CURRENT_USER_ID;

        BEGIN
            SELECT ACCOUNT_STATUS
            INTO V_ACCOUNT_STATUS
            FROM SYSTEM_USERS
            WHERE USER_ID = V_USER_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RECBMS_AUTH_PKG.LOGOUT_USER;

                RAISE_APPLICATION_ERROR(
                    -20102,
                    'Access denied. User account was not found.'
                );
        END;

        IF V_ACCOUNT_STATUS <> 'ACTIVE' THEN
            RECBMS_AUTH_PKG.LOGOUT_USER;

            RAISE_APPLICATION_ERROR(
                -20103,
                'Access denied. Your account is inactive or suspended.'
            );
        END IF;

    END REQUIRE_ACTIVE_ACCOUNT;


    -- --------------------------------------------------------
    -- Check that the logged-in user has the required role.
    -- Role IDs:
    -- 1 = ADMINISTRATOR
    -- 2 = SOCIAL_WORKER
    -- 3 = OLDER_PERSON
    -- --------------------------------------------------------
    PROCEDURE REQUIRE_ROLE(
        P_REQUIRED_ROLE_ID IN NUMBER
    ) IS

        V_CURRENT_ROLE_ID NUMBER;

    BEGIN
        IF P_REQUIRED_ROLE_ID NOT IN (1, 2, 3) THEN
            RAISE_APPLICATION_ERROR(
                -20104,
                'Invalid role specified.'
            );
        END IF;

        V_CURRENT_ROLE_ID := GET_CURRENT_ROLE_ID;

        IF V_CURRENT_ROLE_ID <> P_REQUIRED_ROLE_ID THEN
            RAISE_APPLICATION_ERROR(
                -20105,
                'Access denied. You do not have permission for this action.'
            );
        END IF;

    END REQUIRE_ROLE;


    -- --------------------------------------------------------
    -- Administrator access.
    -- --------------------------------------------------------
    PROCEDURE REQUIRE_ADMINISTRATOR IS
    BEGIN
        REQUIRE_ROLE(1);
    END REQUIRE_ADMINISTRATOR;


    -- --------------------------------------------------------
    -- Social Worker access.
    -- --------------------------------------------------------
    PROCEDURE REQUIRE_SOCIAL_WORKER IS
    BEGIN
        REQUIRE_ROLE(2);
    END REQUIRE_SOCIAL_WORKER;


    -- --------------------------------------------------------
    -- Older Person access.
    -- --------------------------------------------------------
    PROCEDURE REQUIRE_OLDER_PERSON IS
    BEGIN
        REQUIRE_ROLE(3);
    END REQUIRE_OLDER_PERSON;


    -- --------------------------------------------------------
    -- Return the role of the currently logged-in user.
    -- --------------------------------------------------------
    FUNCTION GET_CURRENT_ROLE_ID
        RETURN NUMBER
    IS

        V_USER_ID NUMBER;
        V_ROLE_ID SYSTEM_USERS.ROLE_ID%TYPE;

    BEGIN
        REQUIRE_ACTIVE_ACCOUNT;

        V_USER_ID := RECBMS_AUTH_PKG.GET_CURRENT_USER_ID;

        SELECT ROLE_ID
        INTO V_ROLE_ID
        FROM SYSTEM_USERS
        WHERE USER_ID = V_USER_ID;

        RETURN V_ROLE_ID;

    END GET_CURRENT_ROLE_ID;

END RECBMS_SECURITY_PKG;
/


-- ============================================================
-- SECTION 3: SECURED BUSINESS OPERATIONS
-- PROJECT: Rwanda Elderly Care and Benefits Management System
-- PURPOSE: Enforce authentication and role-based access
--          on the eight existing business operations.
-- ============================================================

-- ============================================================
-- PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE RECBMS_BUSINESS_PKG AS

    -- RULE 1: BENEFICIARY REGISTRATION
    PROCEDURE REGISTER_BENEFICIARY(
        P_USER_ID IN NUMBER,
        P_NATIONAL_ID IN VARCHAR2,
        P_FIRST_NAME IN VARCHAR2,
        P_LAST_NAME IN VARCHAR2,
        P_DATE_OF_BIRTH IN DATE,
        P_GENDER IN VARCHAR2,
        P_PHONE_NUMBER IN VARCHAR2,
        P_PROVINCE IN VARCHAR2,
        P_DISTRICT IN VARCHAR2,
        P_SECTOR IN VARCHAR2 DEFAULT NULL,
        P_CELL_NAME IN VARCHAR2 DEFAULT NULL,
        P_VILLAGE IN VARCHAR2 DEFAULT NULL,
        P_BENEFICIARY_ID OUT NUMBER
    );

    -- RULE 2: BENEFIT TYPE CREATION
    PROCEDURE CREATE_BENEFIT_TYPE(
        P_BENEFIT_NAME IN VARCHAR2,
        P_BENEFIT_CATEGORY IN VARCHAR2,
        P_DESCRIPTION IN VARCHAR2,
        P_BENEFIT_TYPE_ID OUT NUMBER
    );

    -- RULE 3: BENEFIT APPLICATION SUBMISSION
    PROCEDURE SUBMIT_BENEFIT_APPLICATION(
        P_BENEFICIARY_ID IN NUMBER,
        P_BENEFIT_TYPE_ID IN NUMBER,
        P_AMOUNT_REQUESTED IN NUMBER,
        P_APPLICATION_REASON IN VARCHAR2,
        P_APPLICATION_ID OUT NUMBER
    );

    -- RULE 4: APPROVE OR REJECT BENEFIT APPLICATION
    PROCEDURE DECIDE_BENEFIT_APPLICATION(
        P_APPLICATION_ID IN NUMBER,
        P_DECISION IN VARCHAR2,
        P_DECISION_REASON IN VARCHAR2
    );

    -- RULE 5: PROCESS BENEFIT PAYMENTS
    PROCEDURE PROCESS_BENEFIT_PAYMENT(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PAYMENT_AMOUNT IN NUMBER,
        P_PAYMENT_METHOD IN VARCHAR2,
        P_PAYMENT_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_PAYMENT_ID OUT NUMBER
    );

    -- RULE 6: RECORD FOOD BENEFIT USAGE
    PROCEDURE RECORD_FOOD_BENEFIT_USAGE(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PROVIDER_ID IN NUMBER,
        P_RECORDED_BY IN NUMBER,
        P_BENEFIT_DESCRIPTION IN VARCHAR2,
        P_DISCOUNT_AMOUNT IN NUMBER,
        P_USAGE_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_NOTES IN VARCHAR2,
        P_USAGE_ID OUT NUMBER
    );

    -- RULE 7: RECORD HEALTHCARE ASSISTANCE
    PROCEDURE RECORD_HEALTHCARE_ASSISTANCE(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PROVIDER_ID IN NUMBER,
        P_HANDLED_BY IN NUMBER,
        P_ASSISTANCE_DATE IN DATE,
        P_ASSISTANCE_TYPE IN VARCHAR2,
        P_SERVICE_DESCRIPTION IN VARCHAR2,
        P_ASSISTANCE_STATUS IN VARCHAR2,
        P_NOTES IN VARCHAR2,
        P_ASSISTANCE_ID OUT NUMBER
    );

    -- RULE 8: RECORD BENEFICIARY FOLLOW-UP
    PROCEDURE RECORD_BENEFICIARY_FOLLOWUP(
        P_BENEFICIARY_ID IN NUMBER,
        P_SOCIAL_WORKER_ID IN NUMBER,
        P_FOLLOWUP_DATE IN DATE,
        P_FOLLOWUP_TYPE IN VARCHAR2,
        P_OBSERVATIONS IN VARCHAR2,
        P_SUPPORT_PROVIDED IN VARCHAR2,
        P_NEXT_FOLLOWUP_DATE IN DATE,
        P_FOLLOWUP_STATUS IN VARCHAR2,
        P_FOLLOWUP_ID OUT NUMBER
    );

END RECBMS_BUSINESS_PKG;
/

SHOW ERRORS PACKAGE RECBMS_BUSINESS_PKG;


-- ============================================================
-- PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY RECBMS_BUSINESS_PKG AS

    -- ========================================================
    -- PRIVATE SECURITY PROCEDURE
    -- Purpose: Allow only active Administrators and
    --          Social Workers to perform staff operations.
    -- ========================================================

    PROCEDURE REQUIRE_STAFF_ACCESS IS
        V_ROLE_ID NUMBER;
    BEGIN
        V_ROLE_ID := RECBMS_SECURITY_PKG.GET_CURRENT_ROLE_ID;

        IF V_ROLE_ID NOT IN (1, 2) THEN
            RAISE_APPLICATION_ERROR(
                -20274,
                'Access denied. Only Administrators and Social Workers can perform this action.'
            );
        END IF;
    END REQUIRE_STAFF_ACCESS;


    -- ========================================================
    -- PRIVATE VALIDATION PROCEDURE
    -- Purpose: Check that required text values are supplied.
    -- ========================================================

    PROCEDURE VALIDATE_REQUIRED_TEXT(
        P_VALUE IN VARCHAR2,
        P_FIELD_NAME IN VARCHAR2
    ) IS
    BEGIN
        IF P_VALUE IS NULL OR TRIM(P_VALUE) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20201,
                P_FIELD_NAME || ' is required.'
            );
        END IF;
    END VALIDATE_REQUIRED_TEXT;


    -- ========================================================
    -- PRIVATE VALIDATION PROCEDURE
    -- Purpose: Ensure beneficiary is at least 60 years old.
    -- ========================================================

    PROCEDURE VALIDATE_ELDERLY_AGE(
        P_DATE_OF_BIRTH IN DATE
    ) IS
        V_AGE NUMBER;
    BEGIN
        IF P_DATE_OF_BIRTH IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20202,
                'Date of birth is required.'
            );
        END IF;

        IF P_DATE_OF_BIRTH > SYSDATE THEN
            RAISE_APPLICATION_ERROR(
                -20203,
                'Date of birth cannot be in the future.'
            );
        END IF;

        V_AGE := TRUNC(
            MONTHS_BETWEEN(
                TRUNC(SYSDATE),
                TRUNC(P_DATE_OF_BIRTH)
            ) / 12
        );

        IF V_AGE < 60 THEN
            RAISE_APPLICATION_ERROR(
                -20204,
                'Beneficiary is not eligible. Minimum required age is 60.'
            );
        END IF;
    END VALIDATE_ELDERLY_AGE;


    -- ========================================================
    -- RULE 1: BENEFICIARY REGISTRATION
    -- ========================================================

    PROCEDURE REGISTER_BENEFICIARY(
        P_USER_ID IN NUMBER,
        P_NATIONAL_ID IN VARCHAR2,
        P_FIRST_NAME IN VARCHAR2,
        P_LAST_NAME IN VARCHAR2,
        P_DATE_OF_BIRTH IN DATE,
        P_GENDER IN VARCHAR2,
        P_PHONE_NUMBER IN VARCHAR2,
        P_PROVINCE IN VARCHAR2,
        P_DISTRICT IN VARCHAR2,
        P_SECTOR IN VARCHAR2 DEFAULT NULL,
        P_CELL_NAME IN VARCHAR2 DEFAULT NULL,
        P_VILLAGE IN VARCHAR2 DEFAULT NULL,
        P_BENEFICIARY_ID OUT NUMBER
    ) IS
        V_USER_COUNT NUMBER;
        V_BENEFICIARY_COUNT NUMBER;
        V_GENDER VARCHAR2(10);
    BEGIN
            REQUIRE_STAFF_ACCESS;
        VALIDATE_REQUIRED_TEXT(P_FIRST_NAME, 'First name');
        VALIDATE_REQUIRED_TEXT(P_LAST_NAME, 'Last name');
        VALIDATE_REQUIRED_TEXT(P_GENDER, 'Gender');
        VALIDATE_REQUIRED_TEXT(P_PROVINCE, 'Province');
        VALIDATE_REQUIRED_TEXT(P_DISTRICT, 'District');

        VALIDATE_ELDERLY_AGE(P_DATE_OF_BIRTH);

        V_GENDER := UPPER(TRIM(P_GENDER));

        IF V_GENDER NOT IN ('MALE', 'FEMALE', 'OTHER') THEN
            RAISE_APPLICATION_ERROR(
                -20206,
                'Invalid gender. Use MALE, FEMALE or OTHER.'
            );
        END IF;

        IF P_NATIONAL_ID IS NOT NULL
           AND LENGTH(TRIM(P_NATIONAL_ID)) > 20 THEN
            RAISE_APPLICATION_ERROR(
                -20207,
                'National ID cannot exceed 20 characters.'
            );
        END IF;

        -- A login account is optional.
        IF P_USER_ID IS NOT NULL THEN

            SELECT COUNT(*)
            INTO V_USER_COUNT
            FROM SYSTEM_USERS
            WHERE USER_ID = P_USER_ID;

            IF V_USER_COUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20208,
                    'The supplied user account does not exist.'
                );
            END IF;

            SELECT COUNT(*)
            INTO V_BENEFICIARY_COUNT
            FROM BENEFICIARIES
            WHERE USER_ID = P_USER_ID;

            IF V_BENEFICIARY_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20209,
                    'This user account is already linked to a beneficiary.'
                );
            END IF;

        END IF;

        INSERT INTO BENEFICIARIES (
            USER_ID,
            NATIONAL_ID,
            FIRST_NAME,
            LAST_NAME,
            DATE_OF_BIRTH,
            GENDER,
            PHONE_NUMBER,
            PROVINCE,
            DISTRICT,
            SECTOR,
            CELL_NAME,
            VILLAGE,
            REGISTRATION_DATE,
            BENEFICIARY_STATUS
        )
        VALUES (
            P_USER_ID,
            TRIM(P_NATIONAL_ID),
            INITCAP(TRIM(P_FIRST_NAME)),
            INITCAP(TRIM(P_LAST_NAME)),
            P_DATE_OF_BIRTH,
            V_GENDER,
            TRIM(P_PHONE_NUMBER),
            INITCAP(TRIM(P_PROVINCE)),
            INITCAP(TRIM(P_DISTRICT)),
            INITCAP(TRIM(P_SECTOR)),
            INITCAP(TRIM(P_CELL_NAME)),
            INITCAP(TRIM(P_VILLAGE)),
            SYSDATE,
            'ACTIVE'
        )
        RETURNING BENEFICIARY_ID INTO P_BENEFICIARY_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Beneficiary registered successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'BENEFICIARY ID: ' || P_BENEFICIARY_ID
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20210,
                'Registration failed. National ID or another unique value is already registered.'
            );
    END REGISTER_BENEFICIARY;


    -- ========================================================
    -- RULE 2: BENEFIT TYPE CREATION
    -- ========================================================

    PROCEDURE CREATE_BENEFIT_TYPE(
        P_BENEFIT_NAME IN VARCHAR2,
        P_BENEFIT_CATEGORY IN VARCHAR2,
        P_DESCRIPTION IN VARCHAR2,
        P_BENEFIT_TYPE_ID OUT NUMBER
    ) IS
        V_CATEGORY VARCHAR2(30);
    BEGIN
            RECBMS_SECURITY_PKG.REQUIRE_ADMINISTRATOR;
        VALIDATE_REQUIRED_TEXT(
            P_BENEFIT_NAME,
            'Benefit name'
        );

        VALIDATE_REQUIRED_TEXT(
            P_BENEFIT_CATEGORY,
            'Benefit category'
        );

        V_CATEGORY := UPPER(TRIM(P_BENEFIT_CATEGORY));

        IF V_CATEGORY NOT IN (
            'FINANCIAL',
            'FOOD',
            'HEALTHCARE'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20211,
                'Invalid category. Use FINANCIAL, FOOD or HEALTHCARE.'
            );
        END IF;

        INSERT INTO BENEFIT_TYPES (
            BENEFIT_NAME,
            BENEFIT_CATEGORY,
            DESCRIPTION,
            IS_ACTIVE,
            CREATED_AT
        )
        VALUES (
            INITCAP(TRIM(P_BENEFIT_NAME)),
            V_CATEGORY,
            TRIM(P_DESCRIPTION),
            'Y',
            SYSTIMESTAMP
        )
        RETURNING BENEFIT_TYPE_ID INTO P_BENEFIT_TYPE_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Benefit type created successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'BENEFIT TYPE ID: ' || P_BENEFIT_TYPE_ID
        );

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20212,
                'This benefit name already exists.'
            );
    END CREATE_BENEFIT_TYPE;


    -- ========================================================
    -- RULE 3: BENEFIT APPLICATION SUBMISSION
    -- ========================================================

    PROCEDURE SUBMIT_BENEFIT_APPLICATION(
        P_BENEFICIARY_ID IN NUMBER,
        P_BENEFIT_TYPE_ID IN NUMBER,
        P_AMOUNT_REQUESTED IN NUMBER,
        P_APPLICATION_REASON IN VARCHAR2,
        P_APPLICATION_ID OUT NUMBER
    ) IS
        V_DATE_OF_BIRTH BENEFICIARIES.DATE_OF_BIRTH%TYPE;
        V_BENEFICIARY_STATUS BENEFICIARIES.BENEFICIARY_STATUS%TYPE;
        V_BENEFIT_ACTIVE BENEFIT_TYPES.IS_ACTIVE%TYPE;
    BEGIN
            REQUIRE_STAFF_ACCESS;
        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20213,
                'Beneficiary ID is required.'
            );
        END IF;

        BEGIN
            SELECT DATE_OF_BIRTH, BENEFICIARY_STATUS
            INTO V_DATE_OF_BIRTH, V_BENEFICIARY_STATUS
            FROM BENEFICIARIES
            WHERE BENEFICIARY_ID = P_BENEFICIARY_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20214,
                    'Beneficiary does not exist.'
                );
        END;

        IF UPPER(TRIM(V_BENEFICIARY_STATUS)) <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20215,
                'Application rejected. Beneficiary is not active.'
            );
        END IF;

        VALIDATE_ELDERLY_AGE(V_DATE_OF_BIRTH);

        IF P_BENEFIT_TYPE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20216,
                'Benefit type ID is required.'
            );
        END IF;

        BEGIN
            SELECT IS_ACTIVE
            INTO V_BENEFIT_ACTIVE
            FROM BENEFIT_TYPES
            WHERE BENEFIT_TYPE_ID = P_BENEFIT_TYPE_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20217,
                    'The requested benefit type does not exist.'
                );
        END;

        IF UPPER(TRIM(V_BENEFIT_ACTIVE)) <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                -20218,
                'Application rejected. This benefit type is inactive.'
            );
        END IF;

        IF P_AMOUNT_REQUESTED < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20219,
                'Requested amount cannot be negative.'
            );
        END IF;

        INSERT INTO BENEFIT_APPLICATIONS (
            BENEFICIARY_ID,
            BENEFIT_TYPE_ID,
            APPLICATION_STATUS,
            AMOUNT_REQUESTED,
            APPLICATION_REASON
        )
        VALUES (
            P_BENEFICIARY_ID,
            P_BENEFIT_TYPE_ID,
            'PENDING',
            P_AMOUNT_REQUESTED,
            TRIM(P_APPLICATION_REASON)
        )
        RETURNING APPLICATION_ID INTO P_APPLICATION_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Benefit application submitted successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'APPLICATION ID: ' || P_APPLICATION_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'APPLICATION STATUS: PENDING'
        );

    END SUBMIT_BENEFIT_APPLICATION;


    -- ========================================================
    -- RULE 4: APPROVE OR REJECT BENEFIT APPLICATION
    -- ========================================================

    PROCEDURE DECIDE_BENEFIT_APPLICATION(
        P_APPLICATION_ID IN NUMBER,
        P_DECISION IN VARCHAR2,
        P_DECISION_REASON IN VARCHAR2
    ) IS
        V_CURRENT_STATUS BENEFIT_APPLICATIONS.APPLICATION_STATUS%TYPE;
        V_DECISION VARCHAR2(20);
    BEGIN
            REQUIRE_STAFF_ACCESS;
        IF P_APPLICATION_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20220,
                'Application ID is required.'
            );
        END IF;

        BEGIN
            SELECT APPLICATION_STATUS
            INTO V_CURRENT_STATUS
            FROM BENEFIT_APPLICATIONS
            WHERE APPLICATION_ID = P_APPLICATION_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20221,
                    'Benefit application does not exist.'
                );
        END;

        IF UPPER(TRIM(V_CURRENT_STATUS)) <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                -20222,
                'Only pending applications can be approved or rejected.'
            );
        END IF;

        V_DECISION := UPPER(TRIM(P_DECISION));

        IF V_DECISION NOT IN ('APPROVED', 'REJECTED') THEN
            RAISE_APPLICATION_ERROR(
                -20223,
                'Invalid decision. Use APPROVED or REJECTED.'
            );
        END IF;

        VALIDATE_REQUIRED_TEXT(
            P_DECISION_REASON,
            'Decision reason'
        );

        UPDATE BENEFIT_APPLICATIONS
        SET APPLICATION_STATUS = V_DECISION,
            DECISION_DATE = SYSDATE,
            DECISION_REASON = TRIM(P_DECISION_REASON)
        WHERE APPLICATION_ID = P_APPLICATION_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Benefit application decision recorded.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'APPLICATION ID: ' || P_APPLICATION_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'DECISION: ' || V_DECISION
        );

        DBMS_OUTPUT.PUT_LINE(
            'DECISION DATE: ' ||
            TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS')
        );

    END DECIDE_BENEFIT_APPLICATION;


    -- ========================================================
    -- RULE 5: PROCESS BENEFIT PAYMENTS
    -- ========================================================

    PROCEDURE PROCESS_BENEFIT_PAYMENT(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PAYMENT_AMOUNT IN NUMBER,
        P_PAYMENT_METHOD IN VARCHAR2,
        P_PAYMENT_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_PAYMENT_ID OUT NUMBER
    ) IS
        V_APPLICATION_STATUS BENEFIT_APPLICATIONS.APPLICATION_STATUS%TYPE;
        V_APPLICATION_BENEFICIARY BENEFIT_APPLICATIONS.BENEFICIARY_ID%TYPE;
        V_AMOUNT_REQUESTED BENEFIT_APPLICATIONS.AMOUNT_REQUESTED%TYPE;
        V_TOTAL_COMPLETED NUMBER := 0;
        V_COUNT NUMBER;
        V_PAYMENT_METHOD VARCHAR2(30);
        V_PAYMENT_STATUS VARCHAR2(30);
    BEGIN
            REQUIRE_STAFF_ACCESS;
        IF P_APPLICATION_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20224,
                'Application ID is required for payment.'
            );
        END IF;

        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20225,
                'Beneficiary ID is required for payment.'
            );
        END IF;

        IF P_PAYMENT_AMOUNT IS NULL OR P_PAYMENT_AMOUNT <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20226,
                'Payment amount must be greater than zero.'
            );
        END IF;

        BEGIN
            SELECT APPLICATION_STATUS, BENEFICIARY_ID, AMOUNT_REQUESTED
            INTO V_APPLICATION_STATUS,
                 V_APPLICATION_BENEFICIARY,
                 V_AMOUNT_REQUESTED
            FROM BENEFIT_APPLICATIONS
            WHERE APPLICATION_ID = P_APPLICATION_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20227,
                    'Benefit application does not exist.'
                );
        END;

        IF V_APPLICATION_STATUS <> 'APPROVED' THEN
            RAISE_APPLICATION_ERROR(
                -20228,
                'Only approved applications can receive payments.'
            );
        END IF;

        IF P_BENEFICIARY_ID <> V_APPLICATION_BENEFICIARY THEN
            RAISE_APPLICATION_ERROR(
                -20229,
                'Beneficiary does not match the application.'
            );
        END IF;

        V_PAYMENT_METHOD := UPPER(TRIM(P_PAYMENT_METHOD));

        IF V_PAYMENT_METHOD IS NULL
           OR V_PAYMENT_METHOD NOT IN (
               'BANK_TRANSFER',
               'MOBILE_MONEY',
               'CASH'
           ) THEN
            RAISE_APPLICATION_ERROR(
                -20230,
                'Invalid payment method.'
            );
        END IF;

        V_PAYMENT_STATUS := UPPER(TRIM(P_PAYMENT_STATUS));

        IF V_PAYMENT_STATUS IS NULL
           OR V_PAYMENT_STATUS NOT IN (
               'PENDING',
               'COMPLETED',
               'FAILED',
               'CANCELLED'
           ) THEN
            RAISE_APPLICATION_ERROR(
                -20231,
                'Invalid payment status.'
            );
        END IF;

        IF P_TRANSACTION_REFERENCE IS NOT NULL THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM BENEFIT_PAYMENTS
            WHERE TRANSACTION_REFERENCE = TRIM(P_TRANSACTION_REFERENCE);

            IF V_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20232,
                    'Transaction reference already exists.'
                );
            END IF;
        END IF;

        IF V_AMOUNT_REQUESTED IS NOT NULL THEN
            SELECT NVL(SUM(PAYMENT_AMOUNT), 0)
            INTO V_TOTAL_COMPLETED
            FROM BENEFIT_PAYMENTS
            WHERE APPLICATION_ID = P_APPLICATION_ID
              AND PAYMENT_STATUS = 'COMPLETED';

            IF V_PAYMENT_STATUS = 'COMPLETED'
               AND V_TOTAL_COMPLETED + P_PAYMENT_AMOUNT > V_AMOUNT_REQUESTED THEN
                RAISE_APPLICATION_ERROR(
                    -20233,
                    'Completed payments cannot exceed the requested amount.'
                );
            END IF;
        END IF;

        INSERT INTO BENEFIT_PAYMENTS (
            APPLICATION_ID,
            BENEFICIARY_ID,
            PAYMENT_AMOUNT,
            PAYMENT_DATE,
            PAYMENT_METHOD,
            PAYMENT_STATUS,
            TRANSACTION_REFERENCE,
            RECORDED_AT
        )
        VALUES (
            P_APPLICATION_ID,
            P_BENEFICIARY_ID,
            P_PAYMENT_AMOUNT,
            SYSDATE,
            V_PAYMENT_METHOD,
            V_PAYMENT_STATUS,
            TRIM(P_TRANSACTION_REFERENCE),
            SYSTIMESTAMP
        )
        RETURNING PAYMENT_ID INTO P_PAYMENT_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Benefit payment recorded.'
        );

        DBMS_OUTPUT.PUT_LINE('PAYMENT ID: ' || P_PAYMENT_ID);
        DBMS_OUTPUT.PUT_LINE('APPLICATION ID: ' || P_APPLICATION_ID);
        DBMS_OUTPUT.PUT_LINE('PAYMENT AMOUNT: ' || P_PAYMENT_AMOUNT || ' RWF');
        DBMS_OUTPUT.PUT_LINE('PAYMENT STATUS: ' || V_PAYMENT_STATUS);

    END PROCESS_BENEFIT_PAYMENT;


    -- ========================================================
    -- RULE 6: RECORD FOOD BENEFIT USAGE
    -- ========================================================

    PROCEDURE RECORD_FOOD_BENEFIT_USAGE(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PROVIDER_ID IN NUMBER,
        P_RECORDED_BY IN NUMBER,
        P_BENEFIT_DESCRIPTION IN VARCHAR2,
        P_DISCOUNT_AMOUNT IN NUMBER,
        P_USAGE_STATUS IN VARCHAR2,
        P_TRANSACTION_REFERENCE IN VARCHAR2,
        P_NOTES IN VARCHAR2,
        P_USAGE_ID OUT NUMBER
    ) IS
        V_APPLICATION_STATUS BENEFIT_APPLICATIONS.APPLICATION_STATUS%TYPE;
        V_APPLICATION_BENEFICIARY BENEFIT_APPLICATIONS.BENEFICIARY_ID%TYPE;
        V_BENEFIT_CATEGORY BENEFIT_TYPES.BENEFIT_CATEGORY%TYPE;
        V_BENEFICIARY_STATUS BENEFICIARIES.BENEFICIARY_STATUS%TYPE;
        V_DATE_OF_BIRTH BENEFICIARIES.DATE_OF_BIRTH%TYPE;
        V_PROVIDER_STATUS SERVICE_PROVIDERS.PROVIDER_STATUS%TYPE;
        V_USAGE_STATUS BENEFIT_USAGE.USAGE_STATUS%TYPE;
        V_REFERENCE_COUNT NUMBER;
       BEGIN
        REQUIRE_STAFF_ACCESS;

        IF P_RECORDED_BY IS NULL
           OR P_RECORDED_BY <> RECBMS_AUTH_PKG.GET_CURRENT_USER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20275,
                'Access denied. You can only record food usage under your own user account.'
            );
        END IF;

        IF P_APPLICATION_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20234,
                'Application ID is required.'
            );
        END IF;

        BEGIN
            SELECT
                A.APPLICATION_STATUS,
                A.BENEFICIARY_ID,
                T.BENEFIT_CATEGORY
            INTO
                V_APPLICATION_STATUS,
                V_APPLICATION_BENEFICIARY,
                V_BENEFIT_CATEGORY
            FROM BENEFIT_APPLICATIONS A
            JOIN BENEFIT_TYPES T
                ON A.BENEFIT_TYPE_ID = T.BENEFIT_TYPE_ID
            WHERE A.APPLICATION_ID = P_APPLICATION_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20235,
                    'Application does not exist.'
                );
        END;

        IF V_APPLICATION_STATUS <> 'APPROVED' THEN
            RAISE_APPLICATION_ERROR(
                -20236,
                'Food usage requires an approved application.'
            );
        END IF;

        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20237,
                'Beneficiary ID is required.'
            );
        END IF;

        IF V_APPLICATION_BENEFICIARY <> P_BENEFICIARY_ID THEN
            RAISE_APPLICATION_ERROR(
                -20238,
                'Beneficiary does not match the application.'
            );
        END IF;

        IF V_BENEFIT_CATEGORY <> 'FOOD' THEN
            RAISE_APPLICATION_ERROR(
                -20239,
                'Only FOOD benefit applications can record food usage.'
            );
        END IF;

        BEGIN
            SELECT BENEFICIARY_STATUS, DATE_OF_BIRTH
            INTO V_BENEFICIARY_STATUS, V_DATE_OF_BIRTH
            FROM BENEFICIARIES
            WHERE BENEFICIARY_ID = P_BENEFICIARY_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20240,
                    'Beneficiary does not exist.'
                );
        END;

        IF V_BENEFICIARY_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20241,
                'Beneficiary is not active.'
            );
        END IF;

        VALIDATE_ELDERLY_AGE(V_DATE_OF_BIRTH);

        IF P_PROVIDER_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20242,
                'Service provider ID is required.'
            );
        END IF;

        BEGIN
            SELECT PROVIDER_STATUS
            INTO V_PROVIDER_STATUS
            FROM SERVICE_PROVIDERS
            WHERE PROVIDER_ID = P_PROVIDER_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20243,
                    'Service provider does not exist.'
                );
        END;

        IF V_PROVIDER_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20244,
                'Service provider is not active.'
            );
        END IF;

        VALIDATE_REQUIRED_TEXT(
            P_BENEFIT_DESCRIPTION,
            'Benefit description'
        );

        IF P_DISCOUNT_AMOUNT < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20245,
                'Discount amount cannot be negative.'
            );
        END IF;

        V_USAGE_STATUS := UPPER(TRIM(P_USAGE_STATUS));

        IF V_USAGE_STATUS IS NULL
           OR V_USAGE_STATUS NOT IN ('USED', 'CANCELLED') THEN
            RAISE_APPLICATION_ERROR(
                -20246,
                'Invalid usage status. Use USED or CANCELLED.'
            );
        END IF;

        IF P_TRANSACTION_REFERENCE IS NOT NULL THEN
            SELECT COUNT(*)
            INTO V_REFERENCE_COUNT
            FROM BENEFIT_USAGE
            WHERE TRANSACTION_REFERENCE = TRIM(P_TRANSACTION_REFERENCE);

            IF V_REFERENCE_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20247,
                    'Usage transaction reference already exists.'
                );
            END IF;
        END IF;

        INSERT INTO BENEFIT_USAGE (
            APPLICATION_ID,
            BENEFICIARY_ID,
            PROVIDER_ID,
            RECORDED_BY,
            USAGE_DATE,
            BENEFIT_DESCRIPTION,
            DISCOUNT_AMOUNT,
            USAGE_STATUS,
            TRANSACTION_REFERENCE,
            NOTES,
            RECORDED_AT
        )
        VALUES (
            P_APPLICATION_ID,
            P_BENEFICIARY_ID,
            P_PROVIDER_ID,
            P_RECORDED_BY,
            SYSDATE,
            TRIM(P_BENEFIT_DESCRIPTION),
            P_DISCOUNT_AMOUNT,
            V_USAGE_STATUS,
            TRIM(P_TRANSACTION_REFERENCE),
            P_NOTES,
            SYSTIMESTAMP
        )
        RETURNING USAGE_ID INTO P_USAGE_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Food benefit usage recorded.'
        );

        DBMS_OUTPUT.PUT_LINE('USAGE ID: ' || P_USAGE_ID);
        DBMS_OUTPUT.PUT_LINE('APPLICATION ID: ' || P_APPLICATION_ID);
        DBMS_OUTPUT.PUT_LINE('BENEFICIARY ID: ' || P_BENEFICIARY_ID);
        DBMS_OUTPUT.PUT_LINE('PROVIDER ID: ' || P_PROVIDER_ID);
        DBMS_OUTPUT.PUT_LINE('USAGE STATUS: ' || V_USAGE_STATUS);

    END RECORD_FOOD_BENEFIT_USAGE;


    -- ========================================================
    -- RULE 7: RECORD HEALTHCARE ASSISTANCE
    --
    -- Business rules:
    -- R7.1: Application ID is required and must exist.
    -- R7.2: Application must be APPROVED.
    -- R7.3: Application must belong to the specified beneficiary.
    -- R7.4: Application must be for a HEALTHCARE benefit.
    -- R7.5: Beneficiary must exist and be ACTIVE.
    -- R7.6: Beneficiary must be at least 60 years old.
    -- R7.7: Service provider must exist and be ACTIVE.
    -- R7.8: Handler must be an existing system user.
    -- R7.9: Assistance date and type are required.
    -- R7.10: Assistance type must be an approved type.
    -- R7.11: Assistance status must be valid.
    -- ========================================================

    PROCEDURE RECORD_HEALTHCARE_ASSISTANCE(
        P_APPLICATION_ID IN NUMBER,
        P_BENEFICIARY_ID IN NUMBER,
        P_PROVIDER_ID IN NUMBER,
        P_HANDLED_BY IN NUMBER,
        P_ASSISTANCE_DATE IN DATE,
        P_ASSISTANCE_TYPE IN VARCHAR2,
        P_SERVICE_DESCRIPTION IN VARCHAR2,
        P_ASSISTANCE_STATUS IN VARCHAR2,
        P_NOTES IN VARCHAR2,
        P_ASSISTANCE_ID OUT NUMBER
    ) IS
        V_APPLICATION_STATUS BENEFIT_APPLICATIONS.APPLICATION_STATUS%TYPE;
        V_APPLICATION_BENEFICIARY BENEFIT_APPLICATIONS.BENEFICIARY_ID%TYPE;
        V_BENEFIT_CATEGORY BENEFIT_TYPES.BENEFIT_CATEGORY%TYPE;
        V_BENEFICIARY_STATUS BENEFICIARIES.BENEFICIARY_STATUS%TYPE;
        V_DATE_OF_BIRTH BENEFICIARIES.DATE_OF_BIRTH%TYPE;
        V_PROVIDER_STATUS SERVICE_PROVIDERS.PROVIDER_STATUS%TYPE;
        V_USER_COUNT NUMBER;
        V_ASSISTANCE_TYPE VARCHAR2(100);
        V_ASSISTANCE_STATUS VARCHAR2(30);
    BEGIN
            REQUIRE_STAFF_ACCESS;

        IF P_HANDLED_BY IS NULL
           OR P_HANDLED_BY <> RECBMS_AUTH_PKG.GET_CURRENT_USER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20276,
                'Access denied. You can only record healthcare assistance under your own user account.'
            );
        END IF;

        -- R7.1: Check that the application ID is supplied.
        IF P_APPLICATION_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20248,
                'Application ID is required.'
            );
        END IF;

        -- R7.2: Check that the application exists.
        BEGIN
            SELECT
                A.APPLICATION_STATUS,
                A.BENEFICIARY_ID,
                T.BENEFIT_CATEGORY
            INTO
                V_APPLICATION_STATUS,
                V_APPLICATION_BENEFICIARY,
                V_BENEFIT_CATEGORY
            FROM BENEFIT_APPLICATIONS A
            JOIN BENEFIT_TYPES T
                ON A.BENEFIT_TYPE_ID = T.BENEFIT_TYPE_ID
            WHERE A.APPLICATION_ID = P_APPLICATION_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20249,
                    'Healthcare benefit application does not exist.'
                );
        END;

        -- R7.3: Only approved applications can receive assistance.
        IF V_APPLICATION_STATUS <> 'APPROVED' THEN
            RAISE_APPLICATION_ERROR(
                -20250,
                'Healthcare assistance requires an approved application.'
            );
        END IF;

        -- R7.4: Beneficiary ID is required.
        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20251,
                'Beneficiary ID is required.'
            );
        END IF;

        -- R7.5: Application must belong to the specified beneficiary.
        IF V_APPLICATION_BENEFICIARY <> P_BENEFICIARY_ID THEN
            RAISE_APPLICATION_ERROR(
                -20252,
                'Beneficiary does not match the application.'
            );
        END IF;

        -- R7.6: Application must be for healthcare.
        IF V_BENEFIT_CATEGORY <> 'HEALTHCARE' THEN
            RAISE_APPLICATION_ERROR(
                -20253,
                'Only HEALTHCARE benefit applications can record healthcare assistance.'
            );
        END IF;

        -- R7.7: Beneficiary must exist.
        BEGIN
            SELECT BENEFICIARY_STATUS, DATE_OF_BIRTH
            INTO V_BENEFICIARY_STATUS, V_DATE_OF_BIRTH
            FROM BENEFICIARIES
            WHERE BENEFICIARY_ID = P_BENEFICIARY_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20254,
                    'Beneficiary does not exist.'
                );
        END;

        -- R7.8: Beneficiary must be active.
        IF V_BENEFICIARY_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20255,
                'Beneficiary is not active.'
            );
        END IF;

        -- R7.9: Beneficiary must be at least 60 years old.
        VALIDATE_ELDERLY_AGE(V_DATE_OF_BIRTH);

        -- R7.10: Provider ID is required.
        IF P_PROVIDER_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20256,
                'Healthcare service provider ID is required.'
            );
        END IF;

        -- R7.11: Provider must exist.
        BEGIN
            SELECT PROVIDER_STATUS
            INTO V_PROVIDER_STATUS
            FROM SERVICE_PROVIDERS
            WHERE PROVIDER_ID = P_PROVIDER_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20257,
                    'Healthcare service provider does not exist.'
                );
        END;

        -- R7.12: Provider must be active.
        IF V_PROVIDER_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20258,
                'Healthcare service provider is not active.'
            );
        END IF;

        -- R7.13: Handler ID is required.
        IF P_HANDLED_BY IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20260,
                'Healthcare assistance handler ID is required.'
            );
        END IF;

        -- R7.14: Handler must be an existing system user.
        SELECT COUNT(*)
        INTO V_USER_COUNT
        FROM SYSTEM_USERS
        WHERE USER_ID = P_HANDLED_BY;

        IF V_USER_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20261,
                'The specified healthcare assistance handler does not exist.'
            );
        END IF;

        -- R7.15: Assistance date is required.
        IF P_ASSISTANCE_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20262,
                'Healthcare assistance date is required.'
            );
        END IF;

        -- R7.16: Assistance type is required and must be valid.
        VALIDATE_REQUIRED_TEXT(
            P_ASSISTANCE_TYPE,
            'Healthcare assistance type'
        );

        V_ASSISTANCE_TYPE := UPPER(TRIM(P_ASSISTANCE_TYPE));

        IF V_ASSISTANCE_TYPE NOT IN (
            'MEDICAL CONSULTATION',
            'MEDICAL EQUIPMENT SUPPORT',
            'MEDICAL EXPENSE SUPPORT',
            'PRESCRIPTION MEDICINE SUPPORT'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20263,
                'Invalid healthcare assistance type.'
            );
        END IF;

        -- R7.17: Assistance status must be valid.
        V_ASSISTANCE_STATUS := UPPER(TRIM(P_ASSISTANCE_STATUS));

        IF V_ASSISTANCE_STATUS IS NULL
           OR V_ASSISTANCE_STATUS NOT IN (
               'SCHEDULED',
               'PROVIDED',
               'CANCELLED'
           ) THEN
            RAISE_APPLICATION_ERROR(
                -20265,
                'Invalid assistance status. Use SCHEDULED, PROVIDED or CANCELLED.'
            );
        END IF;

        -- R7.18: Record healthcare assistance.
        INSERT INTO HEALTHCARE_ASSISTANCE (
            BENEFICIARY_ID,
            PROVIDER_ID,
            APPLICATION_ID,
            HANDLED_BY,
            ASSISTANCE_DATE,
            ASSISTANCE_TYPE,
            SERVICE_DESCRIPTION,
            ASSISTANCE_STATUS,
            NOTES
        )
        VALUES (
            P_BENEFICIARY_ID,
            P_PROVIDER_ID,
            P_APPLICATION_ID,
            P_HANDLED_BY,
            P_ASSISTANCE_DATE,
            V_ASSISTANCE_TYPE,
            TRIM(P_SERVICE_DESCRIPTION),
            V_ASSISTANCE_STATUS,
            P_NOTES
        )
        RETURNING ASSISTANCE_ID INTO P_ASSISTANCE_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Healthcare assistance recorded.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'ASSISTANCE ID: ' || P_ASSISTANCE_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'BENEFICIARY ID: ' || P_BENEFICIARY_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'APPLICATION ID: ' || P_APPLICATION_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'ASSISTANCE TYPE: ' || V_ASSISTANCE_TYPE
        );

        DBMS_OUTPUT.PUT_LINE(
            'ASSISTANCE STATUS: ' || V_ASSISTANCE_STATUS
        );

    END RECORD_HEALTHCARE_ASSISTANCE;


    -- ========================================================
    -- RULE 8: RECORD BENEFICIARY FOLLOW-UP
    --
    -- Business rules:
    -- R8.1: Beneficiary must exist.
    -- R8.2: Beneficiary must be ACTIVE.
    -- R8.3: Beneficiary must be at least 60 years old.
    -- R8.4: Social Worker ID is required and must exist.
    -- R8.5: Follow-up date is required.
    -- R8.6: Follow-up type must be valid.
    -- R8.7: Follow-up status must be valid.
    -- R8.8: Follow-up details are recorded.
    -- ========================================================

    PROCEDURE RECORD_BENEFICIARY_FOLLOWUP(
        P_BENEFICIARY_ID IN NUMBER,
        P_SOCIAL_WORKER_ID IN NUMBER,
        P_FOLLOWUP_DATE IN DATE,
        P_FOLLOWUP_TYPE IN VARCHAR2,
        P_OBSERVATIONS IN VARCHAR2,
        P_SUPPORT_PROVIDED IN VARCHAR2,
        P_NEXT_FOLLOWUP_DATE IN DATE,
        P_FOLLOWUP_STATUS IN VARCHAR2,
        P_FOLLOWUP_ID OUT NUMBER
    ) IS
        V_BENEFICIARY_STATUS BENEFICIARIES.BENEFICIARY_STATUS%TYPE;
        V_DATE_OF_BIRTH BENEFICIARIES.DATE_OF_BIRTH%TYPE;
        V_USER_COUNT NUMBER;
        V_FOLLOWUP_TYPE VARCHAR2(30);
        V_FOLLOWUP_STATUS VARCHAR2(30);
    BEGIN
            RECBMS_SECURITY_PKG.REQUIRE_SOCIAL_WORKER;

        IF P_SOCIAL_WORKER_ID IS NULL
           OR P_SOCIAL_WORKER_ID <> RECBMS_AUTH_PKG.GET_CURRENT_USER_ID THEN
            RAISE_APPLICATION_ERROR(
                -20277,
                'Access denied. You can only record follow-ups under your own Social Worker account.'
            );
        END IF;
        
        -- R8.1: Beneficiary ID is required.
        IF P_BENEFICIARY_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20266,
                'Beneficiary ID is required.'
            );
        END IF;

        -- R8.2: Beneficiary must exist.
        BEGIN
            SELECT BENEFICIARY_STATUS, DATE_OF_BIRTH
            INTO V_BENEFICIARY_STATUS, V_DATE_OF_BIRTH
            FROM BENEFICIARIES
            WHERE BENEFICIARY_ID = P_BENEFICIARY_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20267,
                    'Beneficiary does not exist.'
                );
        END;

        -- R8.3: Beneficiary must be active.
        IF V_BENEFICIARY_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20268,
                'Follow-up cannot be recorded for an inactive beneficiary.'
            );
        END IF;

        -- R8.4: Beneficiary must be at least 60 years old.
        VALIDATE_ELDERLY_AGE(V_DATE_OF_BIRTH);

        -- R8.5: Social Worker ID is required.
        IF P_SOCIAL_WORKER_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20269,
                'Social Worker ID is required.'
            );
        END IF;

        -- R8.6: Social Worker account must exist.
        SELECT COUNT(*)
        INTO V_USER_COUNT
        FROM SYSTEM_USERS
        WHERE USER_ID = P_SOCIAL_WORKER_ID;

        IF V_USER_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20270,
                'The specified Social Worker does not exist.'
            );
        END IF;

        -- R8.7: Follow-up date is required.
        IF P_FOLLOWUP_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20271,
                'Follow-up date is required.'
            );
        END IF;

        -- R8.8: Validate follow-up type.
        V_FOLLOWUP_TYPE := UPPER(TRIM(P_FOLLOWUP_TYPE));

        IF V_FOLLOWUP_TYPE NOT IN (
            'HOME_VISIT',
            'PHONE_CALL',
            'OFFICE_VISIT',
            'OTHER'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20272,
                'Invalid follow-up type. Use HOME_VISIT, PHONE_CALL, OFFICE_VISIT or OTHER.'
            );
        END IF;

        -- R8.9: Validate follow-up status.
        V_FOLLOWUP_STATUS := UPPER(TRIM(P_FOLLOWUP_STATUS));

        IF V_FOLLOWUP_STATUS NOT IN (
            'SCHEDULED',
            'COMPLETED',
            'CANCELLED'
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20273,
                'Invalid follow-up status. Use SCHEDULED, COMPLETED or CANCELLED.'
            );
        END IF;

        -- R8.10: Record beneficiary follow-up.
        INSERT INTO BENEFICIARY_FOLLOWUPS (
            BENEFICIARY_ID,
            SOCIAL_WORKER_ID,
            FOLLOWUP_DATE,
            FOLLOWUP_TYPE,
            OBSERVATIONS,
            SUPPORT_PROVIDED,
            NEXT_FOLLOWUP_DATE,
            FOLLOWUP_STATUS
        )
        VALUES (
            P_BENEFICIARY_ID,
            P_SOCIAL_WORKER_ID,
            P_FOLLOWUP_DATE,
            V_FOLLOWUP_TYPE,
            TRIM(P_OBSERVATIONS),
            TRIM(P_SUPPORT_PROVIDED),
            P_NEXT_FOLLOWUP_DATE,
            V_FOLLOWUP_STATUS
        )
        RETURNING FOLLOWUP_ID INTO P_FOLLOWUP_ID;

        DBMS_OUTPUT.PUT_LINE(
            'SUCCESS: Beneficiary follow-up recorded.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FOLLOW-UP ID: ' || P_FOLLOWUP_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'BENEFICIARY ID: ' || P_BENEFICIARY_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'SOCIAL WORKER ID: ' || P_SOCIAL_WORKER_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'FOLLOW-UP TYPE: ' || V_FOLLOWUP_TYPE
        );

        DBMS_OUTPUT.PUT_LINE(
            'FOLLOW-UP STATUS: ' || V_FOLLOWUP_STATUS
        );

    END RECORD_BENEFICIARY_FOLLOWUP;

END RECBMS_BUSINESS_PKG;
/

SHOW ERRORS PACKAGE BODY RECBMS_BUSINESS_PKG;

