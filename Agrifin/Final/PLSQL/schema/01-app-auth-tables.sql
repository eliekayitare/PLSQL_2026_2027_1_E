-- Application identities for the future Python API.
-- Never store plaintext passwords. Store only a password hash produced by the
-- API's approved password-hashing library.
-- Run once after 00-schema.sql in a development schema, as a standalone script.
-- This seeds role names only; it creates no users or login credentials.

CREATE TABLE app_users (
    app_user_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username     VARCHAR2(100) NOT NULL,
    password_hash VARCHAR2(255) NOT NULL,
    farmer_id    NUMBER UNIQUE REFERENCES farmers(farmer_id),
    status       VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
    created_at   TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_app_user_status
        CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

CREATE UNIQUE INDEX uq_app_users_username_ci
    ON app_users (UPPER(username));

CREATE TABLE app_roles (
    role_id   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    role_name VARCHAR2(30) NOT NULL UNIQUE,
    CONSTRAINT chk_app_role_name
        CHECK (role_name IN ('FARMER', 'MARKET_OFFICER', 'SYSTEM_ADMIN'))
);

CREATE TABLE app_user_roles (
    app_user_id NUMBER NOT NULL REFERENCES app_users(app_user_id),
    role_id     NUMBER NOT NULL REFERENCES app_roles(role_id),
    is_active   CHAR(1) DEFAULT 'Y' NOT NULL,
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_app_user_roles PRIMARY KEY (app_user_id, role_id),
    CONSTRAINT chk_app_user_role_active CHECK (is_active IN ('Y', 'N'))
);

CREATE TABLE app_sessions (
    session_token_hash RAW(32) PRIMARY KEY,
    app_user_id        NUMBER NOT NULL REFERENCES app_users(app_user_id),
    created_at         TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    expires_at         TIMESTAMP WITH TIME ZONE NOT NULL,
    revoked_at         TIMESTAMP WITH TIME ZONE,
    CONSTRAINT chk_app_session_expiry CHECK (expires_at > created_at)
);

MERGE INTO app_roles target
USING (
    SELECT 'FARMER' AS role_name FROM dual
    UNION ALL SELECT 'MARKET_OFFICER' FROM dual
    UNION ALL SELECT 'SYSTEM_ADMIN' FROM dual
) source
ON (target.role_name = source.role_name)
WHEN NOT MATCHED THEN
    INSERT (role_name) VALUES (source.role_name);

COMMIT;
