-- An ADMIN sets a new password for a user who has forgotten theirs. The new password is
-- typed at run time (hidden) and never stored in a file; the audit log records who did it.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@reset_password.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON
WHENEVER SQLERROR EXIT FAILURE
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE
ACCEPT target     CHAR PROMPT 'User whose password is reset: '
ACCEPT new_pw     CHAR PROMPT 'New password (8+ characters, letters and digits): ' HIDE
BEGIN
  pkg_security.login('&admin_user', '&admin_pw');
  pkg_security.reset_password('&target', '&new_pw');
  pkg_security.logout;
  DBMS_OUTPUT.PUT_LINE('Password of &target reset.');
END;
/
UNDEFINE admin_pw new_pw
EXIT
