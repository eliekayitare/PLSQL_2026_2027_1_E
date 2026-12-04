--CREATE CONTEXT dqms_ctx
--USING dqms_auth_pkg;

CREATE OR REPLACE PACKAGE dqms_auth_pkg AS

    PROCEDURE login (
        p_username IN system_users.username%TYPE,
        p_password IN VARCHAR2
    );

    PROCEDURE logout;

    PROCEDURE assert_role (
        p_staff_id IN staff.staff_id%TYPE,
        p_role_id  IN system_users.role_id%TYPE
    );

    PROCEDURE assert_any_role (
        p_staff_id IN staff.staff_id%TYPE,
        p_role_1   IN system_users.role_id%TYPE,
        p_role_2   IN system_users.role_id%TYPE,
        p_role_3   IN system_users.role_id%TYPE
    );

END dqms_auth_pkg;
/
