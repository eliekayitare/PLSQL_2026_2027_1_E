-- =====================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 04: USER ACCESS
-- STEP 1: CHECK PASSWORD HASHING SUPPORT
-- =====================================================

SELECT RAWTOHEX(
    STANDARD_HASH('TestPassword123' || 'TESTUSER', 'SHA256')
) AS TEST_PASSWORD_HASH
FROM DUAL;
-- =====================================================
-- STEP 11: ADD PASSWORD SALT COLUMN
-- =====================================================

ALTER TABLE APP_USERS
ADD PASSWORD_SALT VARCHAR2(32);
-- =====================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 04: USER ACCESS
-- STEP 3: AUTHENTICATION PACKAGE SPECIFICATION
-- =====================================================


CREATE OR REPLACE PACKAGE BODY APP_AUTH_PKG AS

    -- Private session-specific application identity
    G_APP_USER_ID NUMBER := NULL;
    G_ROLE_ID     NUMBER := NULL;


    -- =====================================================
    -- PRIVATE SESSION VALIDATION
    -- =====================================================

    PROCEDURE PR_VALIDATE_SESSION
    AS
        L_CURRENT_ROLE_ID APP_USERS.ROLE_ID%TYPE;
        L_ACCOUNT_STATUS  APP_USERS.ACCOUNT_STATUS%TYPE;

    BEGIN

        IF G_APP_USER_ID IS NULL OR G_ROLE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20042,
                'No authenticated application user. Please log in.'
            );
        END IF;

        BEGIN
            SELECT ROLE_ID, ACCOUNT_STATUS
            INTO L_CURRENT_ROLE_ID, L_ACCOUNT_STATUS
            FROM APP_USERS
            WHERE APP_USER_ID = G_APP_USER_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                G_APP_USER_ID := NULL;
                G_ROLE_ID := NULL;

                RAISE_APPLICATION_ERROR(
                    -20042,
                    'Application account no longer exists. Please log in again.'
                );
        END;

        -- Reject inactive accounts
        IF UPPER(L_ACCOUNT_STATUS) <> 'ACTIVE' THEN

            G_APP_USER_ID := NULL;
            G_ROLE_ID := NULL;

            RAISE_APPLICATION_ERROR(
                -20041,
                'Your application account is inactive. Access denied.'
            );

        END IF;

        -- Reject changed role assignments
        IF L_CURRENT_ROLE_ID <> G_ROLE_ID THEN

            G_APP_USER_ID := NULL;
            G_ROLE_ID := NULL;

            RAISE_APPLICATION_ERROR(
                -20041,
                'Your application role has changed. Please log in again.'
            );

        END IF;

    END PR_VALIDATE_SESSION;


    -- =====================================================
    -- LOGIN
    -- =====================================================

    PROCEDURE PR_LOGIN (
        P_USERNAME IN VARCHAR2,
        P_PASSWORD IN VARCHAR2
    )
    AS
        L_PASSWORD_HASH   APP_USERS.PASSWORD_HASH%TYPE;
        L_PASSWORD_SALT   APP_USERS.PASSWORD_SALT%TYPE;
        L_ACCOUNT_STATUS  APP_USERS.ACCOUNT_STATUS%TYPE;
        L_USER_ID         APP_USERS.APP_USER_ID%TYPE;
        L_USER_ROLE_ID    APP_USERS.ROLE_ID%TYPE;
        L_CALCULATED_HASH VARCHAR2(64);

    BEGIN

        G_APP_USER_ID := NULL;
        G_ROLE_ID := NULL;

        IF P_USERNAME IS NULL
           OR TRIM(P_USERNAME) IS NULL
           OR P_PASSWORD IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'Invalid username or password.'
            );

        END IF;

        BEGIN
            SELECT
                APP_USER_ID,
                ROLE_ID,
                PASSWORD_HASH,
                PASSWORD_SALT,
                ACCOUNT_STATUS
            INTO
                L_USER_ID,
                L_USER_ROLE_ID,
                L_PASSWORD_HASH,
                L_PASSWORD_SALT,
                L_ACCOUNT_STATUS
            FROM APP_USERS
            WHERE UPPER(USERNAME) = UPPER(TRIM(P_USERNAME));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20040,
                    'Invalid username or password.'
                );
        END;

        IF L_PASSWORD_SALT IS NULL
           OR L_PASSWORD_HASH IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'Invalid username or password.'
            );

        END IF;

        SELECT RAWTOHEX(
            STANDARD_HASH(
                P_PASSWORD || L_PASSWORD_SALT,
                'SHA256'
            )
        )
        INTO L_CALCULATED_HASH
        FROM DUAL;

        IF L_CALCULATED_HASH <> L_PASSWORD_HASH THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'Invalid username or password.'
            );

        END IF;

        IF UPPER(L_ACCOUNT_STATUS) <> 'ACTIVE' THEN

            RAISE_APPLICATION_ERROR(
                -20041,
                'Your application account is inactive. Access denied.'
            );

        END IF;

        G_APP_USER_ID := L_USER_ID;
        G_ROLE_ID := L_USER_ROLE_ID;

        DBMS_OUTPUT.PUT_LINE('LOGIN SUCCESSFUL.');
        DBMS_OUTPUT.PUT_LINE(
            'Application User ID: ' || G_APP_USER_ID
        );
        DBMS_OUTPUT.PUT_LINE(
            'Role ID: ' || G_ROLE_ID
        );

    END PR_LOGIN;


    -- =====================================================
    -- LOGOUT
    -- =====================================================

    PROCEDURE PR_LOGOUT
    AS
    BEGIN

        G_APP_USER_ID := NULL;
        G_ROLE_ID := NULL;

        DBMS_OUTPUT.PUT_LINE('LOGOUT SUCCESSFUL.');

    END PR_LOGOUT;


    -- =====================================================
    -- GET CURRENT APPLICATION USER ID
    -- =====================================================

    FUNCTION FN_CURRENT_USER_ID
    RETURN NUMBER
    AS
    BEGIN

        PR_VALIDATE_SESSION;

        RETURN G_APP_USER_ID;

    END FN_CURRENT_USER_ID;


    -- =====================================================
    -- GET CURRENT APPLICATION ROLE ID
    -- =====================================================

    FUNCTION FN_CURRENT_ROLE_ID
    RETURN NUMBER
    AS
    BEGIN

        PR_VALIDATE_SESSION;

        RETURN G_ROLE_ID;

    END FN_CURRENT_ROLE_ID;


    -- =====================================================
    -- CHECK APPLICATION PERMISSION
    -- =====================================================

    FUNCTION FN_HAS_PERMISSION (
        P_PERMISSION_NAME IN VARCHAR2
    )
    RETURN BOOLEAN
    AS
        L_PERMISSION_COUNT NUMBER;

    BEGIN

        PR_VALIDATE_SESSION;

        IF P_PERMISSION_NAME IS NULL THEN
            RETURN FALSE;
        END IF;

        SELECT COUNT(*)
        INTO L_PERMISSION_COUNT
        FROM APP_ROLE_PERMISSIONS RP
        JOIN APP_PERMISSIONS P
            ON RP.PERMISSION_ID = P.PERMISSION_ID
        WHERE RP.ROLE_ID = G_ROLE_ID
          AND UPPER(P.PERMISSION_NAME) =
              UPPER(TRIM(P_PERMISSION_NAME));

        RETURN L_PERMISSION_COUNT > 0;

    END FN_HAS_PERMISSION;


    -- =====================================================
    -- REQUIRE APPLICATION PERMISSION
    -- =====================================================

    PROCEDURE PR_REQUIRE_PERMISSION (
        P_PERMISSION_NAME IN VARCHAR2
    )
    AS
    BEGIN

        PR_VALIDATE_SESSION;

        IF NOT FN_HAS_PERMISSION(P_PERMISSION_NAME) THEN

            RAISE_APPLICATION_ERROR(
                -20043,
                'Access denied. You do not have permission to perform this action.'
            );

        END IF;

    END PR_REQUIRE_PERMISSION;


END APP_AUTH_PKG;
/


-- =====================================================
-- STEP 4: AUTHENTICATION PACKAGE BODY
-- =====================================================

CREATE OR REPLACE PACKAGE BODY APP_AUTH_PKG AS

    -- Private session-specific application identity
    G_APP_USER_ID NUMBER := NULL;
    G_ROLE_ID     NUMBER := NULL;


    -- LOGIN
    PROCEDURE PR_LOGIN (
        P_USERNAME IN VARCHAR2,
        P_PASSWORD IN VARCHAR2
    )
    AS
        L_PASSWORD_HASH APP_USERS.PASSWORD_HASH%TYPE;
        L_PASSWORD_SALT APP_USERS.PASSWORD_SALT%TYPE;
        L_ACCOUNT_STATUS APP_USERS.ACCOUNT_STATUS%TYPE;
        L_USER_ID APP_USERS.APP_USER_ID%TYPE;
        L_USER_ROLE_ID APP_USERS.ROLE_ID%TYPE;
        L_CALCULATED_HASH VARCHAR2(64);
    BEGIN
        -- Clear any previous login
        G_APP_USER_ID := NULL;
        G_ROLE_ID := NULL;

        IF P_USERNAME IS NULL OR TRIM(P_USERNAME) IS NULL
           OR P_PASSWORD IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20040,
                'Invalid username or password.'
            );
        END IF;

        BEGIN
            SELECT
                APP_USER_ID,
                ROLE_ID,
                PASSWORD_HASH,
                PASSWORD_SALT,
                ACCOUNT_STATUS
            INTO
                L_USER_ID,
                L_USER_ROLE_ID,
                L_PASSWORD_HASH,
                L_PASSWORD_SALT,
                L_ACCOUNT_STATUS
            FROM APP_USERS
            WHERE UPPER(USERNAME) = UPPER(TRIM(P_USERNAME));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20040,
                    'Invalid username or password.'
                );
        END;

       -- Verify the password
IF L_PASSWORD_SALT IS NULL
   OR L_PASSWORD_HASH IS NULL THEN

    RAISE_APPLICATION_ERROR(
        -20040,
        'Invalid username or password.'
    );

END IF;

-- Calculate the password hash using SQL
SELECT RAWTOHEX(
    STANDARD_HASH(
        P_PASSWORD || L_PASSWORD_SALT,
        'SHA256'
    )
)
INTO L_CALCULATED_HASH
FROM DUAL;

-- Compare the calculated hash with the stored hash
IF L_CALCULATED_HASH <> L_PASSWORD_HASH THEN

    RAISE_APPLICATION_ERROR(
        -20040,
        'Invalid username or password.'
    );

END IF;

        -- Check account status
        IF UPPER(L_ACCOUNT_STATUS) <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20041,
                'Your application account is inactive. Access denied.'
            );
        END IF;

        -- Establish authenticated identity
        G_APP_USER_ID := L_USER_ID;
        G_ROLE_ID := L_USER_ROLE_ID;

        DBMS_OUTPUT.PUT_LINE('LOGIN SUCCESSFUL.');
        DBMS_OUTPUT.PUT_LINE('Application User ID: ' || G_APP_USER_ID);
        DBMS_OUTPUT.PUT_LINE('Role ID: ' || G_ROLE_ID);

    END PR_LOGIN;


    -- LOGOUT
    PROCEDURE PR_LOGOUT
    AS
    BEGIN
        G_APP_USER_ID := NULL;
        G_ROLE_ID := NULL;

        DBMS_OUTPUT.PUT_LINE('LOGOUT SUCCESSFUL.');
    END PR_LOGOUT;


    -- GET CURRENT APPLICATION USER ID
    FUNCTION FN_CURRENT_USER_ID
    RETURN NUMBER
    AS
    BEGIN
        IF G_APP_USER_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20042,
                'No authenticated application user. Please log in.'
            );
        END IF;

        RETURN G_APP_USER_ID;
    END FN_CURRENT_USER_ID;


    -- GET CURRENT APPLICATION ROLE ID
    FUNCTION FN_CURRENT_ROLE_ID
    RETURN NUMBER
    AS
    BEGIN
        IF G_ROLE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20042,
                'No authenticated application user. Please log in.'
            );
        END IF;

        RETURN G_ROLE_ID;
    END FN_CURRENT_ROLE_ID;


    -- CHECK APPLICATION PERMISSION
    FUNCTION FN_HAS_PERMISSION (
        P_PERMISSION_NAME IN VARCHAR2
    )
    RETURN BOOLEAN
    AS
        L_PERMISSION_COUNT NUMBER;
    BEGIN
        IF G_APP_USER_ID IS NULL OR G_ROLE_ID IS NULL
           OR P_PERMISSION_NAME IS NULL THEN
            RETURN FALSE;
        END IF;

        SELECT COUNT(*)
        INTO L_PERMISSION_COUNT
        FROM APP_ROLE_PERMISSIONS RP
        JOIN APP_PERMISSIONS P
            ON RP.PERMISSION_ID = P.PERMISSION_ID
        WHERE RP.ROLE_ID = G_ROLE_ID
          AND UPPER(P.PERMISSION_NAME) =
              UPPER(TRIM(P_PERMISSION_NAME));

        RETURN L_PERMISSION_COUNT > 0;
    END FN_HAS_PERMISSION;


    -- REQUIRE APPLICATION PERMISSION
    PROCEDURE PR_REQUIRE_PERMISSION (
        P_PERMISSION_NAME IN VARCHAR2
    )
    AS
    BEGIN
        IF G_APP_USER_ID IS NULL OR G_ROLE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20042,
                'No authenticated application user. Please log in.'
            );
        END IF;

        IF NOT FN_HAS_PERMISSION(P_PERMISSION_NAME) THEN
            RAISE_APPLICATION_ERROR(
                -20043,
                'Access denied. You do not have permission to perform this action.'
            );
        END IF;

    END PR_REQUIRE_PERMISSION;

END APP_AUTH_PKG;
/
