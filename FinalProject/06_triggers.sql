/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 06_triggers.sql
  Purpose : Automatic actions (triggers) and history (audit log)
  Run as  : youth_jobs

  Automatic actions:
    1. trg_program_rule5      BEFORE INSERT on TRAINING_PROGRAMS  blocks a program in a district whose
                                                                youth unemployment is not above the limit (rule 5)
    2. trg_enroll_count       AFTER INSERT on ENROLLMENTS         adds 1 to the program's filled places
    3. trg_program_full       BEFORE UPDATE on TRAINING_PROGRAMS  sets status to FULL when all places are taken
    4. trg_prediction_alert   AFTER INSERT on DISTRICT_PREDICTIONS creates an alert when a district is predicted to get worse
    5. trg_persons_protect    BEFORE UPDATE/DELETE on PERSONS     blocks changing or deleting survey records (rule 6)
  History:
    trg_audit_programs, trg_audit_users, trg_audit_enrollments write who, what and when into AUDIT_LOG

  Custom error codes:
    ORA-20012  program not allowed in this district (rule 5)
    ORA-20020  survey records cannot be changed or deleted (rule 6)
*/

CREATE OR REPLACE TRIGGER trg_program_rule5
BEFORE INSERT ON training_programs
FOR EACH ROW
DECLARE
  v_rate     NUMBER;
  v_district VARCHAR2(50);
BEGIN
  v_rate := pkg_stats.get_youth_rate(:NEW.district_id);
  SELECT district_name INTO v_district FROM districts WHERE district_id = :NEW.district_id;
  IF v_rate <= pkg_rules.c_min_unemp_pct THEN
    RAISE_APPLICATION_ERROR(-20012, 'Program not allowed: ' || v_district || ' youth unemployment is '
      || v_rate || '%, it must be above ' || pkg_rules.c_min_unemp_pct || '% (rule 5).');
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_enroll_count
AFTER INSERT ON enrollments
FOR EACH ROW
BEGIN
  UPDATE training_programs
  SET filled_places = filled_places + 1
  WHERE program_id = :NEW.program_id;
END;
/

CREATE OR REPLACE TRIGGER trg_program_full
BEFORE UPDATE OF filled_places ON training_programs
FOR EACH ROW
BEGIN
  IF :NEW.filled_places >= :NEW.total_places AND :NEW.status = 'OPEN' THEN
    :NEW.status := 'FULL';
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_prediction_alert
AFTER INSERT ON district_predictions
FOR EACH ROW
DECLARE
  v_current NUMBER;
  v_name    VARCHAR2(50);
BEGIN
  SELECT youth_unemp_rate INTO v_current
  FROM district_year_stats
  WHERE district_id = :NEW.district_id
    AND survey_year = (SELECT MAX(survey_year) FROM district_year_stats WHERE district_id = :NEW.district_id);

  SELECT district_name INTO v_name FROM districts WHERE district_id = :NEW.district_id;

  IF :NEW.predicted_rate > v_current THEN
    INSERT INTO district_alerts (district_id, alert_type, message)
    VALUES (:NEW.district_id, 'RISING_UNEMPLOYMENT',
            v_name || ': youth unemployment predicted to rise from ' || v_current || '% to '
            || :NEW.predicted_rate || '% in ' || :NEW.target_year || ' (' || :NEW.method || ').');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    NULL;
END;
/

CREATE OR REPLACE TRIGGER trg_persons_protect
BEFORE UPDATE OR DELETE ON persons
FOR EACH ROW
BEGIN
  IF NOT pkg_load.g_loading THEN
    RAISE_APPLICATION_ERROR(-20020, 'Survey records cannot be changed or deleted (rule 6).');
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_programs
AFTER INSERT OR UPDATE ON training_programs
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_access.g_current_user, 'CREATE', 'TRAINING_PROGRAMS', :NEW.program_id, NULL,
            :NEW.program_name || ' | places=' || :NEW.total_places || ' | status=' || :NEW.status);
  ELSIF :OLD.status <> :NEW.status THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_access.g_current_user, :NEW.status, 'TRAINING_PROGRAMS', :NEW.program_id,
            'status=' || :OLD.status, 'status=' || :NEW.status);
  ELSE
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_access.g_current_user, 'UPDATE', 'TRAINING_PROGRAMS', :NEW.program_id,
            'filled=' || :OLD.filled_places, 'filled=' || :NEW.filled_places);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_users
AFTER UPDATE ON app_users
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_access.g_current_user, 'UPDATE', 'APP_USERS', :NEW.user_id,
          'status=' || :OLD.status, 'status=' || :NEW.status);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_enrollments
AFTER INSERT ON enrollments
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_access.g_current_user, 'ENROLL', 'ENROLLMENTS', :NEW.enrollment_id, NULL,
          'user=' || :NEW.user_id || ' | program=' || :NEW.program_id);
END;
/

SELECT trigger_name, triggering_event, table_name, status
FROM user_triggers
ORDER BY table_name, trigger_name;
