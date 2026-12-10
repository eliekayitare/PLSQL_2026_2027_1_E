-- =====================================================================
-- AeroState: 01_reference_tables.sql
-- Run as AEROSTATE (connection to XEPDB1).
-- Tables: ROLES, CARRIERS, AIRPORTS, ROUTES, USERS
-- =====================================================================

-- ---------- ROLES (lookup) ----------
CREATE TABLE roles (
  role_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  role_name  VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_roles       PRIMARY KEY (role_id),
  CONSTRAINT uq_roles_name  UNIQUE (role_name)
);

-- ---------- CARRIERS ----------
CREATE TABLE carriers (
  carrier_code  VARCHAR2(3)  NOT NULL,
  carrier_name  VARCHAR2(60) NOT NULL,
  is_active     CHAR(1)      DEFAULT 'Y' NOT NULL,
  CONSTRAINT pk_carriers     PRIMARY KEY (carrier_code),
  CONSTRAINT ck_carr_active  CHECK (is_active IN ('Y','N'))
);

-- ---------- AIRPORTS ----------
CREATE TABLE airports (
  airport_code  VARCHAR2(3)  NOT NULL,
  city_name     VARCHAR2(80) NOT NULL,
  state_code    VARCHAR2(2),
  CONSTRAINT pk_airports PRIMARY KEY (airport_code)
);

-- ---------- ROUTES ----------
CREATE TABLE routes (
  route_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  origin_code     VARCHAR2(3) NOT NULL,
  dest_code       VARCHAR2(3) NOT NULL,
  distance_miles  NUMBER(6)   NOT NULL,
  CONSTRAINT pk_routes        PRIMARY KEY (route_id),
  CONSTRAINT fk_route_origin  FOREIGN KEY (origin_code) REFERENCES airports (airport_code),
  CONSTRAINT fk_route_dest    FOREIGN KEY (dest_code)   REFERENCES airports (airport_code),
  CONSTRAINT uq_route_pair    UNIQUE (origin_code, dest_code),
  CONSTRAINT ck_route_diff    CHECK (origin_code <> dest_code),
  CONSTRAINT ck_route_dist    CHECK (distance_miles > 0)
);

-- ---------- USERS ----------
CREATE TABLE users (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  username    VARCHAR2(30) NOT NULL,
  full_name   VARCHAR2(80) NOT NULL,
  role_id     NUMBER       NOT NULL,
  status      VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
  created_at  DATE         DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_users        PRIMARY KEY (user_id),
  CONSTRAINT uq_users_name   UNIQUE (username),
  CONSTRAINT fk_users_role   FOREIGN KEY (role_id) REFERENCES roles (role_id),
  CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE','INACTIVE'))
);

-- ---------- Seed data ----------
INSERT INTO roles (role_name) VALUES ('ADMIN');
INSERT INTO roles (role_name) VALUES ('CONTROLLER');
INSERT INTO roles (role_name) VALUES ('AGENT');

INSERT INTO users (username, full_name, role_id, status)
  SELECT 'admin1',      'System Administrator',  role_id, 'ACTIVE'   FROM roles WHERE role_name = 'ADMIN';
INSERT INTO users (username, full_name, role_id, status)
  SELECT 'controller1', 'Operations Controller', role_id, 'ACTIVE'   FROM roles WHERE role_name = 'CONTROLLER';
INSERT INTO users (username, full_name, role_id, status)
  SELECT 'agent1',      'Passenger Agent',       role_id, 'ACTIVE'   FROM roles WHERE role_name = 'AGENT';
INSERT INTO users (username, full_name, role_id, status)
  SELECT 'agent_off',   'Inactive Agent (test)', role_id, 'INACTIVE' FROM roles WHERE role_name = 'AGENT';

COMMIT;

-- ---------- Check ----------
SELECT u.username, r.role_name, u.status
FROM   users u JOIN roles r ON r.role_id = u.role_id
ORDER  BY u.user_id;
