CREATE OR REPLACE PACKAGE BODY pkg_security AS

    PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2) IS
        v_username  VARCHAR2(40);
        v_status    VARCHAR2(10);
        v_role_id   NUMBER;
        v_role_code VARCHAR2(20);
    BEGIN
        SELECT u.username, u.status, u.role_id, r.role_code
        INTO   v_username, v_status, v_role_id, v_role_code
        FROM   app_users u
        JOIN   roles r ON r.role_id = u.role_id
        WHERE  u.user_id = p_user_id;

        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin (rule R1).');
        END IF;

        IF has_permission(v_role_id, p_action) = 'N' THEN
            RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role_code || ' cannot ' || p_action || ' (rule R2).');
        END IF;

        g_user_id := p_user_id;
        DBMS_SESSION.SET_IDENTIFIER(v_username);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'User ' || p_user_id || ' does not exist.');
    END check_access;


    FUNCTION has_permission (p_role_id IN NUMBER, p_action IN VARCHAR2) RETURN VARCHAR2 IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO   v_count
        FROM   role_permissions
        WHERE  role_id = p_role_id
        AND    action_code = UPPER(p_action);

        IF v_count > 0 THEN
            RETURN 'Y';
        ELSE
            RETURN 'N';
        END IF;
    END has_permission;


    PROCEDURE check_site_scope (p_user_id IN NUMBER, p_batch_id IN NUMBER) IS
        v_role_code  VARCHAR2(20);
        v_user_site  NUMBER;
        v_batch_site NUMBER;
        v_batch_code VARCHAR2(20);
    BEGIN
        SELECT r.role_code, u.site_id
        INTO   v_role_code, v_user_site
        FROM   app_users u
        JOIN   roles r ON r.role_id = u.role_id
        WHERE  u.user_id = p_user_id;

        SELECT site_id, batch_code
        INTO   v_batch_site, v_batch_code
        FROM   beef_batches
        WHERE  batch_id = p_batch_id;

        IF v_role_code = 'BUTCHER' AND v_batch_site <> NVL(v_user_site, -1) THEN
            RAISE_APPLICATION_ERROR(-20003, 'Batch ' || v_batch_code || ' belongs to another site (rule R3).');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Batch ' || p_batch_id || ' does not exist.');
    END check_site_scope;


    PROCEDURE check_batch_open (p_batch_id IN NUMBER) IS
        v_status     VARCHAR2(12);
        v_batch_code VARCHAR2(20);
    BEGIN
        SELECT status, batch_code
        INTO   v_status, v_batch_code
        FROM   beef_batches
        WHERE  batch_id = p_batch_id;

        IF v_status IN ('SOLD', 'DISPOSED') THEN
            RAISE_APPLICATION_ERROR(-20022, 'Batch ' || v_batch_code || ' is ' || v_status ||
                                    '. No further action is allowed (rule R10).');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Batch ' || p_batch_id || ' does not exist.');
    END check_batch_open;


    PROCEDURE login (p_username  IN  VARCHAR2,
                     p_password  IN  VARCHAR2,
                     o_user_id   OUT NUMBER,
                     o_role_code OUT VARCHAR2) IS
        v_user  app_users%ROWTYPE;
        v_hash  VARCHAR2(64);
    BEGIN
        SELECT *
        INTO   v_user
        FROM   app_users
        WHERE  username = LOWER(TRIM(p_username));

        SELECT LOWER(RAWTOHEX(STANDARD_HASH(v_user.password_salt || p_password, 'SHA256')))
        INTO   v_hash
        FROM   dual;

        IF v_hash <> v_user.password_hash THEN
            RAISE_APPLICATION_ERROR(-20004, 'Unknown username or wrong password.');
        END IF;

        IF v_user.status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin (rule R1).');
        END IF;

        SELECT role_code INTO o_role_code FROM roles WHERE role_id = v_user.role_id;
        o_user_id := v_user.user_id;

        g_user_id := v_user.user_id;
        DBMS_SESSION.SET_IDENTIFIER(v_user.username);
        UPDATE app_users SET last_login_at = SYSDATE WHERE user_id = v_user.user_id;
        write_audit('LOGIN', 'APP_USERS', v_user.user_id, NULL, v_user.username, 'Login');
        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20004, 'Unknown username or wrong password.');
    END login;


    PROCEDURE write_audit (p_action    IN VARCHAR2,
                           p_table     IN VARCHAR2,
                           p_record_id IN VARCHAR2,
                           p_old_value IN VARCHAR2,
                           p_new_value IN VARCHAR2,
                           p_note      IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value, note)
        VALUES (NVL(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'), USER),
                p_action, p_table, p_record_id,
                SUBSTR(p_old_value, 1, 400), SUBSTR(p_new_value, 1, 400), SUBSTR(p_note, 1, 400));
    END write_audit;

END pkg_security;
/
