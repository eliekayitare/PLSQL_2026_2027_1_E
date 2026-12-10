-- =============================================================
-- Clean Water Access Tracker
-- File   : 07_triggers.sql
-- Purpose: Automatic actions (triggers) and history (audit).
--   Automatic actions:
--     1. trg_district_flag      : flag a district when unsafe water > 30% (rule R5)
--     2. trg_district_alert     : create an alert when a district becomes flagged
--     3. trg_project_check      : block a project in a district that is not flagged,
--                                 and block any change to a closed project (R5, R6)
--     4. trg_project_status     : PLANNED -> IN_PROGRESS when families start being served
--     5. trg_project_done_alert : create an alert when a project is closed
--   History:
--     6. trg_audit_projects     : who created / changed / deleted a project, and when
--     7. trg_audit_users        : who activated / deactivated a user or changed a role
--     8. trg_audit_districts    : when a district was flagged or unflagged
-- =============================================================

CREATE OR REPLACE TRIGGER trg_district_flag
BEFORE UPDATE ON districts
FOR EACH ROW
BEGIN
  IF :NEW.unsafe_water_pct > pkg_rules.c_unsafe_flag_pct THEN
    :NEW.is_flagged := 'Y';
    IF :OLD.is_flagged = 'N' THEN
      :NEW.flagged_on := SYSDATE;
    END IF;
  ELSE
    :NEW.is_flagged := 'N';
    :NEW.flagged_on := NULL;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_district_alert
AFTER UPDATE ON districts
FOR EACH ROW
WHEN (NEW.is_flagged = 'Y' AND OLD.is_flagged = 'N')
BEGIN
  INSERT INTO district_alerts (district_id, alert_type, message)
  VALUES (:NEW.district_id, 'UNSAFE_WATER',
          :NEW.district_name || ': ' || :NEW.unsafe_water_pct ||
          '% of homes use unsafe water. A water project is needed.');
END;
/

CREATE OR REPLACE TRIGGER trg_project_check
BEFORE INSERT OR UPDATE ON water_projects
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_rules.check_flagged(:NEW.district_id);
    pkg_rules.check_families(:NEW.families_to_serve);
    pkg_rules.check_dates(:NEW.start_date, :NEW.end_date);
  END IF;

  IF UPDATING THEN
    IF :OLD.status = 'CLOSED' THEN
      RAISE_APPLICATION_ERROR(-20018,
        'Rule R6: project ' || :OLD.project_id || ' is closed and cannot be changed.');
    END IF;
    pkg_rules.check_dates(:NEW.start_date, :NEW.end_date);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_project_status
BEFORE UPDATE OF families_served ON water_projects
FOR EACH ROW
BEGIN
  IF :NEW.families_served > 0 AND :OLD.status = 'PLANNED' THEN
    :NEW.status := 'IN_PROGRESS';
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_project_done_alert
AFTER UPDATE OF status ON water_projects
FOR EACH ROW
WHEN (NEW.status = 'CLOSED' AND OLD.status <> 'CLOSED')
BEGIN
  INSERT INTO district_alerts (district_id, alert_type, message)
  VALUES (:NEW.district_id, 'PROJECT_DONE',
          'Project "' || :NEW.title || '" closed: ' || :NEW.families_served ||
          ' of ' || :NEW.families_to_serve || ' families now served.');
END;
/

CREATE OR REPLACE TRIGGER trg_audit_projects
AFTER INSERT OR UPDATE OR DELETE ON water_projects
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, record_id, action, column_name, new_value, done_by)
    VALUES ('WATER_PROJECTS', TO_CHAR(:NEW.project_id), 'INSERT', 'TITLE',
            :NEW.title || ' (' || :NEW.families_to_serve || ' families)',
            pkg_access.current_username);
  ELSIF UPDATING THEN
    IF :OLD.status <> :NEW.status THEN
      INSERT INTO audit_log (table_name, record_id, action, column_name, old_value, new_value, done_by)
      VALUES ('WATER_PROJECTS', TO_CHAR(:NEW.project_id), 'UPDATE', 'STATUS',
              :OLD.status, :NEW.status, pkg_access.current_username);
    END IF;
    IF :OLD.families_served <> :NEW.families_served THEN
      INSERT INTO audit_log (table_name, record_id, action, column_name, old_value, new_value, done_by)
      VALUES ('WATER_PROJECTS', TO_CHAR(:NEW.project_id), 'UPDATE', 'FAMILIES_SERVED',
              TO_CHAR(:OLD.families_served), TO_CHAR(:NEW.families_served), pkg_access.current_username);
    END IF;
  ELSIF DELETING THEN
    INSERT INTO audit_log (table_name, record_id, action, column_name, old_value, done_by)
    VALUES ('WATER_PROJECTS', TO_CHAR(:OLD.project_id), 'DELETE', 'TITLE',
            :OLD.title, pkg_access.current_username);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE ON app_users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, record_id, action, column_name, new_value, done_by)
    VALUES ('APP_USERS', TO_CHAR(:NEW.user_id), 'INSERT', 'USERNAME',
            :NEW.username, pkg_access.current_username);
  ELSE
    IF :OLD.is_active <> :NEW.is_active THEN
      INSERT INTO audit_log (table_name, record_id, action, column_name, old_value, new_value, done_by)
      VALUES ('APP_USERS', TO_CHAR(:NEW.user_id), 'UPDATE', 'IS_ACTIVE',
              :OLD.is_active, :NEW.is_active, pkg_access.current_username);
    END IF;
    IF :OLD.role_id <> :NEW.role_id THEN
      INSERT INTO audit_log (table_name, record_id, action, column_name, old_value, new_value, done_by)
      VALUES ('APP_USERS', TO_CHAR(:NEW.user_id), 'UPDATE', 'ROLE_ID',
              TO_CHAR(:OLD.role_id), TO_CHAR(:NEW.role_id), pkg_access.current_username);
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_districts
AFTER UPDATE ON districts
FOR EACH ROW
WHEN (NEW.is_flagged <> OLD.is_flagged)
BEGIN
  INSERT INTO audit_log (table_name, record_id, action, column_name, old_value, new_value, done_by)
  VALUES ('DISTRICTS', :NEW.district_name, 'UPDATE', 'IS_FLAGGED',
          :OLD.is_flagged, :NEW.is_flagged, pkg_access.current_username);
END;
/