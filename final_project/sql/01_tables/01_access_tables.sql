
CREATE TABLE roles (
    role_id      NUMBER GENERATED ALWAYS AS IDENTITY,
    role_code    VARCHAR2(20)  NOT NULL,
    role_name    VARCHAR2(60)  NOT NULL,
    description  VARCHAR2(400),
    CONSTRAINT pk_roles PRIMARY KEY (role_id),
    CONSTRAINT uq_roles_code UNIQUE (role_code),
    CONSTRAINT ck_roles_code CHECK (role_code IN ('ADMIN', 'INSPECTOR', 'BUTCHER', 'TECHNICIAN'))
);

CREATE TABLE role_permissions (
    perm_id      NUMBER GENERATED ALWAYS AS IDENTITY,
    role_id      NUMBER        NOT NULL,
    action_code  VARCHAR2(30)  NOT NULL,
    CONSTRAINT pk_role_permissions PRIMARY KEY (perm_id),
    CONSTRAINT fk_role_permissions_roles FOREIGN KEY (role_id) REFERENCES roles (role_id),
    CONSTRAINT uq_role_permissions_action UNIQUE (role_id, action_code),
    CONSTRAINT ck_role_permissions_action CHECK (action_code = UPPER(action_code))
);

CREATE TABLE sites (
    site_id      NUMBER GENERATED ALWAYS AS IDENTITY,
    site_code    VARCHAR2(20)  NOT NULL,
    site_name    VARCHAR2(100) NOT NULL,
    site_type    VARCHAR2(20)  NOT NULL,
    district     VARCHAR2(60),
    status       VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL,
    CONSTRAINT pk_sites PRIMARY KEY (site_id),
    CONSTRAINT uq_sites_code UNIQUE (site_code),
    CONSTRAINT ck_sites_type CHECK (site_type IN ('BUTCHERY', 'MARKET_STALL', 'COLD_ROOM', 'LAB')),
    CONSTRAINT ck_sites_status CHECK (status IN ('ACTIVE', 'CLOSED'))
);

CREATE TABLE app_users (
    user_id        NUMBER GENERATED ALWAYS AS IDENTITY,
    username       VARCHAR2(40)  NOT NULL,
    full_name      VARCHAR2(100) NOT NULL,
    email          VARCHAR2(120) NOT NULL,
    password_salt  VARCHAR2(32)  NOT NULL,
    password_hash  VARCHAR2(64)  NOT NULL,
    role_id        NUMBER        NOT NULL,
    site_id        NUMBER,
    status         VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL,
    created_at     DATE          DEFAULT SYSDATE NOT NULL,
    last_login_at  DATE,
    CONSTRAINT pk_app_users PRIMARY KEY (user_id),
    CONSTRAINT fk_app_users_roles FOREIGN KEY (role_id) REFERENCES roles (role_id),
    CONSTRAINT fk_app_users_sites FOREIGN KEY (site_id) REFERENCES sites (site_id),
    CONSTRAINT uq_app_users_username UNIQUE (username),
    CONSTRAINT uq_app_users_email UNIQUE (email),
    CONSTRAINT ck_app_users_status CHECK (status IN ('ACTIVE', 'INACTIVE')),
    CONSTRAINT ck_app_users_username CHECK (username = LOWER(username))
);
