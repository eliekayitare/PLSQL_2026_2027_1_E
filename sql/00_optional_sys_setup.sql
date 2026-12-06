-- =====================================================================
-- File    : 00_optional_sys_setup.sql      (OPTIONAL - run as SYS)
-- Purpose : lets the DANNY schema call the local Ollama model from PL/SQL
--           (agri_ai_pkg, file 11) through UTL_HTTP.
--           The Python version (python/ask_system.py) does NOT need this.
-- How     : in SQL Developer connect as SYS AS SYSDBA to XEPDB1, then run.
-- =====================================================================
ALTER SESSION SET CONTAINER = XEPDB1;

GRANT EXECUTE ON UTL_HTTP TO danny;

BEGIN
    DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
        host       => 'localhost',
        lower_port => 11434,
        upper_port => 11434,
        ace        => xs$ace_type(privilege_list => xs$name_list('connect', 'http'),
                                  principal_name => 'DANNY',
                                  principal_type => xs_acl.ptype_db));
END;
/
COMMIT;
PROMPT Ollama (localhost:11434) is now reachable from the DANNY schema.
