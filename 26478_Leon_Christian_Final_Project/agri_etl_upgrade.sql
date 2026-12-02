-- Run as LECTURER only after the isolated test-schema checks pass.
-- Do not rerun agri_etl_pkg.sql against an existing schema: it creates tables.
WHENEVER SQLERROR EXIT SQL.SQLCODE

DECLARE
BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'LECTURER' THEN
        RAISE_APPLICATION_ERROR(-20030, 'Run this upgrade only as LECTURER.');
    END IF;
END;
/

@@agri_etl_rejection_log_migration.sql
@@agri_etl_pkg_code.sql
