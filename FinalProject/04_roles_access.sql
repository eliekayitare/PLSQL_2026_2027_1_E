/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 04_roles_access.sql
  Purpose : Roles, permissions, application users, the rule limits (pkg_rules)
            and the access check used by every user action (pkg_access)
  Run as  : youth_jobs

  Custom error codes:
    ORA-20001  account is inactive
    ORA-20002  role is not allowed to do this action
    ORA-20003  user does not exist
*/

SET SERVEROUTPUT ON

INSERT INTO roles (role_name) VALUES ('ADMIN');
INSERT INTO roles (role_name) VALUES ('DISTRICT_OFFICER');
INSERT INTO roles (role_name) VALUES ('POLICY_ANALYST');
INSERT INTO roles (role_name) VALUES ('JOB_SEEKER');

INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'MANAGE_USERS' FROM roles WHERE role_name = 'ADMIN';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'LOAD_DATA' FROM roles WHERE role_name = 'ADMIN';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'VIEW_REPORTS' FROM roles WHERE role_name = 'ADMIN';

INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'CREATE_PROGRAM' FROM roles WHERE role_name = 'DISTRICT_OFFICER';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'CLOSE_PROGRAM' FROM roles WHERE role_name = 'DISTRICT_OFFICER';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'VIEW_PROGRAMS' FROM roles WHERE role_name = 'DISTRICT_OFFICER';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'VIEW_REPORTS' FROM roles WHERE role_name = 'DISTRICT_OFFICER';

INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'VIEW_REPORTS' FROM roles WHERE role_name = 'POLICY_ANALYST';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'RUN_PREDICTION' FROM roles WHERE role_name = 'POLICY_ANALYST';

INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'VIEW_PROGRAMS' FROM roles WHERE role_name = 'JOB_SEEKER';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'ENROLL_PROGRAM' FROM roles WHERE role_name = 'JOB_SEEKER';
INSERT INTO role_permissions (role_id, action_name)
SELECT role_id, 'VIEW_DISTRICT' FROM roles WHERE role_name = 'JOB_SEEKER';

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'admin_eric', 'Eric Mugisha', r.role_id, NULL, 'ACTIVE'
FROM roles r WHERE r.role_name = 'ADMIN';

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'officer_gasabo', 'Aline Uwase', r.role_id, d.district_id, 'ACTIVE'
FROM roles r, districts d WHERE r.role_name = 'DISTRICT_OFFICER' AND d.district_name = 'Gasabo';

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'officer_rubavu', 'Jean Habimana', r.role_id, d.district_id, 'ACTIVE'
FROM roles r, districts d WHERE r.role_name = 'DISTRICT_OFFICER' AND d.district_name = 'Rubavu';

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'officer_musanze', 'Claude Niyonzima', r.role_id, d.district_id, 'INACTIVE'
FROM roles r, districts d WHERE r.role_name = 'DISTRICT_OFFICER' AND d.district_name = 'Musanze';

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'analyst_grace', 'Grace Ingabire', r.role_id, NULL, 'ACTIVE'
FROM roles r WHERE r.role_name = 'POLICY_ANALYST';

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'seeker_patrick', 'Patrick Mugabo', r.role_id, d.district_id, 'ACTIVE'
FROM roles r, districts d WHERE r.role_name = 'JOB_SEEKER' AND d.district_name = 'Rubavu';

INSERT INTO app_users (username, full_name, role_id, district_id, status)
SELECT 'seeker_diane', 'Diane Umutoni', r.role_id, d.district_id, 'ACTIVE'
FROM roles r, districts d WHERE r.role_name = 'JOB_SEEKER' AND d.district_name = 'Gasabo';

COMMIT;

CREATE OR REPLACE PACKAGE pkg_rules AS
  c_min_working_age  CONSTANT NUMBER := 16;
  c_youth_max_age    CONSTANT NUMBER := 30;
  c_max_week_hours   CONSTANT NUMBER := 168;
  c_long_week_hours  CONSTANT NUMBER := 84;
  c_min_unemp_pct    CONSTANT NUMBER := 10;
END pkg_rules;
/

CREATE OR REPLACE PACKAGE pkg_access AS
  e_inactive     EXCEPTION;
  e_not_allowed  EXCEPTION;
  e_no_user      EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_inactive, -20001);
  PRAGMA EXCEPTION_INIT(e_not_allowed, -20002);
  PRAGMA EXCEPTION_INIT(e_no_user, -20003);

  g_current_user VARCHAR2(30) := 'SYSTEM_LOAD';

  PROCEDURE check_access (p_user_id NUMBER, p_action VARCHAR2);
  FUNCTION  get_role (p_user_id NUMBER) RETURN VARCHAR2;
  FUNCTION  get_user_district (p_user_id NUMBER) RETURN NUMBER;
END pkg_access;
/

CREATE OR REPLACE PACKAGE BODY pkg_access AS

  PROCEDURE check_access (p_user_id NUMBER, p_action VARCHAR2) IS
    v_username VARCHAR2(30);
    v_status   VARCHAR2(10);
    v_role     VARCHAR2(30);
    v_allowed  NUMBER;
  BEGIN
    BEGIN
      SELECT u.username, u.status, r.role_name
      INTO v_username, v_status, v_role
      FROM app_users u
      JOIN roles r ON r.role_id = u.role_id
      WHERE u.user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'User ' || p_user_id || ' does not exist.');
    END;

    IF v_status = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account (' || v_username || ') is inactive. Contact the admin.');
    END IF;

    SELECT COUNT(*) INTO v_allowed
    FROM role_permissions p
    JOIN roles r ON r.role_id = p.role_id
    WHERE r.role_name = v_role
      AND p.action_name = p_action;

    IF v_allowed = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role || ' cannot ' || p_action || '.');
    END IF;

    g_current_user := v_username;
  END check_access;

  FUNCTION get_role (p_user_id NUMBER) RETURN VARCHAR2 IS
    v_role VARCHAR2(30);
  BEGIN
    SELECT r.role_name INTO v_role
    FROM app_users u JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_user_id;
    RETURN v_role;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END get_role;

  FUNCTION get_user_district (p_user_id NUMBER) RETURN NUMBER IS
    v_district NUMBER;
  BEGIN
    SELECT district_id INTO v_district FROM app_users WHERE user_id = p_user_id;
    RETURN v_district;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END get_user_district;

END pkg_access;
/

SELECT u.user_id, u.username, r.role_name, d.district_name, u.status
FROM app_users u
JOIN roles r ON r.role_id = u.role_id
LEFT JOIN districts d ON d.district_id = u.district_id
ORDER BY u.user_id;

SELECT r.role_name, p.action_name
FROM role_permissions p JOIN roles r ON r.role_id = p.role_id
ORDER BY r.role_name, p.action_name;
