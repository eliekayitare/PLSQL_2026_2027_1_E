-- Name: ISIMBI KABERA Ghislaine | Student ID: 28036
-- Purpose: Register the Marketing Manager and allow access to reports.

-- Task 1: Register the Oracle login in the application.
BEGIN
    admin_pkg.set_user_access('SOCIAL_MANAGER_28036', 'MANAGER', 'Y');
    COMMIT;
END;
/

-- Task 2: Let the manager call the reporting package.
-- The package checks the role before each action.
GRANT EXECUTE ON report_pkg TO social_manager_28036;

-- Task 3: Verify the role and account status.
SELECT oracle_username, role_code, active_flag
FROM app_users
WHERE oracle_username = 'SOCIAL_MANAGER_28036';

--TESTING PERMISSIONS
-- Run as SOCIAL_MANAGER_28036 in XEPDB1.
SET SERVEROUTPUT ON

SELECT SYS_CONTEXT('USERENV', 'SESSION_USER') AS actual_login
FROM dual;

BEGIN
    social_28036.report_pkg.show_forecasts;
END;
/
