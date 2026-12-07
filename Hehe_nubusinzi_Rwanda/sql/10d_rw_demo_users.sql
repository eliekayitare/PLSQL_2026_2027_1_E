-- Run once as HEHE_RW_PROJECT using F5.
-- Passwords are generated locally; never commit or share the output.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
DECLARE
    v_admin_password VARCHAR2(64);
    v_analyst_password VARCHAR2(64);
    v_officer_password VARCHAR2(64);
    v_count NUMBER;
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW first.');
    END IF;
    SELECT COUNT(*) INTO v_count FROM app_users;
    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(-20011, 'Accounts already exist. Do not run this script again.');
    END IF;

    -- Generate three independent random 32-character passwords.
    v_admin_password := RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(16));
    v_analyst_password := RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(16));
    v_officer_password := RAWTOHEX(DBMS_CRYPTO.RANDOMBYTES(16));

    pkg_rw_security.create_first_admin('admin', v_admin_password, 'Demo Administrator');
    pkg_rw_security.login('admin', v_admin_password);
    pkg_rw_security.create_user('analyst', v_analyst_password, 'Demo Analyst', 'ANALYST');
    pkg_rw_security.create_user('officer', v_officer_password, 'Demo Officer', 'OFFICER', 12);
    pkg_rw_security.logout;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Three demonstration accounts created.');
    DBMS_OUTPUT.PUT_LINE('PRIVATE PASSWORDS - save securely and do not share:');
    DBMS_OUTPUT.PUT_LINE('admin: ' || v_admin_password);
    DBMS_OUTPUT.PUT_LINE('analyst: ' || v_analyst_password);
    DBMS_OUTPUT.PUT_LINE('officer: ' || v_officer_password);
EXCEPTION
    WHEN OTHERS THEN
        pkg_rw_security.logout;
        ROLLBACK;
        RAISE;
END;
/

-- Safe output to share: no passwords or password hashes.
SELECT u.username, r.role_name, d.district_name, u.status
FROM app_users u JOIN roles r ON u.role_id = r.role_id
LEFT JOIN districts d ON u.district_id = d.district_id
ORDER BY u.user_id;
SELECT COUNT(*) AS total_users FROM app_users;
