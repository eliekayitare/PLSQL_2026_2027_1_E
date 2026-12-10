-- Regression tests for the web-session extensions.
-- Execute as HEHE_RW in XEPDB1 after 18a and 18b.
-- Enter existing demo passwords privately when prompted; they are not printed.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
ACCEPT admin_pw CHAR PROMPT 'Admin password: ' HIDE
ACCEPT analyst_pw CHAR PROMPT 'Analyst password: ' HIDE
ACCEPT officer_pw CHAR PROMPT 'Officer password: ' HIDE

DECLARE
    v_admin_token VARCHAR2(128); v_analyst_token VARCHAR2(128); v_officer_token VARCHAR2(128);
    v_expires TIMESTAMP WITH TIME ZONE; v_id NUMBER; v_count NUMBER; v_passed NUMBER := 0;
    PROCEDURE pass(p_text VARCHAR2) IS BEGIN v_passed := v_passed + 1; DBMS_OUTPUT.PUT_LINE('PASS: ' || p_text); END;
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'HEHE_RW' OR UPPER(SYS_CONTEXT('USERENV', 'SERVICE_NAME')) NOT LIKE 'XEPDB1%' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW in XEPDB1.');
    END IF;
    SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'RW_WEB_SESSIONS';
    IF v_count <> 1 THEN RAISE_APPLICATION_ERROR(-20990, 'RW_WEB_SESSIONS was not created.'); END IF;
    pkg_rw_security.logout;
    BEGIN v_id := pkg_rw_security.current_user_id; RAISE_APPLICATION_ERROR(-20991, 'Unauthenticated access allowed.');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20002 THEN RAISE; END IF; pass('Unauthenticated package state denied'); END;

    pkg_rw_security.login_session('admin', '&admin_pw', v_admin_token, v_expires);
    IF LENGTH(v_admin_token) <> 64 OR v_expires <= SYSTIMESTAMP THEN RAISE_APPLICATION_ERROR(-20992, 'Invalid admin session token.'); END IF;
    pkg_rw_security.authenticate_session(v_admin_token); pkg_rw_security.check_role('ADMIN'); pass('Administrator session');
    BEGIN pkg_rw_security.login_session('admin', 'deliberately-wrong-password', v_admin_token, v_expires); RAISE_APPLICATION_ERROR(-20993, 'Wrong password accepted.');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20012 THEN RAISE; END IF; pass('Wrong password rejected'); END;
    BEGIN v_id := pkg_rw_security.current_user_id; RAISE_APPLICATION_ERROR(-20994, 'Failed login retained state.');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20002 THEN RAISE; END IF; pass('Failed login clears state'); END;

    pkg_rw_security.login_session('analyst', '&analyst_pw', v_analyst_token, v_expires);
    pkg_rw_security.authenticate_session(v_analyst_token); pkg_rw_security.check_role('ANALYST'); pass('Analyst session');
    BEGIN pkg_rw_security.check_role('ADMIN'); RAISE_APPLICATION_ERROR(-20995, 'Analyst received admin access.');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20004 THEN RAISE; END IF; pass('Analyst denied admin access'); END;

    pkg_rw_security.login_session('officer', '&officer_pw', v_officer_token, v_expires);
    pkg_rw_security.authenticate_session(v_officer_token); pkg_rw_security.check_role('OFFICER'); pkg_rw_security.check_district(12); pass('Officer assigned district access');
    BEGIN pkg_rw_security.check_district(11); RAISE_APPLICATION_ERROR(-20996, 'Officer received another district.');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20005 THEN RAISE; END IF; pass('Officer denied another district'); END;

    pkg_rw_security.authenticate_session(v_admin_token); pkg_rw_security.check_role('ADMIN'); pass('Session isolation restored admin context');
    pkg_rw_security.logout_session(v_admin_token);
    BEGIN pkg_rw_security.authenticate_session(v_admin_token); RAISE_APPLICATION_ERROR(-20997, 'Revoked token accepted.');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20002 THEN RAISE; END IF; pass('Logout invalidates token'); END;

    SELECT COUNT(*) INTO v_count FROM rw_web_sessions WHERE token_hash IS NOT NULL AND LENGTH(token_hash) = 32;
    IF v_count < 2 THEN RAISE_APPLICATION_ERROR(-20998, 'Token hashes were not stored correctly.'); END IF;
    DBMS_OUTPUT.PUT_LINE('Web security tests passed: ' || v_passed);
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN ROLLBACK; pkg_rw_security.logout; RAISE;
END;
/
UNDEFINE admin_pw
UNDEFINE analyst_pw
UNDEFINE officer_pw
