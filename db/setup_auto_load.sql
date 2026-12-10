-- Phase 9: switch on the AUTOMATIC data load.
--   1. compiles PKG_SECURITY (start_system_session) and PKG_PIPELINE
--   2. creates the service account uhis_scheduler (role ADMIN, random password never shown)
--   3. creates the job UHIS_AUTO_LOAD: every &minutes minutes it checks HOUSEHOLD; empty and the
--      files are in C:\uhis\data -> import, assessment, forecast, by itself.
-- Before: migrate/phase9_01_create_job.sql as SYSDBA (once), and run_import.sql done once
-- (it compiles PKG_IMPORT). After: restart the desktop app (PKG_SECURITY was recompiled).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@setup_auto_load.sql'
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
WHENEVER SQLERROR EXIT FAILURE
PROMPT ===== 1. Packages
@@03_packages/03_pkg_security_spec.sql
@@03_packages/05_pkg_security_body.sql
@@03_packages/13_pkg_pipeline.sql
-- the spec change invalidated the packages that call PKG_SECURITY: compile them now, not at first use
EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE)

ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE
ACCEPT minutes    CHAR DEFAULT '10' PROMPT 'Check every how many minutes [10]: '
BEGIN
  pkg_security.login(q'[&admin_user]', q'[&admin_pw]');
END;
/
UNDEFINE admin_pw

PROMPT ===== 2. Service account uhis_scheduler
DECLARE
  l_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_n FROM system_user WHERE username = 'uhis_scheduler';
  IF l_n = 0 THEN
    -- random 24-character password, kept nowhere and never printed: nobody can log in with it
    pkg_security.create_user('uhis_scheduler', DBMS_RANDOM.STRING('X', 22) || 'a7',
                             'Automatic data load (scheduler job)', 'ADMIN');
    DBMS_OUTPUT.PUT_LINE('created');
  ELSE
    DBMS_OUTPUT.PUT_LINE('already there');
  END IF;
END;
/

PROMPT ===== 3. Job
BEGIN
  pkg_pipeline.schedule(TO_NUMBER('&minutes'));
END;
/
WHENEVER SQLERROR CONTINUE
COLUMN job_name FORMAT A16
COLUMN repeat_interval FORMAT A28
COLUMN next_run FORMAT A20
SELECT job_name, enabled, state, repeat_interval, TO_CHAR(next_run_date, 'DD-MON HH24:MI:SS') AS next_run
  FROM user_scheduler_jobs;
BEGIN pkg_security.logout; END;
/
PROMPT Automatic load is ON. Next: as URUGO_API run @08_api/01_pkg_uhis_api.sql (desktop buttons), restart the app.
PROMPT Off: EXEC pkg_pipeline.unschedule   or   pkg_security.set_status('uhis_scheduler','INACTIVE')
EXIT
