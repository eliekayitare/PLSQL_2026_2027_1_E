-- Run as HEHE_RW_PROJECT with F5. Enter the existing demo passwords locally.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
ACCEPT admin_pw CHAR PROMPT 'Admin password: ' HIDE
ACCEPT analyst_pw CHAR PROMPT 'Analyst password: ' HIDE
ACCEPT officer_pw CHAR PROMPT 'Officer password: ' HIDE
DECLARE
    v_id NUMBER;
    v_passed NUMBER := 0;
    PROCEDURE passed(p_message VARCHAR2) IS
    BEGIN
        v_passed := v_passed + 1;
        DBMS_OUTPUT.PUT_LINE('PASS: ' || p_message);
    END;
BEGIN
    pkg_rw_security.logout;
    BEGIN
        v_id := pkg_rw_security.current_user_id;
        RAISE_APPLICATION_ERROR(-20999, 'Unauthenticated access allowed.');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20002 THEN RAISE; END IF;
        passed('Unauthenticated access rejected');
    END;

    pkg_rw_security.login('admin', '&admin_pw');
    pkg_rw_security.check_role('ADMIN');
    passed('Administrator login and role');

    BEGIN
        pkg_rw_security.login('admin', 'deliberately-wrong-password');
        RAISE_APPLICATION_ERROR(-20999, 'Wrong password accepted.');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20012 THEN RAISE; END IF;
        passed('Wrong password rejected');
    END;
    BEGIN
        v_id := pkg_rw_security.current_user_id;
        RAISE_APPLICATION_ERROR(-20999, 'Old session retained.');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20002 THEN RAISE; END IF;
        passed('Failed login clears previous session');
    END;

    pkg_rw_security.login('analyst', '&analyst_pw');
    pkg_rw_security.check_role('ANALYST');
    passed('Analyst login and role');
    BEGIN
        pkg_rw_security.check_role('ADMIN');
        RAISE_APPLICATION_ERROR(-20999, 'Analyst given admin access.');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20004 THEN RAISE; END IF;
        passed('Analyst denied admin access');
    END;

    pkg_rw_security.login('officer', '&officer_pw');
    pkg_rw_security.check_role('OFFICER');
    passed('Officer login and role');
    pkg_rw_security.check_district(12);
    passed('Officer allowed Gasabo');
    BEGIN
        pkg_rw_security.check_district(11);
        RAISE_APPLICATION_ERROR(-20999, 'Officer allowed another district.');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20005 THEN RAISE; END IF;
        passed('Officer denied Nyarugenge');
    END;

    -- Temporarily deactivate the logged-in officer, then undo the change.
    SAVEPOINT before_inactive_test;
    UPDATE app_users SET status = 'INACTIVE' WHERE username = 'officer';
    BEGIN
        v_id := pkg_rw_security.current_user_id;
        RAISE_APPLICATION_ERROR(-20999, 'Inactive user allowed.');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20003 THEN RAISE; END IF;
        passed('Inactive account denied access');
    END;
    ROLLBACK TO before_inactive_test;
    pkg_rw_security.logout;
    BEGIN
        v_id := pkg_rw_security.current_user_id;
        RAISE_APPLICATION_ERROR(-20999, 'Logout failed.');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20002 THEN RAISE; END IF;
        passed('Logout clears session');
    END;
    DBMS_OUTPUT.PUT_LINE('Security tests passed: ' || v_passed || '/11');
EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    pkg_rw_security.logout;
    RAISE;
END;
/
UNDEFINE admin_pw
UNDEFINE analyst_pw
UNDEFINE officer_pw
SELECT username, status FROM app_users ORDER BY username;
SET VERIFY ON
