-- Option B demo: the whole UHIS story through PKG_UHIS_CLI, as the lecturer's demo expects.
-- Rules broken on purpose, then the valid action; wrong role; inactive account; locked
-- scenario and new version; the five questions; prediction and alerts; audit.
-- Needs: two analysts (bonny, chella) and the administrator. Passwords are typed, never stored.
-- Creates a district officer for Nyagatare with a RANDOM password and deletes it at the end.
-- Each run approves one 2,000,000,000 RWF scenario from the DISTRICT_SERVICES programme (T4).
-- Run as URUGO_API from the db folder:  sqlplus urugo_api@localhost:1521/XEPDB1 '@demo/demo_option_b.sql'
-- (In SQL Developer: connect as URUGO_API, open this file, Run Script F5.)
SET SERVEROUTPUT ON SIZE UNLIMITED FEEDBACK OFF VERIFY OFF LINESIZE 220 PAGESIZE 0
ACCEPT admin_user CHAR DEFAULT 'admin'  PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE
ACCEPT a1_user    CHAR DEFAULT 'bonny'  PROMPT 'Analyst who CREATES [bonny]: '
ACCEPT a1_pw      CHAR PROMPT 'Password: ' HIDE
ACCEPT a2_user    CHAR DEFAULT 'chella' PROMPT 'Analyst who APPROVES [chella]: '
ACCEPT a2_pw      CHAR PROMPT 'Password: ' HIDE
VARIABLE sid    NUMBER
VARIABLE sid2   NUMBER
VARIABLE do_pw  VARCHAR2(30)

PROMPT
PROMPT ===== 1. Nobody logged in: every command checks the login first
EXEC pkg_uhis_cli.help
EXEC pkg_uhis_cli.district_need

PROMPT
PROMPT ===== 2. ADMIN: users, the load report and the rejected rows; a district officer is created
EXEC pkg_uhis_cli.login('&admin_user', '&admin_pw')
EXEC pkg_uhis_cli.users
EXEC pkg_uhis_cli.load_report
EXEC pkg_uhis_cli.rejected
BEGIN
  :do_pw := DBMS_RANDOM.STRING('A', 10) || '7';
  BEGIN
    pkg_uhis_api.create_user('demo_nyagatare', :do_pw, 'Demo district officer, Nyagatare', 'DISTRICT_OFFICER', 52);
  EXCEPTION
    WHEN OTHERS THEN                                -- left by an earlier run: reuse it
      pkg_uhis_api.reset_password('demo_nyagatare', :do_pw);
      pkg_uhis_api.set_status('demo_nyagatare', 'ACTIVE');
  END;
  DBMS_OUTPUT.PUT_LINE('District officer demo_nyagatare ready (random password, never shown).');
END;
/

PROMPT
PROMPT ===== 3. ANALYST: Q1 need; shares adding up to 1.1 are refused; then create, allocate, submit; self-approval is refused (four-eyes)
EXEC pkg_uhis_cli.login('&a1_user', '&a1_pw')
EXEC pkg_uhis_cli.help
EXEC pkg_uhis_cli.district_need
EXEC pkg_uhis_cli.create_scenario('Demo', 2000000000, 0.3, 0.3, 0.5)
BEGIN
  pkg_uhis_api.create_scenario('Demo health 40% ' || TO_CHAR(SYSDATE, 'DD-MON HH24:MI:SS'),
                               2000000000, 0.40, 0.30, 0.30, 0.4, 0.3, 0.3, :sid);
  DBMS_OUTPUT.PUT_LINE('Scenario ' || :sid || ' created (DRAFT).');
END;
/
EXEC pkg_uhis_cli.allocate(:sid)
EXEC pkg_uhis_cli.submit(:sid)
EXEC pkg_uhis_cli.approve(:sid)

PROMPT
PROMPT ===== 4. DISTRICT OFFICER: sees only Nyagatare; cannot approve or read the audit log
EXEC pkg_uhis_cli.login('demo_nyagatare', :do_pw)
EXEC pkg_uhis_cli.help
EXEC pkg_uhis_cli.district_need
EXEC pkg_uhis_cli.show_allocation(:sid)
EXEC pkg_uhis_cli.forecast
EXEC pkg_uhis_cli.approve(:sid)
EXEC pkg_uhis_cli.audit_log

PROMPT
PROMPT ===== 5. Second ANALYST approves; the approved scenario is locked (R6); a new version is changed and compared (Q2)
EXEC pkg_uhis_cli.login('&a2_user', '&a2_pw')
EXEC pkg_uhis_cli.approve(:sid)
EXEC pkg_uhis_cli.update_scenario(:sid, 2000000000, 0.30, 0.35, 0.35)
BEGIN
  pkg_uhis_api.new_version(:sid, :sid2);
  DBMS_OUTPUT.PUT_LINE('New version: scenario ' || :sid2 || ' (DRAFT copy of ' || :sid || ').');
END;
/
EXEC pkg_uhis_cli.update_scenario(:sid2, 2000000000, 0.30, 0.35, 0.35)
EXEC pkg_uhis_cli.allocate(:sid2)
EXEC pkg_uhis_cli.scenarios
EXEC pkg_uhis_cli.compare(:sid2, :sid)

PROMPT
PROMPT ===== 6. Q3 Mutuelle (R4: a subsidy above the maximum is refused), Q4 connections, Q5 support
EXEC pkg_uhis_cli.mutuelle(p_max_subsidy => 50000)
EXEC pkg_uhis_cli.mutuelle(p_max_subsidy => 10000)
EXEC pkg_uhis_cli.connections(10000000000)
EXEC pkg_uhis_cli.support

PROMPT
PROMPT ===== 7. Prediction: two methods compared, the 2027 forecast, the alerts the triggers wrote
EXEC pkg_uhis_cli.backtest
EXEC pkg_uhis_cli.forecast
EXEC pkg_uhis_cli.alerts

PROMPT
PROMPT ===== 7b. Ask UHIS: questions in normal words, answered by the local model from the live data
EXEC pkg_uhis_cli.warm_up
EXEC pkg_uhis_cli.ask('Which districts have the greatest need?')
EXEC pkg_uhis_cli.ask('Which districts are improving too slowly according to the forecast?')
EXEC pkg_uhis_cli.ask('What is the average salary of teachers in Huye?')

PROMPT
PROMPT ===== 8. Inactive account: the ADMIN deactivates the officer, whose next login is refused
EXEC pkg_uhis_cli.login('&admin_user', '&admin_pw')
EXEC pkg_uhis_cli.set_status('demo_nyagatare', 'INACTIVE')
EXEC pkg_uhis_cli.login('demo_nyagatare', :do_pw)

PROMPT
PROMPT ===== 9. Audit log: who did what, including every refusal above
EXEC pkg_uhis_cli.login('&admin_user', '&admin_pw')
EXEC pkg_uhis_cli.delete_user('demo_nyagatare')
EXEC pkg_uhis_cli.audit_log(40)
EXEC pkg_uhis_cli.ai_log(5)
EXEC pkg_uhis_cli.logout
UNDEFINE admin_pw
UNDEFINE a1_pw
UNDEFINE a2_pw
EXIT
