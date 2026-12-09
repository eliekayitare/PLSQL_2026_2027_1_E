CREATE OR REPLACE PACKAGE agrifin_auth_pkg AUTHID DEFINER AS
    -- Password verification stays in the trusted Python API; only hashes cross
    -- the database boundary, and session registration follows successful login.
    FUNCTION get_password_hash(p_username IN VARCHAR2) RETURN VARCHAR2;

    PROCEDURE register_session(
        p_username          IN VARCHAR2,
        p_session_token_hash IN RAW,
        p_expires_at        IN TIMESTAMP WITH TIME ZONE
    );
    PROCEDURE set_current_session(p_session_token_hash IN RAW);
    PROCEDURE clear_current_session;
    PROCEDURE revoke_session(p_session_token_hash IN RAW);

    FUNCTION get_current_user_id RETURN NUMBER;
    FUNCTION is_session_valid RETURN BOOLEAN;
    FUNCTION has_role(p_role_name IN VARCHAR2) RETURN BOOLEAN;
    PROCEDURE require_role(p_role_name IN VARCHAR2);

    FUNCTION is_active_farmer(p_farmer_id IN NUMBER) RETURN BOOLEAN;
    PROCEDURE validate_farmer_active(p_farmer_id IN NUMBER);
    PROCEDURE require_farmer_access(p_farmer_id IN NUMBER);

    PROCEDURE log_security_event(
        p_event_type IN VARCHAR2,
        p_details    IN VARCHAR2 DEFAULT NULL
    );
END agrifin_auth_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_auth_pkg AS
    FUNCTION get_password_hash(p_username IN VARCHAR2) RETURN VARCHAR2 IS
        l_password_hash app_users.password_hash%TYPE;
    BEGIN
        SELECT password_hash
        INTO l_password_hash
        FROM app_users
        WHERE UPPER(username) = UPPER(p_username)
          AND status = 'ACTIVE';

        RETURN l_password_hash;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Account is unavailable.'
            );
            RAISE;
    END get_password_hash;

    PROCEDURE register_session(
        p_username           IN VARCHAR2,
        p_session_token_hash IN RAW,
        p_expires_at         IN TIMESTAMP WITH TIME ZONE
    ) IS
        l_app_user_id app_users.app_user_id%TYPE;
    BEGIN
        IF p_session_token_hash IS NULL
            OR LENGTH(RAWTOHEX(p_session_token_hash)) <> 64
            OR p_expires_at IS NULL
            OR p_expires_at <= SYSTIMESTAMP
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A SHA-256 token hash and future expiry are required.'
            );
        END IF;

        SELECT app_user_id
        INTO l_app_user_id
        FROM app_users
        WHERE UPPER(username) = UPPER(p_username)
          AND status = 'ACTIVE';

        INSERT INTO app_sessions (
            session_token_hash,
            app_user_id,
            expires_at
        )
        VALUES (
            p_session_token_hash,
            l_app_user_id,
            p_expires_at
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Account is unavailable.'
            );
    END register_session;

    PROCEDURE set_current_session(p_session_token_hash IN RAW) IS
        l_validated_hash app_sessions.session_token_hash%TYPE;
    BEGIN
        DBMS_SESSION.CLEAR_IDENTIFIER;

        IF p_session_token_hash IS NULL
            OR LENGTH(RAWTOHEX(p_session_token_hash)) <> 64
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Invalid session token.'
            );
        END IF;

        SELECT s.session_token_hash
        INTO l_validated_hash
        FROM app_sessions s
        JOIN app_users u ON u.app_user_id = s.app_user_id
        WHERE s.session_token_hash = p_session_token_hash
          AND s.revoked_at IS NULL
          AND s.expires_at > SYSTIMESTAMP
          AND u.status = 'ACTIVE';

        DBMS_SESSION.SET_IDENTIFIER(RAWTOHEX(l_validated_hash));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Session is invalid, expired, revoked, or inactive.'
            );
            RAISE;
    END set_current_session;

    PROCEDURE clear_current_session IS
    BEGIN
        DBMS_SESSION.CLEAR_IDENTIFIER;
    END clear_current_session;

    PROCEDURE revoke_session(p_session_token_hash IN RAW) IS
    BEGIN
        UPDATE app_sessions
        SET revoked_at = SYSTIMESTAMP
        WHERE session_token_hash = p_session_token_hash
          AND revoked_at IS NULL;

        IF SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER') =
            RAWTOHEX(p_session_token_hash)
        THEN
            DBMS_SESSION.CLEAR_IDENTIFIER;
        END IF;
    END revoke_session;

    FUNCTION is_session_valid RETURN BOOLEAN IS
        l_client_identifier VARCHAR2(64);
        l_count             PLS_INTEGER;
    BEGIN
        l_client_identifier :=
            SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER');

        IF l_client_identifier IS NULL
            OR NOT REGEXP_LIKE(l_client_identifier, '^[0-9A-Fa-f]{64}$')
        THEN
            RETURN FALSE;
        END IF;

        SELECT COUNT(*)
        INTO l_count
        FROM app_sessions s
        JOIN app_users u ON u.app_user_id = s.app_user_id
        WHERE s.session_token_hash = HEXTORAW(l_client_identifier)
          AND s.revoked_at IS NULL
          AND s.expires_at > SYSTIMESTAMP
          AND u.status = 'ACTIVE';

        RETURN l_count = 1;
    END is_session_valid;

    FUNCTION get_current_user_id RETURN NUMBER IS
        l_app_user_id app_users.app_user_id%TYPE;
        l_client_identifier VARCHAR2(64);
    BEGIN
        IF NOT is_session_valid THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'No valid application session is active.'
            );
        END IF;

        l_client_identifier :=
            SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER');

        SELECT s.app_user_id
        INTO l_app_user_id
        FROM app_sessions s
        JOIN app_users u ON u.app_user_id = s.app_user_id
        WHERE s.session_token_hash = HEXTORAW(l_client_identifier)
          AND s.revoked_at IS NULL
          AND s.expires_at > SYSTIMESTAMP
          AND u.status = 'ACTIVE';

        RETURN l_app_user_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'No valid application session is active.'
            );
            RAISE;
    END get_current_user_id;

    FUNCTION has_role(p_role_name IN VARCHAR2) RETURN BOOLEAN IS
        l_app_user_id app_users.app_user_id%TYPE;
        l_count       PLS_INTEGER;
    BEGIN
        IF NOT is_session_valid OR p_role_name IS NULL THEN
            RETURN FALSE;
        END IF;

        l_app_user_id := get_current_user_id;

        SELECT COUNT(*)
        INTO l_count
        FROM app_user_roles ur
        JOIN app_roles r ON r.role_id = ur.role_id
        WHERE ur.app_user_id = l_app_user_id
          AND ur.is_active = 'Y'
          AND UPPER(r.role_name) = UPPER(p_role_name);

        RETURN l_count > 0;
    END has_role;

    PROCEDURE require_role(p_role_name IN VARCHAR2) IS
    BEGIN
        IF NOT is_session_valid THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'No valid application session is active.'
            );
        END IF;

        IF NOT has_role(p_role_name) THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Required role is not assigned: ' || p_role_name
            );
        END IF;
    END require_role;

    FUNCTION is_active_farmer(p_farmer_id IN NUMBER) RETURN BOOLEAN IS
        l_status farmers.status%TYPE;
    BEGIN
        SELECT status
        INTO l_status
        FROM farmers
        WHERE farmer_id = p_farmer_id;

        RETURN l_status = 'ACTIVE';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(-20002);
            RAISE;
    END is_active_farmer;

    PROCEDURE validate_farmer_active(p_farmer_id IN NUMBER) IS
    BEGIN
        IF NOT is_active_farmer(p_farmer_id) THEN
            agrifin_exceptions_pkg.raise_error(-20001);
        END IF;
    END validate_farmer_active;

    PROCEDURE require_farmer_access(p_farmer_id IN NUMBER) IS
        l_app_user_id   app_users.app_user_id%TYPE;
        l_user_farmer_id app_users.farmer_id%TYPE;
    BEGIN
        l_app_user_id := get_current_user_id;

        IF has_role('SYSTEM_ADMIN') OR has_role('MARKET_OFFICER') THEN
            RETURN;
        END IF;

        IF NOT has_role('FARMER') THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A farmer, market officer, or system admin role is required.'
            );
        END IF;

        SELECT farmer_id
        INTO l_user_farmer_id
        FROM app_users
        WHERE app_user_id = l_app_user_id;

        IF l_user_farmer_id IS NULL OR l_user_farmer_id <> p_farmer_id THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Farmers may access only their own records.'
            );
        END IF;
    END require_farmer_access;

    PROCEDURE log_security_event(
        p_event_type IN VARCHAR2,
        p_details    IN VARCHAR2
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        l_changed_by VARCHAR2(100);
    BEGIN
        IF p_event_type IS NULL THEN
            agrifin_exceptions_pkg.raise_error(
                -20010,
                'Security event type is required.'
            );
        END IF;

        l_changed_by := SYS_CONTEXT('USERENV', 'SESSION_USER');
        IF is_session_valid THEN
            SELECT u.username
            INTO l_changed_by
            FROM app_sessions s
            JOIN app_users u ON u.app_user_id = s.app_user_id
            WHERE s.session_token_hash = HEXTORAW(
                SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER')
            );
        END IF;

        INSERT INTO transaction_audit (
            table_name,
            action,
            new_values,
            changed_by,
            changed_at
        )
        VALUES (
            'SECURITY_EVENT',
            'INSERT',
            SUBSTR('event=' || p_event_type || '; details=' || p_details, 1, 4000),
            l_changed_by,
            SYSTIMESTAMP
        );

        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            agrifin_exceptions_pkg.raise_error(
                -20010,
                SUBSTR(SQLERRM, 1, 450)
            );
    END log_security_event;
END agrifin_auth_pkg;
/
