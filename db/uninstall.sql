-- UHIS uninstall: drops every URUGO table, so install.sql can be tested on an empty schema.
-- Run as URUGO. It asks for confirmation first.
ACCEPT confirm PROMPT 'Type YES to drop ALL UHIS tables in this schema: '
WHENEVER SQLERROR EXIT FAILURE
BEGIN
  IF '&confirm' <> 'YES' THEN
    RAISE_APPLICATION_ERROR(-20000, 'Cancelled: nothing was dropped.');
  END IF;
  FOR t IN (SELECT table_name FROM user_tables) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE "' || t.table_name || '" CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/
PROMPT All tables dropped.
EXIT
