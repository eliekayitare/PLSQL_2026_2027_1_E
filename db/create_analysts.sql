-- Create two ANALYST accounts, needed for the four-eyes rule: an analyst cannot approve
-- their own scenario, so a second analyst must approve it. Passwords are typed at run
-- time, never stored. Run as URUGO from the db folder:
--   sqlplus urugo@localhost:1521/XEPDB1 '@create_analysts.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE
ACCEPT a1_user    CHAR DEFAULT 'analyst1' PROMPT 'First analyst username [analyst1]: '
ACCEPT a1_name    CHAR PROMPT 'First analyst full name: '
ACCEPT a1_pw      CHAR PROMPT 'First analyst password (8+ characters, letters and digits): ' HIDE
ACCEPT a2_user    CHAR DEFAULT 'analyst2' PROMPT 'Second analyst username [analyst2]: '
ACCEPT a2_name    CHAR PROMPT 'Second analyst full name: '
ACCEPT a2_pw      CHAR PROMPT 'Second analyst password (8+ characters, letters and digits): ' HIDE
BEGIN
  pkg_security.login('&admin_user', '&admin_pw');
  pkg_security.create_user('&a1_user', '&a1_pw', '&a1_name', 'ANALYST');
  pkg_security.create_user('&a2_user', '&a2_pw', '&a2_name', 'ANALYST');
  pkg_security.logout;
  DBMS_OUTPUT.PUT_LINE('Analysts &a1_user and &a2_user created.');
END;
/
UNDEFINE admin_pw a1_pw a2_pw
EXIT
