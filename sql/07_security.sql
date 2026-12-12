-- 07_security.sql  (run in the wildlife connection, with F5)
-- Rule 1: only active users with the right role can perform an action.

------------------------------------------------------------------
-- 1. ROLE_PERMISSIONS: which role may do which action (table 16)
------------------------------------------------------------------
CREATE TABLE role_permissions (
    role_id      NUMBER       CONSTRAINT fk_perm_role REFERENCES roles(role_id),
    action_name  VARCHAR2(30),
    CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, action_name)
);

-- Reporter (1)
INSERT INTO role_permissions VALUES (1, 'SUBMIT_STRIKE');
INSERT INTO role_permissions VALUES (1, 'VIEW_OWN_STRIKES');
-- Wildlife Officer (2)
INSERT INTO role_permissions VALUES (2, 'REVIEW_STRIKE');
INSERT INTO role_permissions VALUES (2, 'RECORD_ACTION');
INSERT INTO role_permissions VALUES (2, 'VIEW_AIRPORT_RISK');
-- Safety Analyst (3)
INSERT INTO role_permissions VALUES (3, 'CLOSE_STRIKE');
INSERT INTO role_permissions VALUES (3, 'RUN_REPORTS');
INSERT INTO role_permissions VALUES (3, 'RUN_PREDICTION');
INSERT INTO role_permissions VALUES (3, 'VIEW_AIRPORT_RISK');
-- Admin (4)
INSERT INTO role_permissions VALUES (4, 'MANAGE_USERS');
INSERT INTO role_permissions VALUES (4, 'MANAGE_REFERENCE');
INSERT INTO role_permissions VALUES (4, 'RUN_LOAD');

------------------------------------------------------------------
-- 2. Test users: one per role, plus one inactive reporter
------------------------------------------------------------------
CREATE SEQUENCE app_users_seq START WITH 100;   -- new users get 100, 101, ...

INSERT INTO app_users (user_id, username, full_name, role_id, home_airport_id, status)
VALUES (1, 'admin_yousif',  'Yousif Abualgasim', 4, NULL,   'ACTIVE');
INSERT INTO app_users (user_id, username, full_name, role_id, home_airport_id, status)
VALUES (2, 'reporter_ali',  'Ali Hassan',        1, NULL,   'ACTIVE');
INSERT INTO app_users (user_id, username, full_name, role_id, home_airport_id, status)
VALUES (3, 'officer_grace', 'Grace Mukamana',    2, 'KDEN', 'ACTIVE');
INSERT INTO app_users (user_id, username, full_name, role_id, home_airport_id, status)
VALUES (4, 'analyst_sam',   'Sam Okoro',         3, NULL,   'ACTIVE');
INSERT INTO app_users (user_id, username, full_name, role_id, home_airport_id, status)
VALUES (5, 'reporter_old',  'Old Reporter',      1, NULL,   'INACTIVE');
COMMIT;

------------------------------------------------------------------
-- 3. pkg_security
------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_security AS
    -- Our own named exceptions, so other code can catch them by name
    e_user_not_found  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_user_not_found, -20003);
    e_inactive_user   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_inactive_user,  -20001);
    e_not_allowed     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_allowed,    -20002);

    -- Call this first in every action. Stops with a clear error if not allowed.
    PROCEDURE check_access(p_user_id IN NUMBER, p_action IN VARCHAR2);

    -- The app user who passed the last check (used by the history triggers)
    FUNCTION current_app_user RETURN VARCHAR2;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

    g_app_user  app_users.username%TYPE;

    PROCEDURE check_access(p_user_id IN NUMBER, p_action IN VARCHAR2) IS
        l_username  app_users.username%TYPE;
        l_status    app_users.status%TYPE;
        l_role_id   roles.role_id%TYPE;
        l_role_name roles.role_name%TYPE;
        l_allowed   NUMBER;
    BEGIN
        -- Who is this user?
        BEGIN
            SELECT u.username, u.status, r.role_id, r.role_name
            INTO   l_username, l_status, l_role_id, l_role_name
            FROM   app_users u
            JOIN   roles r ON r.role_id = u.role_id
            WHERE  u.user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20003, 'User ' || p_user_id || ' does not exist.');
        END;

        -- Inactive accounts cannot do anything
        IF l_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001,
                'Your account (' || l_username || ') is inactive. Contact the admin.');
        END IF;

        -- Is this action allowed for the role?
        SELECT COUNT(*) INTO l_allowed
        FROM   role_permissions
        WHERE  role_id = l_role_id
        AND    action_name = UPPER(p_action);

        IF l_allowed = 0 THEN
            RAISE_APPLICATION_ERROR(-20002,
                'Role ' || l_role_name || ' cannot ' || UPPER(p_action) || ' (rule 1).');
        END IF;

        g_app_user := l_username;   -- remember who is acting
    END check_access;

    FUNCTION current_app_user RETURN VARCHAR2 IS
    BEGIN
        RETURN NVL(g_app_user, USER);   -- no app user yet: fall back to the database user
    END current_app_user;

END pkg_security;
/

------------------------------------------------------------------
-- 4. Tests (run one at a time with Ctrl+Enter, after SET SERVEROUTPUT ON)
------------------------------------------------------------------
-- Allowed: the reporter submits
-- EXEC pkg_security.check_access(2, 'SUBMIT_STRIKE');
-- Inactive account: ORA-20001
-- EXEC pkg_security.check_access(5, 'SUBMIT_STRIKE');
-- Wrong role: ORA-20002
-- EXEC pkg_security.check_access(2, 'CLOSE_STRIKE');
-- Unknown user: ORA-20003
-- EXEC pkg_security.check_access(999, 'SUBMIT_STRIKE');






SET SERVEROUTPUT ON

-- 1. Allowed: the reporter submits (should succeed)
EXEC pkg_security.check_access(2, 'SUBMIT_STRIKE');

-- 2. Inactive account: ORA-20001
EXEC pkg_security.check_access(5, 'SUBMIT_STRIKE');

-- 3. Wrong role, a reporter tries to close: ORA-20002
EXEC pkg_security.check_access(2, 'CLOSE_STRIKE');

-- 4. Unknown user: ORA-20003
EXEC pkg_security.check_access(999, 'SUBMIT_STRIKE');
