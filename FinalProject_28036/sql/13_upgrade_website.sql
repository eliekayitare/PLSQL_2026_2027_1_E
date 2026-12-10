-- Run with F5 as SOCIAL_28036 for an existing database with scripts 01-10 installed.
-- Existing data and triggers are retained.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
@@07_report_pkg.sql
@@09_admin_pkg.sql
SELECT name, type, line, position, text
FROM user_errors
WHERE attribute = 'ERROR'
ORDER BY name, type, sequence;
