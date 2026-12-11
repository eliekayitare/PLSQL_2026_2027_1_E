
-- Application users: create, log in, make active/inactive.
-- Passwords are never stored: only a salted SHA-256 hash,
-- written as  salt$hash. (STANDARD_HASH = Oracle's built-in
-- hash function; DBMS_RANDOM makes the random salt.)


CREATE OR REPLACE PACKAGE pkg_users AS
    -- The very first user may only be an ADMIN (nobody exists
    -- yet to give permission). After that, MANAGE_USERS is needed.
    PROCEDURE create_user(p_admin_id  IN  NUMBER,
                          p_username  IN  VARCHAR2,
                          p_password  IN  VARCHAR2,
                          p_role_name IN  VARCHAR2,
                          p_user_id   OUT NUMBER);

    -- Right password -> the user's id; wrong -> ORA-20009
    FUNCTION login(p_username IN VARCHAR2, p_password IN VARCHAR2)
        RETURN NUMBER;

    PROCEDURE set_status(p_admin_id IN NUMBER,
                         p_user_id  IN NUMBER,
                         p_status   IN VARCHAR2);

    -- The user's role (the website needs it after login)
    FUNCTION role_of(p_user_id IN NUMBER) RETURN VARCHAR2;
END pkg_users;
/

CREATE OR REPLACE PACKAGE BODY pkg_users AS

    -- Private: hash of salt + password, as text
    FUNCTION make_hash(p_salt IN VARCHAR2, p_password IN VARCHAR2)
        RETURN VARCHAR2 IS
        v_hash VARCHAR2(64);
    BEGIN
        SELECT RAWTOHEX(STANDARD_HASH(p_salt || p_password, 'SHA256'))
        INTO   v_hash FROM dual;
        RETURN v_hash;
    END make_hash;

    PROCEDURE create_user(p_admin_id  IN  NUMBER,
                          p_username  IN  VARCHAR2,
                          p_password  IN  VARCHAR2,
                          p_role_name IN  VARCHAR2,
                          p_user_id   OUT NUMBER) IS
                          
        v_users   NUMBER;
        v_role_id NUMBER;
        v_salt    VARCHAR2(16) := DBMS_RANDOM.STRING('X', 16);
        v_hash    VARCHAR2(64);
    BEGIN
        SELECT COUNT(*) INTO v_users FROM app_users;
        IF v_users = 0 THEN
            IF p_role_name <> 'ADMIN' THEN
                RAISE_APPLICATION_ERROR(-20002, 'The first user must be an ADMIN.');
            END IF;
        ELSE
            pkg_rules.check_access(p_admin_id, 'MANAGE_USERS');
        END IF;

        pkg_rules.check_required(p_username, 'Username');
        IF LENGTH(p_password) < pkg_rules.c_min_password OR p_password IS NULL THEN
            RAISE_APPLICATION_ERROR(-20004, 'Password needs at least '
                || pkg_rules.c_min_password || ' characters.');
        END IF;

        BEGIN
            SELECT role_id INTO v_role_id FROM roles WHERE role_name = p_role_name;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20007, 'Unknown role ' || p_role_name || '.');
        END;

        -- A private function cannot be called inside SQL,
        -- so we hash first and insert the variable
        v_hash := make_hash(v_salt, p_password);

        INSERT INTO app_users (username, password_hash, role_id)
        VALUES (LOWER(TRIM(p_username)), v_salt || '$' || v_hash, v_role_id)
        RETURNING user_id INTO p_user_id;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN            -- username already taken
            RAISE_APPLICATION_ERROR(-20005,
                'Username ' || LOWER(TRIM(p_username)) || ' already exists.');
    END create_user;

    FUNCTION login(p_username IN VARCHAR2, p_password IN VARCHAR2)
        RETURN NUMBER IS
        v_user_id NUMBER;
        v_stored  app_users.password_hash%TYPE;
        v_status  app_users.status%TYPE;
        v_salt    VARCHAR2(16);
    BEGIN
        SELECT user_id, password_hash, status
        INTO   v_user_id, v_stored, v_status
        FROM   app_users WHERE username = LOWER(TRIM(p_username));

        -- The salt is the part before '$'
        v_salt := SUBSTR(v_stored, 1, INSTR(v_stored, '$') - 1);
        IF v_salt || '$' || make_hash(v_salt, p_password) <> v_stored THEN
            RAISE_APPLICATION_ERROR(-20009, 'Wrong username or password.');
        END IF;
        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001,
                'Your account is inactive. Contact the admin.');
        END IF;
        RETURN v_user_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN               -- same message: no hints
            RAISE_APPLICATION_ERROR(-20009, 'Wrong username or password.');
    END login;

    PROCEDURE set_status(p_admin_id IN NUMBER,
                         p_user_id  IN NUMBER,
                         p_status   IN VARCHAR2) IS
    BEGIN
        pkg_rules.check_access(p_admin_id, 'MANAGE_USERS');
        IF p_user_id = p_admin_id THEN
            RAISE_APPLICATION_ERROR(-20002, 'You cannot change your own status.');
        END IF;
        IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') OR p_status IS NULL THEN
            RAISE_APPLICATION_ERROR(-20004, 'Status must be ACTIVE or INACTIVE.');
        END IF;

        UPDATE app_users SET status = UPPER(p_status) WHERE user_id = p_user_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20007, 'Unknown user ' || p_user_id || '.');
        END IF;
    END set_status;

    FUNCTION role_of(p_user_id IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN pkg_rules.role_of(p_user_id);
    END role_of;

END pkg_users;
/

-- Two ampersands = SQL Developer asks once and reuses the answer
-- (farmer1 and farmer2 get the same demo password).
SET VERIFY OFF
DECLARE
    v_admin NUMBER;
    v_id    NUMBER;
BEGIN
    pkg_users.create_user(NULL,    'admin',    '&&admin_password',   'ADMIN',   v_admin);
    pkg_users.create_user(v_admin, 'officer1', '&&officer_password', 'OFFICER', v_id);
    pkg_users.create_user(v_admin, 'farmer1',  '&&farmer_password',  'FARMER',  v_id);
    pkg_users.create_user(v_admin, 'farmer2',  '&&farmer_password',  'FARMER',  v_id);
    COMMIT;
END;
/

-- Only hashes are stored
SELECT user_id, username, status, SUBSTR(password_hash, 1, 25) || '...' AS hash
FROM   app_users ORDER BY user_id;
