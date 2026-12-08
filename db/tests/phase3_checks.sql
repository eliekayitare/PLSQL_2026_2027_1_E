-- Phase 3 checks: security, error codes, audit. Every line must say PASS.
-- Needs the administrator made by create_admin.sql (its password is asked, not stored).
-- Creates two test users with RANDOM passwords, tests every rule, then deletes them.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@tests/phase3_checks.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON LINESIZE 150
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE

DECLARE
  l_admin     VARCHAR2(30) := LOWER('&admin_user');
  l_admin_pw  VARCHAR2(100) := '&admin_pw';
  -- random passwords for the test users: letters + a digit, never written anywhere
  l_pw1       VARCHAR2(20) := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw2       VARCHAR2(20) := DBMS_RANDOM.STRING('A', 10) || '7';
  l_start     TIMESTAMP := SYSTIMESTAMP;
  l_pass      PLS_INTEGER := 0;
  l_fail      PLS_INTEGER := 0;
  l_other_district NUMBER;
  n           NUMBER;
  h1          VARCHAR2(128);
  h2          VARCHAR2(128);

  PROCEDURE check_it (p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    IF p_ok THEN l_pass := l_pass + 1; ELSE l_fail := l_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END, 6) || RPAD(p_name, 52) || p_detail);
  END check_it;

  -- run a PL/SQL statement that MUST fail with p_code
  PROCEDURE expect_error (p_name VARCHAR2, p_code NUMBER, p_plsql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN ' || p_plsql || ' END;';
    check_it(p_name, FALSE, 'no error raised (expected ' || p_code || ')');
  EXCEPTION
    WHEN OTHERS THEN
      check_it(p_name, SQLCODE = p_code, 'ORA' || SQLCODE || ' ' || SUBSTR(SQLERRM, 12, 60));
  END expect_error;

  FUNCTION audit_count (p_action VARCHAR2) RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM audit_log WHERE action = p_action AND action_at >= l_start;
    RETURN l_n;
  END audit_count;
BEGIN
  -- leftovers of an earlier, interrupted run
  DELETE FROM system_user WHERE username IN ('t_analyst', 't_officer');
  COMMIT;
  SELECT location_id INTO l_other_district FROM location WHERE location_code = 11;   -- Nyarugenge

  DBMS_OUTPUT.PUT_LINE('--- login');
  expect_error('Wrong password is refused',            -20010,
               'pkg_security.login(''' || l_admin || ''', ''wrong-password-1'');');
  expect_error('Unknown user gets the same answer',    -20010,
               'pkg_security.login(''nobody_here'', ''wrong-password-1'');');
  expect_error('Not logged in: require_role refused',  -20011,
               'pkg_security.require_role(''ADMIN'');');
  pkg_security.login(l_admin, l_admin_pw);
  check_it('Administrator logs in', pkg_security.current_role = 'ADMIN', pkg_security.current_username);

  DBMS_OUTPUT.PUT_LINE('--- users (ADMIN)');
  pkg_security.create_user('t_analyst', l_pw1, 'Test Analyst', 'ANALYST');
  pkg_security.create_user('t_officer', l_pw2, 'Test Officer', 'DISTRICT_OFFICER', 24);   -- Huye
  SELECT COUNT(*) INTO n FROM system_user WHERE username IN ('t_analyst', 't_officer');
  check_it('Two test users created', n = 2, n || ' of 2');
  expect_error('Weak password refused',                -20015,
               'pkg_security.create_user(''t_weak'', ''abc'', ''Weak'', ''AUDITOR'');');
  expect_error('District officer without district',    -20017,
               'pkg_security.create_user(''t_nodist'', ''Abcdefg12'', ''No District'', ''DISTRICT_OFFICER'');');
  expect_error('Username taken',                       -20017,
               'pkg_security.create_user(''t_analyst'', ''Abcdefg12'', ''Again'', ''ANALYST'');');
  expect_error('Second first-admin refused',           -20016,
               'pkg_security.create_first_admin(''t_admin2'', ''Abcdefg12'', ''Second'');');

  DBMS_OUTPUT.PUT_LINE('--- passwords are stored as salted hashes');
  SELECT password_hash INTO h1 FROM system_user WHERE username = 't_analyst';
  SELECT password_hash INTO h2 FROM system_user WHERE username = 't_officer';
  check_it('Hash is salt$sha256, not the password', h1 <> l_pw1 AND LENGTH(h1) = 81 AND INSTR(h1, '$') = 17,
           'length ' || LENGTH(h1));
  check_it('Two hashes never equal (random salt)', h1 <> h2, SUBSTR(h1, 1, 16) || ' / ' || SUBSTR(h2, 1, 16));

  DBMS_OUTPUT.PUT_LINE('--- roles (R5)');
  pkg_security.login('t_analyst', l_pw1);
  pkg_security.require_role('ANALYST');
  check_it('Analyst passes require_role(ANALYST)', TRUE, pkg_security.current_role);
  expect_error('Analyst refused for ADMIN work',      -20012, 'pkg_security.require_role(''ADMIN'');');
  expect_error('Analyst cannot create users',         -20012,
               'pkg_security.create_user(''t_x'', ''Abcdefg12'', ''X'', ''AUDITOR'');');
  expect_error('Analyst cannot reset or run the import', -20012, 'pkg_import.reset_loaded_data;');
  pkg_security.require_role('ADMIN, ANALYST');
  check_it('Role list with spaces accepted', TRUE, 'ADMIN, ANALYST');

  DBMS_OUTPUT.PUT_LINE('--- district officer');
  pkg_security.login('t_officer', l_pw2);
  pkg_security.require_district(pkg_security.current_district_id);
  check_it('Officer sees own district', TRUE, 'district id ' || pkg_security.current_district_id);
  expect_error('Officer refused another district',    -20014,
               'pkg_security.require_district(' || l_other_district || ');');

  DBMS_OUTPUT.PUT_LINE('--- deactivation counts at once');
  pkg_security.login(l_admin, l_admin_pw);
  pkg_security.set_status('t_officer', 'INACTIVE');
  expect_error('Admin cannot deactivate themselves',  -20017,
               'pkg_security.set_status(''' || l_admin || ''', ''INACTIVE'');');
  -- a login attempt always ends the current session first, even when it fails:
  -- a failed login must never leave the previous user logged in
  expect_error('Inactive user cannot log in',         -20013,
               'pkg_security.login(''t_officer'', ''' || l_pw2 || ''');');
  check_it('Failed login ended the admin session', pkg_security.current_username IS NULL, 'current user empty');
  pkg_security.login('t_analyst', l_pw1);
  UPDATE system_user SET status = 'INACTIVE' WHERE username = 't_analyst';   -- as if an admin did it now
  COMMIT;
  expect_error('Logged-in user stopped after deactivation', -20013, 'pkg_security.require_role(''ANALYST'');');
  check_it('...and their session is cleared', pkg_security.current_username IS NULL, 'current user empty');

  DBMS_OUTPUT.PUT_LINE('--- audit (written even when the action failed)');
  check_it('LOGIN_FAILED rows',   audit_count('LOGIN_FAILED')  = 2, audit_count('LOGIN_FAILED')  || ' of 2');
  check_it('USER_CREATED rows',   audit_count('USER_CREATED')  = 2, audit_count('USER_CREATED')  || ' of 2');
  check_it('ACCESS_DENIED rows',  audit_count('ACCESS_DENIED') = 5, audit_count('ACCESS_DENIED') || ' of 5');
  check_it('LOGIN_REFUSED rows',  audit_count('LOGIN_REFUSED') = 1, audit_count('LOGIN_REFUSED') || ' of 1');
  check_it('USER_STATUS rows',    audit_count('USER_STATUS')   = 1, audit_count('USER_STATUS')   || ' of 1');
  SELECT COUNT(*) INTO n FROM audit_log
   WHERE action = 'ACCESS_DENIED' AND action_at >= l_start AND record_key LIKE 'PKG_SECURITY.CREATE_USER%';
  check_it('Denied action names the procedure', n = 1, n || ' row names PKG_SECURITY.CREATE_USER');
  SELECT COUNT(*) INTO n FROM audit_log
   WHERE action_at >= l_start AND (INSTR(new_value, l_pw1) > 0 OR INSTR(new_value, l_pw2) > 0);
  check_it('No password in the audit log', n = 0, n || ' rows');

  DBMS_OUTPUT.PUT_LINE('--- grants to URUGO_API');
  SELECT COUNT(*) INTO n FROM user_tab_privs_made WHERE grantee = 'URUGO_API' AND table_name = 'SYSTEM_USER';
  check_it('No access to SYSTEM_USER (password hashes)', n = 0, n || ' privileges');
  SELECT COUNT(*) INTO n FROM user_tab_privs_made
   WHERE grantee = 'URUGO_API' AND table_name IN ('AUDIT_LOG', 'IMPORT_RUN', 'REJECTED_RECORD')
     AND privilege <> 'SELECT';
  check_it('History tables are read-only', n = 0, n || ' write privileges');

  -- clean up: the test users go, their audit rows stay (history)
  pkg_security.logout;
  DELETE FROM system_user WHERE username IN ('t_analyst', 't_officer');
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('--- result: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
END;
/
UNDEFINE admin_pw
EXIT
