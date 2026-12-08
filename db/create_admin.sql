-- Create the first UHIS administrator (once, after install). The password is typed
-- at run time and never stored in a file. VERIFY OFF stops SQL*Plus from echoing it.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@create_admin.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_name CHAR PROMPT 'Full name: '
ACCEPT admin_pw   CHAR PROMPT 'Password (8+ characters, letters and digits): ' HIDE
BEGIN
  pkg_security.create_first_admin('&admin_user', '&admin_pw', '&admin_name');
  DBMS_OUTPUT.PUT_LINE('Administrator &admin_user created.');
END;
/
UNDEFINE admin_pw
EXIT
