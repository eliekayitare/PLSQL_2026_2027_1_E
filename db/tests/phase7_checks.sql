-- Phase 7 checks: the interface schema. Run as URUGO_API (NOT as URUGO): these checks test
-- exactly what an interface, or SQL Developer connected as URUGO_API, can and cannot do.
-- D20: no table can be read or changed directly, only the packages can be called.
-- D21: every read is a cursor from the API, checked by role; a district officer sees one district.
-- Needs: the administrator; the assessment and the forecast (phases 4 and 6).
-- Creates three test users with RANDOM passwords and deletes them at the end.
-- Run from the db folder:  sqlplus urugo_api@localhost:1521/XEPDB1 '@tests/phase7_checks.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON SIZE UNLIMITED LINESIZE 160
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE

DECLARE
  l_admin    VARCHAR2(30)  := LOWER('&admin_user');
  l_admin_pw VARCHAR2(100) := '&admin_pw';
  l_pw_an    VARCHAR2(20)  := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw_do    VARCHAR2(20)  := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw_au    VARCHAR2(20)  := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pass     PLS_INTEGER := 0;
  l_fail     PLS_INTEGER := 0;
  n          NUMBER;
  m          NUMBER;
  l_other    NUMBER;
  s          VARCHAR2(400);

  PROCEDURE check_it (p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    IF p_ok THEN l_pass := l_pass + 1; ELSE l_fail := l_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END, 6) || RPAD(p_name, 62) || p_detail);
  END check_it;

  PROCEDURE expect_error (p_name VARCHAR2, p_code NUMBER, p_plsql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN ' || p_plsql || ' END;';
    check_it(p_name, FALSE, 'no error raised (expected ' || p_code || ')');
  EXCEPTION
    WHEN OTHERS THEN
      check_it(p_name, SQLCODE = p_code, 'ORA' || SQLCODE || ' ' || SUBSTR(pkg_uhis_api.error_text(SQLERRM), 1, 55));
  END expect_error;

  -- Reads a cursor to the end. Returns the number of rows; p_other = the rows whose column
  -- p_col (a text column) is not p_value. Only that one column is defined: DBMS_SQL fetches
  -- the others without copying them.
  FUNCTION scan (p_cursor SYS_REFCURSOR, p_col PLS_INTEGER DEFAULT NULL, p_value VARCHAR2 DEFAULT NULL,
                 p_other OUT NUMBER) RETURN NUMBER IS
    l_ref  SYS_REFCURSOR := p_cursor;
    l_cur  INTEGER := DBMS_SQL.TO_CURSOR_NUMBER(l_ref);
    l_text VARCHAR2(4000);
    l_rows NUMBER := 0;
  BEGIN
    p_other := 0;
    IF p_col IS NOT NULL THEN
      DBMS_SQL.DEFINE_COLUMN(l_cur, p_col, l_text, 4000);
    END IF;
    WHILE DBMS_SQL.FETCH_ROWS(l_cur) > 0 LOOP
      l_rows := l_rows + 1;
      IF p_col IS NOT NULL THEN
        DBMS_SQL.COLUMN_VALUE(l_cur, p_col, l_text);
        IF l_text IS NULL OR l_text <> p_value THEN
          p_other := p_other + 1;
        END IF;
      END IF;
    END LOOP;
    DBMS_SQL.CLOSE_CURSOR(l_cur);
    RETURN l_rows;
  END scan;

  FUNCTION rows_of (p_cursor SYS_REFCURSOR) RETURN NUMBER IS
    l_ignore NUMBER;
  BEGIN
    RETURN scan(p_cursor, NULL, NULL, l_ignore);
  END rows_of;

  PROCEDURE remove_test_users IS
  BEGIN
    pkg_uhis_api.login(l_admin, l_admin_pw);
    FOR u IN (SELECT 't7_analyst' AS name FROM dual UNION ALL SELECT 't7_officer' FROM dual
              UNION ALL SELECT 't7_auditor' FROM dual) LOOP
      BEGIN
        pkg_uhis_api.delete_user(u.name);
      EXCEPTION
        WHEN OTHERS THEN NULL;                      -- not there: nothing to remove
      END;
    END LOOP;
    pkg_uhis_api.logout;
  END remove_test_users;
BEGIN
  DBMS_OUTPUT.PUT_LINE('--- D20: URUGO_API has no way around the packages');
  expect_error('Reading a table directly is impossible', -942,
    'DECLARE x NUMBER; BEGIN EXECUTE IMMEDIATE ''SELECT COUNT(*) FROM urugo.household'' INTO x; END;');
  expect_error('Reading a view directly is impossible', -942,
    'DECLARE x NUMBER; BEGIN EXECUTE IMMEDIATE ''SELECT COUNT(*) FROM urugo.v_district_need'' INTO x; END;');
  expect_error('Changing a table directly is impossible', -942,
    'EXECUTE IMMEDIATE ''UPDATE urugo.scenario_parameter SET param_value = 0'';');
  expect_error('A calculation package is not granted (PKG_MUTUELLE)', -6550,
    'EXECUTE IMMEDIATE ''DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(urugo.pkg_mutuelle.simulate); END;'';');
  expect_error('The import package is not granted (PKG_IMPORT)', -6550,
    'EXECUTE IMMEDIATE ''BEGIN urugo.pkg_import.load_all; END;'';');
  expect_error('Reading through the API without a login is refused', -20011,
    'DECLARE c SYS_REFCURSOR; BEGIN c := pkg_uhis_api.district_need; END;');

  remove_test_users;
  pkg_uhis_api.login(l_admin, l_admin_pw);
  pkg_uhis_api.create_user('t7_analyst', l_pw_an, 'Phase 7 test analyst', 'ANALYST');
  pkg_uhis_api.create_user('t7_officer', l_pw_do, 'Phase 7 test officer, Nyagatare', 'DISTRICT_OFFICER', 52);
  pkg_uhis_api.create_user('t7_auditor', l_pw_au, 'Phase 7 test auditor', 'AUDITOR');

  DBMS_OUTPUT.PUT_LINE('--- ADMIN');
  n := rows_of(pkg_uhis_api.users);
  check_it('Users list', n >= 6, n || ' users');
  expect_error('Admin cannot delete their own account', -20017,
    'pkg_uhis_api.delete_user(''' || l_admin || ''');');
  expect_error('A user with records is kept: deactivate instead', -20017,
    'pkg_uhis_api.delete_user(''bonny'');');

  DBMS_OUTPUT.PUT_LINE('--- ANALYST: every report');
  pkg_uhis_api.login('t7_analyst', l_pw_an);
  n := rows_of(pkg_uhis_api.district_need);        check_it('District need: 30 districts', n = 30, n || ' rows');
  n := rows_of(pkg_uhis_api.support_vs_need);      check_it('Support vs need: 30 districts', n = 30, n || ' rows');
  n := rows_of(pkg_uhis_api.support_by_quintile);  check_it('Support by quintile: 5 rows', n = 5, n || ' rows');
  n := rows_of(pkg_uhis_api.district_forecast);    check_it('Forecast: 30 districts', n = 30, n || ' rows');
  n := rows_of(pkg_uhis_api.forecast_accuracy);    check_it('Backtest: 2 methods + benchmark', n = 3, n || ' rows');
  n := rows_of(pkg_uhis_api.mutuelle);             check_it('Mutuelle simulation: 30 districts', n = 30, n || ' rows');
  n := rows_of(pkg_uhis_api.connections(10000000000));
  check_it('Connection ranking: one row per project', n >= 30, n || ' projects');
  n := rows_of(pkg_uhis_api.scenarios);            check_it('Scenarios list', n >= 1, n || ' scenarios');
  n := rows_of(pkg_uhis_api.load_report);          check_it('Load report', n >= 1, n || ' import runs');
  m := rows_of(pkg_uhis_api.alerts);               check_it('Alerts (all districts)', m >= 1, m || ' alerts');
  expect_error('An analyst cannot read the audit log', -20012,
    'DECLARE c SYS_REFCURSOR; BEGIN c := pkg_uhis_api.audit_log; END;');
  expect_error('An analyst cannot create users', -20012,
    'pkg_uhis_api.create_user(''x_user'', ''Abcdefgh1'', ''X'', ''ANALYST'');');

  DBMS_OUTPUT.PUT_LINE('--- DISTRICT_OFFICER (Nyagatare): one district only');
  pkg_uhis_api.login('t7_officer', l_pw_do);
  n := scan(pkg_uhis_api.district_need, 2, 'Nyagatare', l_other);
  check_it('District need: only Nyagatare', n = 1 AND l_other = 0, n || ' rows, ' || l_other || ' other');
  n := scan(pkg_uhis_api.support_vs_need, 2, 'Nyagatare', l_other);
  check_it('Support vs need: only Nyagatare', n = 1 AND l_other = 0, n || ' rows, ' || l_other || ' other');
  n := scan(pkg_uhis_api.district_forecast, 1, 'Nyagatare', l_other);
  check_it('Forecast: only Nyagatare', n = 1 AND l_other = 0, n || ' rows, ' || l_other || ' other');
  n := scan(pkg_uhis_api.alerts, 4, 'Nyagatare', l_other);
  check_it('Alerts: only Nyagatare''s', l_other = 0 AND n <= m, n || ' of ' || m || ' alerts');
  expect_error('An officer cannot list scenarios', -20012,
    'DECLARE c SYS_REFCURSOR; BEGIN c := pkg_uhis_api.scenarios; END;');
  expect_error('An officer cannot run the Mutuelle simulation', -20012,
    'DECLARE c SYS_REFCURSOR; BEGIN c := pkg_uhis_api.mutuelle; END;');
  expect_error('An officer cannot approve', -20012, 'pkg_uhis_api.approve(1);');
  expect_error('An officer cannot run the forecast', -20012, 'pkg_uhis_api.run_forecast;');

  DBMS_OUTPUT.PUT_LINE('--- AUDITOR: reads history, changes nothing');
  pkg_uhis_api.login('t7_auditor', l_pw_au);
  n := rows_of(pkg_uhis_api.audit_log(50));        check_it('Audit log, 50 newest rows', n = 50, n || ' rows');
  n := rows_of(pkg_uhis_api.users);                check_it('Users list', n >= 6, n || ' users');
  expect_error('An auditor cannot create a scenario', -20012,
    'DECLARE i NUMBER; BEGIN pkg_uhis_api.create_scenario(''x'', 100, 0.3, 0.3, 0.4, 0.4, 0.3, 0.3, i); END;');

  DBMS_OUTPUT.PUT_LINE('--- inactive account, error text');
  pkg_uhis_api.login(l_admin, l_admin_pw);
  pkg_uhis_api.set_status('t7_analyst', 'INACTIVE');
  expect_error('A deactivated user cannot log in', -20013,
    'pkg_uhis_api.login(''t7_analyst'', ''' || l_pw_an || ''');');
  s := pkg_uhis_api.error_text('ORA-20106: R6: the scenario is locked' || CHR(10) || 'ORA-06512: at line 1');
  check_it('error_text keeps only the message', s = 'R6: the scenario is locked', s);

  pkg_uhis_api.logout;
  remove_test_users;
  DBMS_OUTPUT.PUT_LINE('--- result: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('STOPPED by an unexpected error: ' || SQLERRM);
    DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    BEGIN
      remove_test_users;
    EXCEPTION
      WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Clean-up failed too: ' || SQLERRM);
    END;
    DBMS_OUTPUT.PUT_LINE('--- so far: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
END;
/
UNDEFINE admin_pw
EXIT
