CREATE TABLE role_permissions (
    action_code  VARCHAR2(30) CONSTRAINT nn_perm_action NOT NULL,
    role_id      NUMBER(2)    CONSTRAINT nn_perm_role NOT NULL
                              CONSTRAINT fk_perm_role REFERENCES roles (role_id),
    CONSTRAINT pk_role_permissions PRIMARY KEY (action_code, role_id)
);

INSERT INTO roles (role_id, role_name, description)
VALUES (1, 'TRACK_INSPECTOR', 'Audits circuit accidents and speed records, logs inspection reports, flags risk circuits');
INSERT INTO roles (role_id, role_name, description)
VALUES (2, 'TEAM_SAFETY_OFFICER', 'Submits breakdown reports, logs pit stop safety incidents, monitors constructor reliability');
INSERT INTO roles (role_id, role_name, description)
VALUES (3, 'FIA_ADMIN', 'Approves or suspends circuit certification, overrides locked seasons with audit notes, manages accounts');

INSERT INTO role_permissions (action_code, role_id)
SELECT a.action_code, r.role_id
FROM (SELECT 'LOG_INSPECTION' AS action_code, 'TRACK_INSPECTOR' AS role_name FROM dual
      UNION ALL SELECT 'LOG_INSPECTION', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'FLAG_CIRCUIT', 'TRACK_INSPECTOR' FROM dual
      UNION ALL SELECT 'FLAG_CIRCUIT', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'REPORT_BREAKDOWN', 'TEAM_SAFETY_OFFICER' FROM dual
      UNION ALL SELECT 'REPORT_BREAKDOWN', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'LOG_PIT_INCIDENT', 'TEAM_SAFETY_OFFICER' FROM dual
      UNION ALL SELECT 'LOG_PIT_INCIDENT', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'VIEW_RELIABILITY', 'TEAM_SAFETY_OFFICER' FROM dual
      UNION ALL SELECT 'VIEW_RELIABILITY', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'VIEW_DATA', 'TRACK_INSPECTOR' FROM dual
      UNION ALL SELECT 'VIEW_DATA', 'TEAM_SAFETY_OFFICER' FROM dual
      UNION ALL SELECT 'VIEW_DATA', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'APPROVE_CERT', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'SUSPEND_CERT', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'UNLOCK_SEASON', 'FIA_ADMIN' FROM dual
      UNION ALL SELECT 'MANAGE_USER', 'FIA_ADMIN' FROM dual) a
JOIN roles r ON r.role_name = a.role_name;

INSERT INTO app_users (username, full_name, role_id, constructor_id, account_status)
VALUES ('insp_anna', 'Anna Inspector', 1, NULL, 'ACTIVE');
INSERT INTO app_users (username, full_name, role_id, constructor_id, account_status)
VALUES ('insp_paul', 'Paul Inspector', 1, NULL, 'INACTIVE');
INSERT INTO app_users (username, full_name, role_id, constructor_id, account_status)
VALUES ('team_ferrari', 'Ferrari Safety Officer', 2,
        (SELECT constructor_id FROM constructors WHERE constructor_ref = 'ferrari'), 'ACTIVE');
INSERT INTO app_users (username, full_name, role_id, constructor_id, account_status)
VALUES ('team_mclaren', 'McLaren Safety Officer', 2,
        (SELECT constructor_id FROM constructors WHERE constructor_ref = 'mclaren'), 'ACTIVE');
INSERT INTO app_users (username, full_name, role_id, constructor_id, account_status)
VALUES ('fia_director', 'FIA Director', 3, NULL, 'ACTIVE');

COMMIT;

SELECT u.username, r.role_name, u.account_status, c.name AS team
FROM app_users u
JOIN roles r ON r.role_id = u.role_id
LEFT JOIN constructors c ON c.constructor_id = u.constructor_id
ORDER BY u.user_id;

SELECT COUNT(*) AS permission_rows FROM role_permissions;
