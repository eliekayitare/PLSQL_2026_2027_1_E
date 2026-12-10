-- Phase 6 security-administration regression tests.
-- Execute manually as HEHE_RW in XEPDB1 with private SQL*Plus prompts.
-- Temporary account changes and audit rows are rolled back.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
ACCEPT admin_pw CHAR PROMPT 'Admin password: ' HIDE
ACCEPT temp_pw CHAR PROMPT 'Temporary test password (12+ chars): ' HIDE
DECLARE
    v_user NUMBER; v_count NUMBER; v_pass NUMBER := 0;
    PROCEDURE pass(p_text VARCHAR2) IS BEGIN v_pass := v_pass + 1; DBMS_OUTPUT.PUT_LINE('PASS: ' || p_text); END;
BEGIN
    SAVEPOINT phase6_security_tests;
    pkg_rw_security.login('admin', '&admin_pw');
    pkg_rw_security.create_user('phase6_temp_user', '&temp_pw', 'Phase 6 Temporary User', 'OFFICER', 12);
    SELECT user_id INTO v_user FROM app_users WHERE username = 'phase6_temp_user';
    SELECT COUNT(*) INTO v_count FROM audit_log WHERE action = 'CREATE_USER' AND record_id = v_user;
    IF v_count = 1 THEN pass('Account creation is audited'); ELSE RAISE_APPLICATION_ERROR(-20999, 'Account creation audit missing'); END IF;
    pkg_rw_security.set_user_access('phase6_temp_user', 'ANALYST', NULL);
    pkg_rw_security.set_user_status('phase6_temp_user', 'INACTIVE');
    SELECT COUNT(*) INTO v_count FROM app_users WHERE user_id = v_user AND status = 'INACTIVE';
    IF v_count = 1 THEN pass('Access and status changes are applied transactionally'); ELSE RAISE_APPLICATION_ERROR(-20999, 'User administration failed'); END IF;
    BEGIN pkg_rw_security.set_user_status('admin', 'INACTIVE'); RAISE_APPLICATION_ERROR(-20999, 'Self deactivation allowed');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE = -20016 THEN pass('Administrator self-lockout prevented'); ELSE RAISE; END IF; END;
    BEGIN pkg_rw_security.set_user_access('admin', 'ANALYST', NULL); RAISE_APPLICATION_ERROR(-20999, 'Self demotion allowed');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE = -20016 THEN pass('Administrator self-demotion prevented'); ELSE RAISE; END IF; END;
    SELECT COUNT(*) INTO v_count FROM user_objects WHERE object_name IN ('TRG_RW_AUDIT_ALERT','TRG_RW_AUDIT_WARNING','TRG_RW_AUDIT_THRESHOLD') AND status = 'VALID';
    IF v_count = 3 THEN pass('Existing audit triggers remain valid'); ELSE RAISE_APPLICATION_ERROR(-20999, 'Audit triggers invalid'); END IF;
    ROLLBACK TO phase6_security_tests;
    pkg_rw_security.logout;
    DBMS_OUTPUT.PUT_LINE('Security administration tests passed: ' || v_pass);
EXCEPTION WHEN OTHERS THEN ROLLBACK; pkg_rw_security.logout; RAISE;
END;
/
UNDEFINE admin_pw
UNDEFINE temp_pw
