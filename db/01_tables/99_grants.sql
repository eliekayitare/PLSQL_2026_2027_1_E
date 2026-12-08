-- What URUGO_API (the schema of the interface packages and views) may do on URUGO tables.
-- Re-runnable: it takes every table grant back, then grants by this policy:
--   SYSTEM_USER                            nothing   (password hashes: only PKG_SECURITY reads them)
--   AUDIT_LOG, IMPORT_RUN, REJECTED_RECORD  SELECT    (history cannot be changed or deleted)
--   every other table                      SELECT, INSERT, UPDATE, DELETE
-- External tables (STG_*) get nothing: the API never reads the staging zone.
-- A loop over USER_TABLES, so a new table is never forgotten.
BEGIN
  FOR g IN (SELECT DISTINCT table_name FROM user_tab_privs_made
             WHERE grantee = 'URUGO_API' AND privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE')) LOOP
    EXECUTE IMMEDIATE 'REVOKE ALL ON ' || g.table_name || ' FROM urugo_api';
  END LOOP;

  FOR t IN (SELECT table_name FROM user_tables
             WHERE table_name NOT IN (SELECT table_name FROM user_external_tables)) LOOP
    IF t.table_name = 'SYSTEM_USER' THEN
      NULL;
    ELSIF t.table_name IN ('AUDIT_LOG', 'IMPORT_RUN', 'REJECTED_RECORD') THEN
      EXECUTE IMMEDIATE 'GRANT SELECT ON ' || t.table_name || ' TO urugo_api';
    ELSE
      EXECUTE IMMEDIATE 'GRANT SELECT, INSERT, UPDATE, DELETE ON ' || t.table_name || ' TO urugo_api';
    END IF;
  END LOOP;
END;
/
