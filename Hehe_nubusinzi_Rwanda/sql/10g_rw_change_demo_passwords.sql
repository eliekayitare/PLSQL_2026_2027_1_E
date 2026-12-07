-- Run locally as HEHE_RW_PROJECT with F5 after 10f compiles successfully.
-- Local demonstration only: shared passwords are permitted. Use 12+ characters.
-- For this script, use letters,
-- numbers and symbols such as @ ! _ - only (no quotes, ampersands or spaces).
SET SERVEROUTPUT ON
SET ECHO OFF
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
ACCEPT old_admin_pw CHAR PROMPT 'Current admin password: ' HIDE
ACCEPT new_admin_pw CHAR PROMPT 'New admin password: ' HIDE
ACCEPT new_analyst_pw CHAR PROMPT 'New analyst password: ' HIDE
ACCEPT new_officer_pw CHAR PROMPT 'New officer password: ' HIDE
DECLARE
    v_old_admin VARCHAR2(32767) := '&old_admin_pw';
    v_admin VARCHAR2(32767) := '&new_admin_pw';
    v_analyst VARCHAR2(32767) := '&new_analyst_pw';
    v_officer VARCHAR2(32767) := '&new_officer_pw';
BEGIN
    IF v_admin IS NULL OR v_analyst IS NULL OR v_officer IS NULL
       OR LENGTH(v_admin) < 12 OR LENGTH(v_analyst) < 12 OR LENGTH(v_officer) < 12 THEN
        RAISE_APPLICATION_ERROR(-20007, 'Choose passwords of at least 12 characters.');
    END IF;
    pkg_rw_security.login('admin', v_old_admin);
    pkg_rw_security.reset_password('analyst', v_analyst);
    pkg_rw_security.reset_password('officer', v_officer);
    pkg_rw_security.reset_password('admin', v_admin);
    pkg_rw_security.logout;
    pkg_rw_security.login('admin', v_admin);
    pkg_rw_security.check_role('ADMIN');
    pkg_rw_security.logout;
    pkg_rw_security.login('analyst', v_analyst);
    pkg_rw_security.check_role('ANALYST');
    pkg_rw_security.logout;
    pkg_rw_security.login('officer', v_officer);
    pkg_rw_security.check_district(12);
    pkg_rw_security.logout;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Three passwords changed successfully.');
    DBMS_OUTPUT.PUT_LINE('New passwords verified: 3/3');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pkg_rw_security.logout;
        RAISE;
END;
/
UNDEFINE old_admin_pw
UNDEFINE new_admin_pw
UNDEFINE new_analyst_pw
UNDEFINE new_officer_pw
SELECT username, status FROM app_users ORDER BY username;
