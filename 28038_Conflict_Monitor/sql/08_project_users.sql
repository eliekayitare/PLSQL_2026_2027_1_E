-- Run once in the CONFLICT_MONITOR schema.
-- Each account is associated with an actual Oracle login name.
CREATE TABLE project_users (
    oracle_username VARCHAR2(128) NOT NULL,
    display_name VARCHAR2(150) NOT NULL,
    role_name VARCHAR2(20) NOT NULL,
    account_status VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT project_users_pk PRIMARY KEY (oracle_username),
    CONSTRAINT project_users_name_ck CHECK (oracle_username = UPPER(oracle_username)),
    CONSTRAINT project_users_role_ck CHECK (role_name IN ('ADMIN', 'DATA_OFFICER', 'ANALYST')),
    CONSTRAINT project_users_status_ck CHECK (account_status IN ('ACTIVE', 'INACTIVE'))
);

-- Bootstrap the schema owner as the initial project administrator.
INSERT INTO project_users (oracle_username, display_name, role_name)
VALUES ('CONFLICT_MONITOR', 'Project administrator', 'ADMIN');
COMMIT;

SELECT oracle_username, display_name, role_name, account_status FROM project_users;
