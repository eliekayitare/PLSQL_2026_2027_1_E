-- Run with F5 in SQL Developer as SOCIAL_28036 on a fresh schema.
-- Create the Oracle accounts described in README.md first.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON
@@01_create_tables.sql
@@03_approve_import.sql
@@04_clean_import.sql
@@05_load_hashtags.sql
@@06_project_triggers.sql
@@07_report_pkg.sql
@@09_admin_pkg.sql

DECLARE
    v_errors NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_errors FROM user_errors WHERE attribute = 'ERROR';
    IF v_errors > 0 THEN
        RAISE_APPLICATION_ERROR(-20060, 'Compilation errors remain. Review USER_ERRORS.');
    END IF;
END;
/
@@10_grant_access.sql
