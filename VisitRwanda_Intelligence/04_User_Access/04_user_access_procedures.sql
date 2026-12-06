-- =====================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 04: USER ACCESS
-- STEP 1: TEST PASSWORD SALT GENERATION
-- =====================================================

SELECT RAWTOHEX(SYS_GUID()) AS GENERATED_PASSWORD_SALT
FROM DUAL;


-- CHECK CURRENT APPLICATION USERS

SELECT COUNT(*) AS TOTAL_APPLICATION_USERS
FROM APP_USERS;

-- =====================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 04: USER ACCESS
-- STEP 2: FIRST ADMINISTRATOR SETUP
-- =====================================================

CREATE OR REPLACE PROCEDURE PR_SETUP_FIRST_ADMIN (
    P_USERNAME IN VARCHAR2,
    P_PASSWORD IN VARCHAR2
)
AS
    L_USER_COUNT NUMBER;
    L_ROLE_ID APP_ROLES.ROLE_ID%TYPE;
    L_PASSWORD_SALT VARCHAR2(32);
    L_PASSWORD_HASH VARCHAR2(64);

BEGIN

    -- Validate username
    IF P_USERNAME IS NULL OR TRIM(P_USERNAME) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20050,
            'Administrator username is required.'
        );
    END IF;

    -- Validate password
    IF P_PASSWORD IS NULL OR LENGTH(P_PASSWORD) < 12 THEN
        RAISE_APPLICATION_ERROR(
            -20051,
            'Password must contain at least 12 characters.'
        );
    END IF;

    -- Prevent simultaneous first-account setup
    LOCK TABLE APP_USERS IN EXCLUSIVE MODE;

    -- Check whether an application account already exists
    SELECT COUNT(*)
    INTO L_USER_COUNT
    FROM APP_USERS;

    IF L_USER_COUNT > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20052,
            'Initial Administrator setup is already completed.'
        );
    END IF;

    -- Find the Administrator role
    SELECT ROLE_ID
    INTO L_ROLE_ID
    FROM APP_ROLES
    WHERE ROLE_NAME = 'ADMINISTRATOR';

    -- Generate a unique password salt
    L_PASSWORD_SALT := RAWTOHEX(SYS_GUID());

    -- Calculate the password hash using SQL
    SELECT RAWTOHEX(
        STANDARD_HASH(
            P_PASSWORD || L_PASSWORD_SALT,
            'SHA256'
        )
    )
    INTO L_PASSWORD_HASH
    FROM DUAL;

    -- Create the first Administrator account
    INSERT INTO APP_USERS (
        USERNAME,
        PASSWORD_HASH,
        PASSWORD_SALT,
        ROLE_ID,
        ACCOUNT_STATUS
    )
    VALUES (
        TRIM(P_USERNAME),
        L_PASSWORD_HASH,
        L_PASSWORD_SALT,
        L_ROLE_ID,
        'ACTIVE'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Initial Administrator account created successfully.'
    );

END;
/

-- =====================================================
-- STEP 3: CHANGE OWN APPLICATION PASSWORD
-- =====================================================

CREATE OR REPLACE PROCEDURE PR_CHANGE_OWN_PASSWORD (
    P_CURRENT_PASSWORD IN VARCHAR2,
    P_NEW_PASSWORD     IN VARCHAR2
)
AS
    L_USER_ID NUMBER;
    L_OLD_HASH VARCHAR2(64);
    L_OLD_SALT VARCHAR2(32);
    L_NEW_SALT VARCHAR2(32);
    L_NEW_HASH VARCHAR2(64);
    L_CALCULATED_HASH VARCHAR2(64);

BEGIN

    -- Require an authenticated application user
    L_USER_ID := APP_AUTH_PKG.FN_CURRENT_USER_ID;

    IF P_CURRENT_PASSWORD IS NULL
       OR P_NEW_PASSWORD IS NULL
       OR LENGTH(P_NEW_PASSWORD) < 12 THEN

        RAISE_APPLICATION_ERROR(
            -20053,
            'A current password and a new password of at least 12 characters are required.'
        );
    END IF;

    -- Retrieve current password information
    SELECT PASSWORD_HASH, PASSWORD_SALT
    INTO L_OLD_HASH, L_OLD_SALT
    FROM APP_USERS
    WHERE APP_USER_ID = L_USER_ID
      AND ACCOUNT_STATUS = 'ACTIVE';

    -- Verify current password
    SELECT RAWTOHEX(
        STANDARD_HASH(
            P_CURRENT_PASSWORD || L_OLD_SALT,
            'SHA256'
        )
    )
    INTO L_CALCULATED_HASH
    FROM DUAL;

    IF L_CALCULATED_HASH <> L_OLD_HASH THEN
        RAISE_APPLICATION_ERROR(
            -20054,
            'Current password is incorrect.'
        );
    END IF;

    -- Generate a new salt and password hash
    L_NEW_SALT := RAWTOHEX(SYS_GUID());

    SELECT RAWTOHEX(
        STANDARD_HASH(
            P_NEW_PASSWORD || L_NEW_SALT,
            'SHA256'
        )
    )
    INTO L_NEW_HASH
    FROM DUAL;

    UPDATE APP_USERS
    SET PASSWORD_HASH = L_NEW_HASH,
        PASSWORD_SALT = L_NEW_SALT
    WHERE APP_USER_ID = L_USER_ID;

    DBMS_OUTPUT.PUT_LINE(
        'Password changed successfully.'
    );

END;
/

-- =====================================================
-- STEP 4: CREATE APPLICATION USER
-- Only users with MANAGE_USERS permission can do this.
-- =====================================================

CREATE OR REPLACE PROCEDURE PR_CREATE_APP_USER (
    P_USERNAME   IN APP_USERS.USERNAME%TYPE,
    P_PASSWORD   IN VARCHAR2,
    P_ROLE_NAME  IN APP_ROLES.ROLE_NAME%TYPE
)
AS
    L_USER_COUNT    NUMBER;
    L_ROLE_ID       APP_ROLES.ROLE_ID%TYPE;
    L_PASSWORD_SALT APP_USERS.PASSWORD_SALT%TYPE;
    L_PASSWORD_HASH APP_USERS.PASSWORD_HASH%TYPE;

BEGIN

    -- 1. Check Administrator permission
    APP_AUTH_PKG.PR_REQUIRE_PERMISSION('MANAGE_USERS');

    -- 2. Validate username
    IF P_USERNAME IS NULL OR TRIM(P_USERNAME) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20055,
            'Username is required.'
        );
    END IF;

    -- 3. Validate password
    IF P_PASSWORD IS NULL OR LENGTH(P_PASSWORD) < 12 THEN
        RAISE_APPLICATION_ERROR(
            -20056,
            'Password must contain at least 12 characters.'
        );
    END IF;

    -- 4. Validate role name
    IF P_ROLE_NAME IS NULL OR TRIM(P_ROLE_NAME) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20057,
            'Application role is required.'
        );
    END IF;

    -- 5. Prevent duplicate usernames
    SELECT COUNT(*)
    INTO L_USER_COUNT
    FROM APP_USERS
    WHERE UPPER(USERNAME) = UPPER(TRIM(P_USERNAME));

    IF L_USER_COUNT > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20058,
            'This username already exists.'
        );
    END IF;

    -- 6. Retrieve the selected application role
    BEGIN

        SELECT ROLE_ID
        INTO L_ROLE_ID
        FROM APP_ROLES
        WHERE UPPER(ROLE_NAME) = UPPER(TRIM(P_ROLE_NAME));

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20059,
                'The selected application role does not exist.'
            );
    END;

    -- 7. Generate a unique password salt
    L_PASSWORD_SALT := RAWTOHEX(SYS_GUID());

    -- 8. Calculate the password hash
    SELECT RAWTOHEX(
        STANDARD_HASH(
            P_PASSWORD || L_PASSWORD_SALT,
            'SHA256'
        )
    )
    INTO L_PASSWORD_HASH
    FROM DUAL;

    -- 9. Create the application user
    INSERT INTO APP_USERS (
        USERNAME,
        PASSWORD_HASH,
        PASSWORD_SALT,
        ROLE_ID,
        ACCOUNT_STATUS
    )
    VALUES (
        TRIM(P_USERNAME),
        L_PASSWORD_HASH,
        L_PASSWORD_SALT,
        L_ROLE_ID,
        'ACTIVE'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Application user created successfully.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Username: ' || TRIM(P_USERNAME)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Assigned role: ' || UPPER(TRIM(P_ROLE_NAME))
    );

    DBMS_OUTPUT.PUT_LINE(
        'Account status: ACTIVE'
    );

END;
/

-- =====================================================
-- STEP 5: ACTIVATE OR DEACTIVATE APPLICATION USERS
-- Administrator permission required
-- =====================================================


CREATE OR REPLACE PROCEDURE PR_UPDATE_USER_STATUS (
    P_APP_USER_ID IN APP_USERS.APP_USER_ID%TYPE,
    P_NEW_STATUS  IN APP_USERS.ACCOUNT_STATUS%TYPE
)
AS
    L_CURRENT_STATUS APP_USERS.ACCOUNT_STATUS%TYPE;
    L_ROLE_ID        APP_USERS.ROLE_ID%TYPE;
    L_ADMIN_ROLE_ID  APP_ROLES.ROLE_ID%TYPE;
    L_ACTIVE_ADMINS  NUMBER;

BEGIN

    -- 1. Check Administrator permission
    APP_AUTH_PKG.PR_REQUIRE_PERMISSION('MANAGE_USERS');

    -- 2. Validate requested status
    IF P_NEW_STATUS IS NULL
       OR UPPER(TRIM(P_NEW_STATUS)) NOT IN ('ACTIVE', 'INACTIVE') THEN

        RAISE_APPLICATION_ERROR(
            -20061,
            'Status must be ACTIVE or INACTIVE.'
        );

    END IF;

    -- 3. Retrieve Administrator role ID
    SELECT ROLE_ID
    INTO L_ADMIN_ROLE_ID
    FROM APP_ROLES
    WHERE ROLE_NAME = 'ADMINISTRATOR';

    -- 4. Validate user ID and retrieve current details
    BEGIN

        SELECT ACCOUNT_STATUS, ROLE_ID
        INTO L_CURRENT_STATUS, L_ROLE_ID
        FROM APP_USERS
        WHERE APP_USER_ID = P_APP_USER_ID
        FOR UPDATE;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            RAISE_APPLICATION_ERROR(
                -20062,
                'Application user does not exist.'
            );

    END;

    -- 5. Prevent an Administrator from deactivating themselves
    IF P_APP_USER_ID = APP_AUTH_PKG.FN_CURRENT_USER_ID
       AND UPPER(TRIM(P_NEW_STATUS)) = 'INACTIVE' THEN

        RAISE_APPLICATION_ERROR(
            -20063,
            'You cannot deactivate your own account.'
        );

    END IF;

    -- 6. Protect the last active Administrator
    IF UPPER(TRIM(P_NEW_STATUS)) = 'INACTIVE'
       AND L_ROLE_ID = L_ADMIN_ROLE_ID THEN

        SELECT COUNT(*)
        INTO L_ACTIVE_ADMINS
        FROM APP_USERS
        WHERE ROLE_ID = L_ADMIN_ROLE_ID
          AND ACCOUNT_STATUS = 'ACTIVE'
          AND APP_USER_ID <> P_APP_USER_ID;

        IF L_ACTIVE_ADMINS = 0 THEN

            RAISE_APPLICATION_ERROR(
                -20064,
                'The last active Administrator cannot be deactivated.'
            );

        END IF;

    END IF;

    -- 7. Update account status
    UPDATE APP_USERS
    SET ACCOUNT_STATUS = UPPER(TRIM(P_NEW_STATUS))
    WHERE APP_USER_ID = P_APP_USER_ID;

    DBMS_OUTPUT.PUT_LINE(
        'Application user status updated successfully.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'User ID: ' || P_APP_USER_ID
    );

    DBMS_OUTPUT.PUT_LINE(
        'New status: ' || UPPER(TRIM(P_NEW_STATUS))
    );

END;
/

-- =====================================================
-- TEST SETUP: CREATE TEMPORARY ADMINISTRATOR
-- =====================================================

ACCEPT v_test_admin_password CHAR HIDE
PROMPT 'Enter a temporary password (minimum 12 characters): '

BEGIN
    PR_CREATE_APP_USER(
        P_USERNAME  => 'TEST_ADMIN',
        P_PASSWORD  => '&v_test_admin_password',
        P_ROLE_NAME => 'ADMINISTRATOR'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'TEST SETUP PASSED: Temporary Administrator created.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

UNDEFINE v_test_admin_password

-- =====================================================
-- PROCEDURE: ASSIGN ROLE TO APPLICATION USER
-- Permission required: MANAGE_ROLES
-- =====================================================

CREATE OR REPLACE PROCEDURE PR_ASSIGN_USER_ROLE (
    P_APP_USER_ID IN APP_USERS.APP_USER_ID%TYPE,
    P_ROLE_NAME   IN APP_ROLES.ROLE_NAME%TYPE
)
AS
    L_CURRENT_ROLE_ID APP_USERS.ROLE_ID%TYPE;
    L_NEW_ROLE_ID     APP_ROLES.ROLE_ID%TYPE;

BEGIN
    -- 1. Check Administrator permission
    APP_AUTH_PKG.PR_REQUIRE_PERMISSION('MANAGE_ROLES');

    -- 2. Validate requested role name
    IF P_ROLE_NAME IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20071,
            'Role name cannot be empty.'
        );
    END IF;

    -- 3. Prevent changing own role
    IF P_APP_USER_ID = APP_AUTH_PKG.FN_CURRENT_USER_ID THEN
        RAISE_APPLICATION_ERROR(
            -20072,
            'You cannot change your own application role.'
        );
    END IF;

    -- 4. Retrieve target user's current role
    BEGIN
        SELECT ROLE_ID
        INTO L_CURRENT_ROLE_ID
        FROM APP_USERS
        WHERE APP_USER_ID = P_APP_USER_ID
        FOR UPDATE;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20073,
                'Application user does not exist.'
            );
    END;

    -- 5. Retrieve the requested role
    BEGIN
        SELECT ROLE_ID
        INTO L_NEW_ROLE_ID
        FROM APP_ROLES
        WHERE UPPER(TRIM(ROLE_NAME)) =
              UPPER(TRIM(P_ROLE_NAME));

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20074,
                'Requested application role does not exist.'
            );
    END;

    -- 6. Update user's role
    UPDATE APP_USERS
    SET ROLE_ID = L_NEW_ROLE_ID
    WHERE APP_USER_ID = P_APP_USER_ID;

    DBMS_OUTPUT.PUT_LINE(
        'Application user role updated successfully.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'User ID: ' || P_APP_USER_ID
    );

    DBMS_OUTPUT.PUT_LINE(
        'New role: ' || UPPER(TRIM(P_ROLE_NAME))
    );

END;
/

-- =====================================================
-- PROCEDURE: REMOVE PERMISSION FROM APPLICATION ROLE
-- Permission required: MANAGE_ROLES
-- =====================================================

CREATE OR REPLACE PROCEDURE PR_REMOVE_ROLE_PERMISSION (
    P_ROLE_NAME       IN APP_ROLES.ROLE_NAME%TYPE,
    P_PERMISSION_NAME IN APP_PERMISSIONS.PERMISSION_NAME%TYPE
)
AS
    L_ROLE_ID          APP_ROLES.ROLE_ID%TYPE;
    L_PERMISSION_ID    APP_PERMISSIONS.PERMISSION_ID%TYPE;
    L_ASSIGNMENT_COUNT NUMBER;

BEGIN
    -- 1. Check Administrator permission
    APP_AUTH_PKG.PR_REQUIRE_PERMISSION('MANAGE_ROLES');

    -- 2. Validate inputs
    IF P_ROLE_NAME IS NULL OR P_PERMISSION_NAME IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20085,
            'Role name and permission name are required.'
        );
    END IF;

    -- 3. Retrieve role ID
    BEGIN
        SELECT ROLE_ID
        INTO L_ROLE_ID
        FROM APP_ROLES
        WHERE UPPER(TRIM(ROLE_NAME)) =
              UPPER(TRIM(P_ROLE_NAME));

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20086,
                'Application role does not exist.'
            );
    END;

    -- 4. Retrieve permission ID
    BEGIN
        SELECT PERMISSION_ID
        INTO L_PERMISSION_ID
        FROM APP_PERMISSIONS
        WHERE UPPER(TRIM(PERMISSION_NAME)) =
              UPPER(TRIM(P_PERMISSION_NAME));

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20087,
                'Permission does not exist.'
            );
    END;

    -- 5. Check assignment
    SELECT COUNT(*)
    INTO L_ASSIGNMENT_COUNT
    FROM APP_ROLE_PERMISSIONS
    WHERE ROLE_ID = L_ROLE_ID
      AND PERMISSION_ID = L_PERMISSION_ID;

    IF L_ASSIGNMENT_COUNT = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20088,
            'This permission is not assigned to the role.'
        );
    END IF;

    -- 6. Remove assignment
    DELETE FROM APP_ROLE_PERMISSIONS
    WHERE ROLE_ID = L_ROLE_ID
      AND PERMISSION_ID = L_PERMISSION_ID;

    DBMS_OUTPUT.PUT_LINE(
        'Permission removed successfully.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Role: ' || UPPER(TRIM(P_ROLE_NAME))
    );

    DBMS_OUTPUT.PUT_LINE(
        'Permission: ' || UPPER(TRIM(P_PERMISSION_NAME))
    );

END;
/

