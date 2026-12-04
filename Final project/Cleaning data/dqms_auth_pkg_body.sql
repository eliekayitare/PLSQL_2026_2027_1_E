
CREATE OR REPLACE PACKAGE BODY dqms_auth_pkg AS

    ------------------------------------------------------------
    -- PRIVATE FUNCTION: GENERATE SHA-256 PASSWORD HASH
    ------------------------------------------------------------
    FUNCTION hash_password (
        p_password IN VARCHAR2,
        p_salt     IN VARCHAR2
    ) RETURN VARCHAR2
    IS
        v_raw RAW(32);
    BEGIN
        v_raw := DBMS_CRYPTO.HASH(
            src => UTL_I18N.STRING_TO_RAW(
                p_salt || p_password,
                'AL32UTF8'
            ),
            typ => DBMS_CRYPTO.HASH_SH256
        );

        RETURN RAWTOHEX(v_raw);
    END hash_password;


    ------------------------------------------------------------
    -- 1. LOGIN
    ------------------------------------------------------------
    PROCEDURE login (
        p_username IN system_users.username%TYPE,
        p_password IN VARCHAR2
    )
    IS
        v_user_id       system_users.user_id%TYPE;
        v_staff_id      system_users.staff_id%TYPE;
        v_role_id       system_users.role_id%TYPE;
        v_status        system_users.account_status%TYPE;
        v_password_hash system_users.password_hash%TYPE;
        v_password_salt system_users.password_salt%TYPE;
        v_staff_count   NUMBER;
    BEGIN
        -- Clear any previous authenticated identity.
        DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'USER_ID', NULL);
        DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'STAFF_ID', NULL);
        DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'ROLE_ID', NULL);

        IF p_username IS NULL OR p_password IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20101,
                'Username and password are required.'
            );
        END IF;

        SELECT user_id,
               staff_id,
               role_id,
               account_status,
               password_hash,
               password_salt
        INTO   v_user_id,
               v_staff_id,
               v_role_id,
               v_status,
               v_password_hash,
               v_password_salt
        FROM system_users
        WHERE UPPER(username) = UPPER(TRIM(p_username));

        IF v_status <> 'Active' THEN
            RAISE_APPLICATION_ERROR(
                -20102,
                'Your system account is inactive.'
            );
        END IF;

        IF v_staff_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20103,
                'This account is not linked to a staff member.'
            );
        END IF;

        IF v_password_salt IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20104,
                'Password setup is required for this account.'
            );
        END IF;

        IF hash_password(p_password, v_password_salt)
           <> UPPER(v_password_hash) THEN
            RAISE_APPLICATION_ERROR(
                -20105,
                'Incorrect username or password.'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_staff_count
        FROM staff
        WHERE staff_id = v_staff_id
          AND employment_status = constants_pkg.c_staff_active;

        IF v_staff_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20106,
                'Your staff account is inactive.'
            );
        END IF;

        -- Establish authenticated identity.
        DBMS_SESSION.SET_CONTEXT(
            'DQMS_CTX', 'USER_ID', TO_CHAR(v_user_id)
        );

        DBMS_SESSION.SET_CONTEXT(
            'DQMS_CTX', 'STAFF_ID', TO_CHAR(v_staff_id)
        );

        DBMS_SESSION.SET_CONTEXT(
            'DQMS_CTX', 'ROLE_ID', TO_CHAR(v_role_id)
        );

        DBMS_OUTPUT.PUT_LINE(
            'Login successful. Welcome, ' || TRIM(p_username) || '.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'USER_ID', NULL);
            DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'STAFF_ID', NULL);
            DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'ROLE_ID', NULL);

            RAISE_APPLICATION_ERROR(
                -20107,
                'Incorrect username or password.'
            );

        WHEN OTHERS THEN
            DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'USER_ID', NULL);
            DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'STAFF_ID', NULL);
            DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'ROLE_ID', NULL);
            RAISE;
    END login;


    ------------------------------------------------------------
    -- 2. LOGOUT
    ------------------------------------------------------------
    PROCEDURE logout
    IS
    BEGIN
        DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'USER_ID', NULL);
        DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'STAFF_ID', NULL);
        DBMS_SESSION.SET_CONTEXT('DQMS_CTX', 'ROLE_ID', NULL);

        DBMS_OUTPUT.PUT_LINE('Logout successful.');
    END logout;


    ------------------------------------------------------------
    -- 3. CHECK ONE REQUIRED ROLE
    ------------------------------------------------------------
    PROCEDURE assert_role (
        p_staff_id IN staff.staff_id%TYPE,
        p_role_id  IN system_users.role_id%TYPE
    )
    IS
    BEGIN
        assert_any_role(
            p_staff_id,
            p_role_id,
            -99999,
            -99999
        );
    END assert_role;


    ------------------------------------------------------------
    -- 4. CHECK ANY OF THREE PERMITTED ROLES
    ------------------------------------------------------------
    PROCEDURE assert_any_role (
        p_staff_id IN staff.staff_id%TYPE,
        p_role_1   IN system_users.role_id%TYPE,
        p_role_2   IN system_users.role_id%TYPE,
        p_role_3   IN system_users.role_id%TYPE
    )
    IS
        v_user_id VARCHAR2(100);
        v_count   NUMBER;
    BEGIN
        v_user_id := SYS_CONTEXT('DQMS_CTX', 'USER_ID');

        IF v_user_id IS NULL
           OR SYS_CONTEXT('DQMS_CTX', 'STAFF_ID') IS NULL
           OR SYS_CONTEXT('DQMS_CTX', 'ROLE_ID') IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20108,
                'Please log in before performing this action.'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_count
        FROM system_users u
        JOIN staff s
          ON s.staff_id = u.staff_id
        WHERE u.user_id = TO_NUMBER(v_user_id)
          AND u.staff_id = p_staff_id
          AND u.role_id IN (p_role_1, p_role_2, p_role_3)
          AND u.account_status = 'Active'
          AND s.employment_status = constants_pkg.c_staff_active
          AND TO_CHAR(u.staff_id) =
              SYS_CONTEXT('DQMS_CTX', 'STAFF_ID')
          AND TO_CHAR(u.role_id) =
              SYS_CONTEXT('DQMS_CTX', 'ROLE_ID');

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20109,
                'Access denied. Your account or role is not authorized.'
            );
        END IF;
    END assert_any_role;

END dqms_auth_pkg;
/
