-- UHIS phase 0.5: let URUGO_API call the local Ollama server (localhost:11434)
-- Run as SYS:   sqlplus / as sysdba @db/00_setup/02_acl.sql

WHENEVER SQLERROR EXIT FAILURE
ALTER SESSION SET CONTAINER = XEPDB1;

BEGIN
  DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
    host       => 'localhost',
    lower_port => 11434,
    upper_port => 11434,
    ace        => xs$ace_type(privilege_list => xs$name_list('connect'),
                              principal_name => 'URUGO_API',
                              principal_type => xs_acl.ptype_db));
END;
/

-- Show the result
SELECT host, lower_port, upper_port, principal, privilege
  FROM dba_host_aces
 WHERE principal = 'URUGO_API';

EXIT
