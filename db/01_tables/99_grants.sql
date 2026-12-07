-- Give URUGO_API (the schema that owns the packages) access to every URUGO table.
-- A loop over USER_TABLES, so a new table is never forgotten.
BEGIN
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name NOT LIKE 'STG\_%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'GRANT SELECT, INSERT, UPDATE, DELETE ON ' || t.table_name || ' TO urugo_api';
  END LOOP;
END;
/
