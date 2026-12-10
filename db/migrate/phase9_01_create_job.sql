-- Phase 9 (run ONCE): URUGO may create the scheduler job UHIS_AUTO_LOAD (pkg_pipeline.schedule).
-- A job runs with its owner's privileges, so the grant goes to URUGO directly, not through a role.
-- Run as SYSDBA:  sqlplus / as sysdba '@migrate/phase9_01_create_job.sql'
ALTER SESSION SET CONTAINER = XEPDB1;
GRANT CREATE JOB TO urugo;
SELECT privilege FROM dba_sys_privs WHERE grantee = 'URUGO' AND privilege = 'CREATE JOB';
EXIT
