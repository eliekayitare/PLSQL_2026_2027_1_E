-- PKG_PIPELINE (phase 9): the whole data refresh in ONE call, and the automatic check.
--
--   run_all     import the 7 EICV7 files -> assess every household -> forecast 2027.
--               ADMIN only. Used by run_pipeline.sql (by hand) and by auto_check (the job).
--   auto_check  called by the scheduler job UHIS_AUTO_LOAD every few minutes:
--               HOUSEHOLD has rows      -> nothing to do (a cheap COUNT, then return)
--               HOUSEHOLD empty, no file -> nothing to do, try again next time
--               HOUSEHOLD empty, file in C:\uhis\data -> run_all, as the service account
--               the load fails          -> PIPELINE_FAILED in the audit log, and the job
--                                          disables itself (no endless retries); an ADMIN
--                                          fixes the cause, then calls schedule again
--   schedule / unschedule  create or drop the job (ADMIN).
--   run_now     ADMIN, from the desktop app: start run_all NOW in the background (a one-time
--               job UHIS_RUN_NOW), so the screen is not blocked for minutes. Refused when the
--               files are missing or a refresh is already running.
--   background_run  what UHIS_RUN_NOW executes; refuses to run outside a scheduler job.
--   status      ADMIN/AUDITOR: automatic load on/off, next check, running now, last result.
--
-- Who runs the job? Nobody types a password in a job, and no password is stored (rule kept
-- since phase 0). The job uses the service account uhis_scheduler, through
-- pkg_security.start_system_session, which ONLY this package may call (ACCESSIBLE BY).
-- Its password is random and was never shown, so no person can log in as it.
-- Off switch: pkg_security.set_status('uhis_scheduler', 'INACTIVE') or unschedule.
-- Every run is in the audit log as user uhis_scheduler: LOGIN, the import runs, PIPELINE_RUN.
--
-- Needs: GRANT CREATE JOB TO urugo (migrate/phase9_01_create_job.sql, as SYSDBA) and
-- PKG_IMPORT (compiled by run_import.sql). Installed by setup_auto_load.sql.

CREATE OR REPLACE PACKAGE pkg_pipeline AS
  c_job     CONSTANT VARCHAR2(30) := 'UHIS_AUTO_LOAD';
  c_job_now CONSTANT VARCHAR2(30) := 'UHIS_RUN_NOW';

  PROCEDURE run_all;
  PROCEDURE auto_check;
  PROCEDURE schedule (p_every_minutes NUMBER DEFAULT 10);
  PROCEDURE unschedule;
  PROCEDURE run_now;
  PROCEDURE background_run;
  FUNCTION  status RETURN SYS_REFCURSOR;
END pkg_pipeline;
/
SHOW ERRORS PACKAGE pkg_pipeline

CREATE OR REPLACE PACKAGE BODY pkg_pipeline AS

  PROCEDURE say (p_text VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSTIMESTAMP, 'HH24:MI:SS') || '  ' || p_text);
  END say;

  PROCEDURE run_all IS
    l_step   VARCHAR2(30);
    l_start  TIMESTAMP := SYSTIMESTAMP;
    l_took   INTERVAL DAY TO SECOND;
    l_hh     NUMBER;
    l_alerts NUMBER;
  BEGIN
    pkg_security.require_role('ADMIN');                       -- R5: only an administrator loads data

    l_step := 'IMPORT';
    say('1/3 import: empty the loaded tables, then load the 7 EICV7 files (rows checked one by one)');
    pkg_import.reset_loaded_data;
    pkg_import.load_all;

    l_step := 'ASSESSMENT';
    say('2/3 assessment: poverty, health, water and sanitation need of every household');
    pkg_assessment.assess_households;

    l_step := 'FORECAST';
    say('3/3 forecast: backtest both methods, keep the better one, forecast 2027 (trigger T6 writes alerts)');
    pkg_forecast.run_forecast;

    SELECT COUNT(*) INTO l_hh FROM household;
    SELECT COUNT(*) INTO l_alerts FROM alert WHERE alert_type = 'FORECAST';
    l_took := SYSTIMESTAMP - l_start;
    pkg_audit.log_action('PIPELINE_RUN', NULL, NULL, NULL,
      l_hh || ' households, ' || l_alerts || ' forecast alerts, '
      || ROUND(EXTRACT(MINUTE FROM l_took) * 60 + EXTRACT(SECOND FROM l_took)) || ' s');
    COMMIT;
    say('done: ' || l_hh || ' households, ' || l_alerts || ' forecast alerts');
  EXCEPTION
    WHEN OTHERS THEN
      -- each step commits its own work: the steps before l_step are done, the failed one is not
      ROLLBACK;
      IF l_step IS NOT NULL THEN
        pkg_audit.log_action('PIPELINE_FAILED', NULL, l_step, NULL, SUBSTR(SQLERRM, 1, 400));
      END IF;
      RAISE;
  END run_all;

  PROCEDURE auto_check IS
    l_hh   NUMBER;
    l_rows NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_hh FROM household WHERE ROWNUM = 1;
    IF l_hh > 0 THEN
      RETURN;                                                  -- data is there: nothing to do
    END IF;

    BEGIN
      SELECT COUNT(*) INTO l_rows FROM stg_household WHERE ROWNUM = 1;   -- opens the CSV file
    EXCEPTION
      WHEN OTHERS THEN
        RETURN;           -- no file (ORA-29913) yet: not an error for a watcher, look again next run
    END;
    IF l_rows = 0 THEN
      RETURN;
    END IF;

    pkg_security.start_system_session;                         -- uhis_scheduler, role ADMIN
    BEGIN
      run_all;
      pkg_security.logout;
    EXCEPTION
      WHEN OTHERS THEN
        pkg_security.logout;
        BEGIN
          DBMS_SCHEDULER.DISABLE(c_job, force => TRUE);        -- stop retrying a failing load
        EXCEPTION
          WHEN OTHERS THEN NULL;                               -- called by hand: there may be no job
        END;
        RAISE;                                                 -- the job log keeps the error too
    END;
  END auto_check;

  PROCEDURE unschedule IS
  BEGIN
    pkg_security.require_role('ADMIN');
    BEGIN
      DBMS_SCHEDULER.DROP_JOB(c_job, force => TRUE);
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE <> -27475 THEN RAISE; END IF;               -- ORA-27475: no such job, fine
    END;
    pkg_audit.log_action('AUTO_LOAD_OFF', NULL, c_job);
  END unschedule;

  PROCEDURE schedule (p_every_minutes NUMBER DEFAULT 10) IS
  BEGIN
    pkg_security.require_role('ADMIN');
    IF p_every_minutes IS NULL OR p_every_minutes <> TRUNC(p_every_minutes)
       OR p_every_minutes NOT BETWEEN 1 AND 1440 THEN
      pkg_errors.raise_error(-20030, 'the job interval must be 1 to 1440 whole minutes');
    END IF;
    BEGIN
      DBMS_SCHEDULER.DROP_JOB(c_job, force => TRUE);           -- schedule again = replace
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE <> -27475 THEN RAISE; END IF;
    END;
    DBMS_SCHEDULER.CREATE_JOB(
      job_name        => c_job,
      job_type        => 'STORED_PROCEDURE',
      job_action      => 'PKG_PIPELINE.AUTO_CHECK',
      repeat_interval => 'FREQ=MINUTELY;INTERVAL=' || p_every_minutes,
      enabled         => TRUE,
      comments        => 'UHIS: reload EICV7 data when HOUSEHOLD is empty and the files are there');
    pkg_audit.log_action('AUTO_LOAD_ON', NULL, c_job, NULL, 'every ' || p_every_minutes || ' min');
  END schedule;

  FUNCTION job_exists (p_job VARCHAR2) RETURN BOOLEAN IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM user_scheduler_jobs WHERE job_name = p_job;
    RETURN l_n > 0;
  END job_exists;

  PROCEDURE run_now IS
    l_rows NUMBER;
  BEGIN
    pkg_security.require_role('ADMIN');
    IF job_exists(c_job_now) THEN
      pkg_errors.raise_error(-20030, 'a data refresh is already running');
    END IF;
    BEGIN
      SELECT COUNT(*) INTO l_rows FROM stg_household WHERE ROWNUM = 1;
    EXCEPTION
      WHEN OTHERS THEN l_rows := 0;
    END;
    IF l_rows = 0 THEN
      pkg_errors.raise_error(-20030, 'no EICV7 files in the data folder (UHIS_DATA_DIR): nothing to load');
    END IF;
    pkg_audit.log_action('PIPELINE_REQUESTED', NULL, c_job_now);   -- WHO asked: the admin
    DBMS_SCHEDULER.CREATE_JOB(
      job_name   => c_job_now,
      job_type   => 'STORED_PROCEDURE',
      job_action => 'PKG_PIPELINE.BACKGROUND_RUN',
      enabled    => TRUE,                 -- no repeat_interval: runs once, then drops itself
      auto_drop  => TRUE,
      comments   => 'UHIS: full data refresh requested by ' || pkg_security.current_username);
  END run_now;

  PROCEDURE background_run IS
  BEGIN
    -- only the scheduler may run this: it logs in as the service account without a password
    IF SYS_CONTEXT('USERENV', 'BG_JOB_ID') IS NULL THEN
      pkg_errors.raise_error(pkg_errors.c_not_authorised, 'runs only as a scheduler job: use run_now');
    END IF;
    pkg_security.start_system_session;
    BEGIN
      run_all;
      pkg_security.logout;
    EXCEPTION
      WHEN OTHERS THEN
        pkg_security.logout;
        RAISE;
    END;
  END background_run;

  FUNCTION status RETURN SYS_REFCURSOR IS
    c SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ADMIN,AUDITOR');
    OPEN c FOR
      SELECT 'Automatic load' AS item,
             NVL((SELECT CASE WHEN enabled = 'TRUE'
                              THEN 'ON, checks every ' || REGEXP_SUBSTR(repeat_interval, '[0-9]+$') || ' min'
                              ELSE 'OFF (switched itself off after a failure: see the audit log)' END
                    FROM user_scheduler_jobs WHERE job_name = 'UHIS_AUTO_LOAD'), 'OFF') AS value
        FROM dual
      UNION ALL
      SELECT 'Next check', NVL((SELECT TO_CHAR(next_run_date, 'DD-MON HH24:MI:SS')
                                  FROM user_scheduler_jobs WHERE job_name = 'UHIS_AUTO_LOAD' AND enabled = 'TRUE'), '-')
        FROM dual
      UNION ALL
      SELECT 'Refresh running now', CASE WHEN EXISTS (SELECT 1 FROM user_scheduler_jobs WHERE job_name = 'UHIS_RUN_NOW')
                                         THEN 'YES: pages may be empty until it ends' ELSE 'no' END
        FROM dual
      UNION ALL
      SELECT 'Households loaded', TO_CHAR((SELECT COUNT(*) FROM household), 'FM999,999,990') FROM dual
      UNION ALL
      SELECT 'Last result', NVL((SELECT TO_CHAR(action_at, 'DD-MON HH24:MI') || '  ' || action || ' by ' || username
                                        || ': ' || NVL(new_value, record_key)
                                   FROM audit_log
                                  WHERE action IN ('PIPELINE_RUN', 'PIPELINE_FAILED')
                                  ORDER BY audit_id DESC FETCH FIRST 1 ROW ONLY), 'never run')
        FROM dual
      UNION ALL
      SELECT 'Service account', NVL((SELECT 'uhis_scheduler, ' || status FROM system_user
                                      WHERE username = 'uhis_scheduler'), 'missing: run setup_auto_load.sql')
        FROM dual;
    RETURN c;
  END status;

END pkg_pipeline;
/
SHOW ERRORS PACKAGE BODY pkg_pipeline

-- the interface schema calls run_now, schedule, unschedule and status (each checks the role)
GRANT EXECUTE ON pkg_pipeline TO urugo_api;

