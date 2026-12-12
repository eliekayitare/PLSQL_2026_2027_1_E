-- DEPRECATED LEGACY SDMS-only installer. Do not run against the APP production schema.
-- The original file is archived at SQL/99_ARCHIVE/legacy_sdms/install_sdms_plsql_legacy_2026-12-12.sql.
-- Current APP business objects: SQL/17_APP_PLSQL/13_install_app_plsql.sql
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
  RAISE_APPLICATION_ERROR(-20499,'Deprecated SDMS-only installer blocked. Use SQL/17_APP_PLSQL/13_install_app_plsql.sql for the current APP layer.');
END;
/
