CREATE OR REPLACE PACKAGE BODY pkg_admin AS

    PROCEDURE create_user (p_user_id   IN NUMBER,
                           p_username  IN VARCHAR2,
                           p_full_name IN VARCHAR2,
                           p_email     IN VARCHAR2,
                           p_password  IN VARCHAR2,
                           p_role_code IN VARCHAR2,
                           p_site_code IN VARCHAR2 DEFAULT NULL) IS
        v_role_id NUMBER;
        v_site_id NUMBER;
        v_salt    VARCHAR2(32);
        v_hash    VARCHAR2(64);
    BEGIN
        pkg_security.check_access(p_user_id, 'MANAGE_USERS');

        IF p_username IS NULL OR p_full_name IS NULL OR p_email IS NULL OR LENGTH(p_password) < 8 THEN
            RAISE_APPLICATION_ERROR(-20014, 'Username, full name and email are required, and the password needs at least 8 characters.');
        END IF;

        BEGIN
            SELECT role_id INTO v_role_id FROM roles WHERE role_code = UPPER(p_role_code);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20014, 'Role ' || p_role_code || ' does not exist.');
        END;

        IF p_site_code IS NOT NULL THEN
            BEGIN
                SELECT site_id INTO v_site_id FROM sites WHERE site_code = UPPER(p_site_code);
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    RAISE_APPLICATION_ERROR(-20014, 'Site ' || p_site_code || ' does not exist.');
            END;
        ELSIF UPPER(p_role_code) = 'BUTCHER' THEN
            RAISE_APPLICATION_ERROR(-20014, 'A butcher must belong to a site (rule R3).');
        END IF;

        v_salt := LOWER(DBMS_RANDOM.STRING('X', 16));
        SELECT LOWER(RAWTOHEX(STANDARD_HASH(v_salt || p_password, 'SHA256'))) INTO v_hash FROM dual;

        INSERT INTO app_users (username, full_name, email, password_salt, password_hash, role_id, site_id)
        VALUES (LOWER(TRIM(p_username)), p_full_name, LOWER(TRIM(p_email)), v_salt, v_hash, v_role_id, v_site_id);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('User ' || LOWER(TRIM(p_username)) || ' created with role ' || UPPER(p_role_code) || '.');
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20014, 'Username or email ' || p_username || ' is already used.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END create_user;


    PROCEDURE set_user_status (p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_status IN VARCHAR2) IS
        v_username VARCHAR2(40);
    BEGIN
        pkg_security.check_access(p_user_id, 'MANAGE_USERS');

        IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
            RAISE_APPLICATION_ERROR(-20014, 'Status must be ACTIVE or INACTIVE.');
        END IF;
        IF p_target_user_id = p_user_id THEN
            RAISE_APPLICATION_ERROR(-20014, 'You cannot change the status of your own account.');
        END IF;

        SELECT username INTO v_username FROM app_users WHERE user_id = p_target_user_id;

        UPDATE app_users SET status = UPPER(p_status) WHERE user_id = p_target_user_id;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('User ' || v_username || ' is now ' || UPPER(p_status) || '.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'User ' || p_target_user_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END set_user_status;


    PROCEDURE change_role (p_user_id IN NUMBER, p_target_user_id IN NUMBER, p_role_code IN VARCHAR2) IS
        v_role_id  NUMBER;
        v_username VARCHAR2(40);
    BEGIN
        pkg_security.check_access(p_user_id, 'MANAGE_USERS');

        BEGIN
            SELECT role_id INTO v_role_id FROM roles WHERE role_code = UPPER(p_role_code);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20014, 'Role ' || p_role_code || ' does not exist.');
        END;

        SELECT username INTO v_username FROM app_users WHERE user_id = p_target_user_id;

        UPDATE app_users SET role_id = v_role_id WHERE user_id = p_target_user_id;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('User ' || v_username || ' now has role ' || UPPER(p_role_code) || '.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'User ' || p_target_user_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END change_role;

END pkg_admin;
/
