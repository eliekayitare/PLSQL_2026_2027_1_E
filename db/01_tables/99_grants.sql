-- What URUGO_API (the schema of the interface packages) may do on URUGO TABLES: nothing.
-- Decision D20 (phase 7): URUGO_API gets EXECUTE on the UHIS packages only
-- (03_packages/99_api_grants.sql). Every read and every change goes through a package that
-- checks the login, the ACTIVE status and the role first, so connecting as URUGO_API in
-- SQL Developer gives no way around the rules: SELECT * FROM urugo.household -> ORA-00942.
-- Re-runnable: takes back every table and view grant an older install gave.
BEGIN
  FOR g IN (SELECT DISTINCT table_name FROM user_tab_privs_made
             WHERE grantee = 'URUGO_API' AND type IN ('TABLE', 'VIEW')) LOOP
    EXECUTE IMMEDIATE 'REVOKE ALL ON ' || g.table_name || ' FROM urugo_api';
  END LOOP;
END;
/
