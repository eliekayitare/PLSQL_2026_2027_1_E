-- ===========================================
-- SCRIPT  : 07_seed_live_layer.sql
-- Phase   : 4 - permissions, demo accounts and bikes (live layer)
-- Rules   : R6 (who may do what), S3
-- Author  : Kavumbagu Nicolas | ID: 28289
-- Re-runnable: clears the live layer first (historical trips untouched)
-- ===========================================
SET SERVEROUTPUT ON

-- 14th table: which role may do which action
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name = 'ROLE_PERMISSIONS') LOOP
        EXECUTE IMMEDIATE 'DROP TABLE role_permissions PURGE';
    END LOOP;
END;
/

CREATE TABLE role_permissions (
    role_id     NUMBER(2)    NOT NULL CONSTRAINT fk_perm_role REFERENCES roles(role_id),
    action_code VARCHAR2(30) NOT NULL,
    CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, action_code)
);

-- clear the live layer (children first)
DELETE FROM rentals;
DELETE FROM repair_log;
DELETE FROM station_alerts;
DELETE FROM bikes;
DELETE FROM app_users;
UPDATE stations SET docked_bikes = 0;

-- permissions: RIDER = 1, TECHNICIAN = 2, MANAGER = 3
INSERT INTO role_permissions VALUES (1, 'RENT_BIKE');
INSERT INTO role_permissions VALUES (1, 'RETURN_BIKE');
INSERT INTO role_permissions VALUES (1, 'VIEW_OWN_TRIPS');
INSERT INTO role_permissions VALUES (2, 'MARK_BROKEN');
INSERT INTO role_permissions VALUES (2, 'MARK_REPAIRED');
INSERT INTO role_permissions VALUES (2, 'VIEW_REPAIRS');
INSERT INTO role_permissions VALUES (3, 'ADD_ACCOUNT');
INSERT INTO role_permissions VALUES (3, 'DEACTIVATE_ACCOUNT');
INSERT INTO role_permissions VALUES (3, 'ACTIVATE_ACCOUNT');
INSERT INTO role_permissions VALUES (3, 'CHANGE_CAPACITY');
INSERT INTO role_permissions VALUES (3, 'VIEW_REPORTS');
INSERT INTO role_permissions VALUES (3, 'VIEW_PREDICTIONS');
INSERT INTO role_permissions VALUES (3, 'VIEW_REPAIRS');

-- demo accounts: one per role, plus inactive accounts to test R1 / S2
INSERT INTO app_users (username, full_name, email, role_id, is_active)
VALUES ('mgr_nicolas',  'Nicolas Kavumbagu', 'nicolas@bikeflow.test', 3, 'Y');
INSERT INTO app_users (username, full_name, email, role_id, is_active)
VALUES ('tech_aline',   'Aline Uwase',       'aline@bikeflow.test',   2, 'Y');
INSERT INTO app_users (username, full_name, email, role_id, is_active)
VALUES ('tech_eric',    'Eric Mugisha',      'eric@bikeflow.test',    2, 'N');
INSERT INTO app_users (username, full_name, email, role_id, is_active)
VALUES ('rider_jean',   'Jean Habimana',     'jean@bikeflow.test',    1, 'Y');
INSERT INTO app_users (username, full_name, email, role_id, is_active)
VALUES ('rider_grace',  'Grace Ingabire',    'grace@bikeflow.test',   1, 'Y');
INSERT INTO app_users (username, full_name, email, role_id, is_active)
VALUES ('rider_paul',   'Paul Niyonzima',    'paul@bikeflow.test',    1, 'Y');
INSERT INTO app_users (username, full_name, email, role_id, is_active)
VALUES ('rider_old',    'Old Account',       'old@bikeflow.test',     1, 'N');

-- bikes: each station starts half full; about 30% classic, 70% electric
INSERT INTO bikes (bike_code, bike_type_id, station_id, status)
SELECT 'BK' || LPAD(ROW_NUMBER() OVER (ORDER BY s.station_id, g.n), 5, '0'),
       CASE WHEN MOD(g.n, 10) < 3 THEN 1 ELSE 2 END,
       s.station_id,
       'AVAILABLE'
FROM   stations s
JOIN   (SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 60) g
       ON g.n <= FLOOR(s.capacity / 2);

-- docked_bikes must match the bikes really parked at each station
UPDATE stations s
SET    s.docked_bikes = (SELECT COUNT(*) FROM bikes b WHERE b.station_id = s.station_id);

COMMIT;

-- checks
SELECT r.role_name, COUNT(p.action_code) AS permissions
FROM   roles r
LEFT JOIN role_permissions p ON p.role_id = r.role_id
GROUP  BY r.role_name
ORDER  BY r.role_name;

SELECT u.username, r.role_name, u.is_active
FROM   app_users u
JOIN   roles r ON r.role_id = u.role_id
ORDER  BY r.role_name, u.username;

SELECT t.type_code, COUNT(*) AS bikes
FROM   bikes b
JOIN   bike_types t ON t.bike_type_id = b.bike_type_id
GROUP  BY t.type_code;

SELECT SUM(capacity) AS total_docks, SUM(docked_bikes) AS bikes_docked
FROM   stations;