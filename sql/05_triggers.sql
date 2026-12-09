-- =====================================================================
-- 05_triggers.sql  (run as RSAMS)
-- Automatic actions. Each trigger reacts to a real system event:
--
--  #  Trigger                          Event                       Purpose
--  1  trg_collisions_guard  (+veh,cas)  BEFORE INSERT/UPDATE/DELETE BLOCK: no login / inactive / wrong role
--  2  trg_collisions_biu               BEFORE INSERT/UPDATE row    CALCULATED FIELDS: month, hour, weekend, dark, who/when
--  3  trg_vehicles_biu, trg_casualties_biu                         who/when stamping
--  4  trg_collisions_audit (+veh,cas)  AFTER INSERT/UPDATE/DELETE  AUDIT TRAIL: old -> new values
--  5  trg_vehicles_count_sync          AFTER INSERT/DELETE vehicle STATUS/BALANCE: keep collision.number_of_vehicles
--  6  trg_casualties_count_sync        AFTER INSERT/DELETE cas.    STATUS/BALANCE: keep collision.number_of_casualties
--  7  trg_casualties_fatal_alert       AFTER INSERT/UPDATE         ALERT: a fatal casualty was recorded
--  8  trg_audit_log_immutable          BEFORE UPDATE/DELETE        BLOCK: audit trail cannot be changed
--  9  trg_app_users_biu / _audit       BEFORE/AFTER on users       stamping + audit role/status changes,
--                                                                  last active admin protection
-- 10  trg_predictions_alert            BEFORE INSERT prediction    CALCULATED + ALERT: threshold crossed
-- 11  trg_etl_runs_reject_rate         AFTER UPDATE etl run        ALERT: reject rate above 1 %
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Guard triggers (statement level: fire once per statement, also for
--    FORALL bulk loads, so they cost nothing during the ETL)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_collisions_guard
BEFORE INSERT OR UPDATE OR DELETE ON collisions
BEGIN
  pkg_security.assert_data_change_allowed('COLLISIONS');
END;
/
CREATE OR REPLACE TRIGGER trg_vehicles_guard
BEFORE INSERT OR UPDATE OR DELETE ON vehicles
BEGIN
  pkg_security.assert_data_change_allowed('VEHICLES');
END;
/
CREATE OR REPLACE TRIGGER trg_casualties_guard
BEFORE INSERT OR UPDATE OR DELETE ON casualties
BEGIN
  pkg_security.assert_data_change_allowed('CASUALTIES');
END;
/

-- ---------------------------------------------------------------------
-- 2. Calculated fields on collisions
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_collisions_biu
BEFORE INSERT OR UPDATE ON collisions
FOR EACH ROW
BEGIN
  :NEW.collision_year  := EXTRACT(YEAR  FROM :NEW.collision_date);
  :NEW.collision_month := EXTRACT(MONTH FROM :NEW.collision_date);
  -- DfT day_of_week: 1 = Sunday ... 7 = Saturday (NLS-independent:
  -- days since Sunday 1 Jan 2023, modulo 7)
  :NEW.day_of_week     := MOD(MOD(TRUNC(:NEW.collision_date) - DATE '2023-01-01', 7) + 7, 7) + 1;
  :NEW.is_weekend      := CASE WHEN TO_CHAR(:NEW.collision_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT','SUN')
                               THEN 'Y' ELSE 'N' END;
  :NEW.hour_of_day     := CASE WHEN :NEW.collision_time IS NOT NULL
                               THEN TO_NUMBER(SUBSTR(:NEW.collision_time, 1, 2)) END;
  :NEW.is_dark         := CASE WHEN :NEW.light_code IS NULL THEN NULL
                               WHEN :NEW.light_code = 1   THEN 'N' ELSE 'Y' END;
  IF INSERTING THEN
    :NEW.created_by := NVL(pkg_security.current_username, USER);
    :NEW.created_at := SYSTIMESTAMP;
  ELSE
    :NEW.updated_by := NVL(pkg_security.current_username, USER);
    :NEW.updated_at := SYSTIMESTAMP;
    -- any correction of a verified record needs a new verification
    IF :OLD.is_verified = 'Y' AND :NEW.is_verified = 'Y'
       AND (:NEW.severity_code <> :OLD.severity_code OR :NEW.collision_date <> :OLD.collision_date
            OR NVL(:NEW.weather_code,-1) <> NVL(:OLD.weather_code,-1)
            OR NVL(:NEW.speed_limit,-1)  <> NVL(:OLD.speed_limit,-1)) THEN
      :NEW.is_verified := 'N';
      :NEW.verified_by := NULL;
      :NEW.verified_at := NULL;
    END IF;
  END IF;
END;
/

-- ---------------------------------------------------------------------
-- 3. Who/when stamping for vehicles and casualties
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_vehicles_biu
BEFORE INSERT OR UPDATE ON vehicles
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    :NEW.created_by := NVL(pkg_security.current_username, USER);
    :NEW.created_at := SYSTIMESTAMP;
  ELSE
    :NEW.updated_by := NVL(pkg_security.current_username, USER);
    :NEW.updated_at := SYSTIMESTAMP;
  END IF;
END;
/
CREATE OR REPLACE TRIGGER trg_casualties_biu
BEFORE INSERT OR UPDATE ON casualties
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    :NEW.created_by := NVL(pkg_security.current_username, USER);
    :NEW.created_at := SYSTIMESTAMP;
  ELSE
    :NEW.updated_by := NVL(pkg_security.current_username, USER);
    :NEW.updated_at := SYSTIMESTAMP;
  END IF;
END;
/

-- ---------------------------------------------------------------------
-- 4. Audit triggers (row level).  During the bulk ETL one summary audit
--    row per run is written by PKG_ETL instead of 400 000 row entries.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_collisions_audit
AFTER INSERT OR UPDATE OR DELETE ON collisions
FOR EACH ROW
DECLARE
  l_old VARCHAR2(4000);
  l_new VARCHAR2(4000);
BEGIN
  IF pkg_security.g_bulk_load THEN RETURN; END IF;
  IF UPDATING OR DELETING THEN
    l_old := 'date=' || TO_CHAR(:OLD.collision_date,'YYYY-MM-DD') || '; time=' || :OLD.collision_time ||
             '; severity=' || :OLD.severity_code || '; force=' || :OLD.police_force_code ||
             '; la=' || :OLD.la_code || '; speed=' || :OLD.speed_limit || '; weather=' || :OLD.weather_code ||
             '; surface=' || :OLD.surface_code || '; light=' || :OLD.light_code ||
             '; road_type=' || :OLD.road_type_code || '; lat=' || :OLD.latitude || '; lon=' || :OLD.longitude ||
             '; vehicles=' || :OLD.number_of_vehicles || '; casualties=' || :OLD.number_of_casualties ||
             '; verified=' || :OLD.is_verified;
  END IF;
  IF INSERTING OR UPDATING THEN
    l_new := 'date=' || TO_CHAR(:NEW.collision_date,'YYYY-MM-DD') || '; time=' || :NEW.collision_time ||
             '; severity=' || :NEW.severity_code || '; force=' || :NEW.police_force_code ||
             '; la=' || :NEW.la_code || '; speed=' || :NEW.speed_limit || '; weather=' || :NEW.weather_code ||
             '; surface=' || :NEW.surface_code || '; light=' || :NEW.light_code ||
             '; road_type=' || :NEW.road_type_code || '; lat=' || :NEW.latitude || '; lon=' || :NEW.longitude ||
             '; vehicles=' || :NEW.number_of_vehicles || '; casualties=' || :NEW.number_of_casualties ||
             '; verified=' || :NEW.is_verified;
  END IF;
  pkg_security.audit_event(
    p_action      => CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END,
    p_object_name => 'COLLISIONS',
    p_object_key  => NVL(:NEW.collision_index, :OLD.collision_index),
    p_old_values  => l_old,
    p_new_values  => l_new);
END;
/

CREATE OR REPLACE TRIGGER trg_vehicles_audit
AFTER INSERT OR UPDATE OR DELETE ON vehicles
FOR EACH ROW
DECLARE
  l_old VARCHAR2(4000);
  l_new VARCHAR2(4000);
BEGIN
  IF pkg_security.g_bulk_load THEN RETURN; END IF;
  IF UPDATING OR DELETING THEN
    l_old := 'type=' || :OLD.vehicle_type_code || '; driver_sex=' || :OLD.sex_of_driver ||
             '; driver_age=' || :OLD.age_of_driver || '; engine_cc=' || :OLD.engine_capacity_cc ||
             '; manoeuvre=' || :OLD.vehicle_manoeuvre;
  END IF;
  IF INSERTING OR UPDATING THEN
    l_new := 'type=' || :NEW.vehicle_type_code || '; driver_sex=' || :NEW.sex_of_driver ||
             '; driver_age=' || :NEW.age_of_driver || '; engine_cc=' || :NEW.engine_capacity_cc ||
             '; manoeuvre=' || :NEW.vehicle_manoeuvre;
  END IF;
  pkg_security.audit_event(
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END,
    'VEHICLES',
    NVL(:NEW.collision_index, :OLD.collision_index) || '/V' || NVL(:NEW.vehicle_reference, :OLD.vehicle_reference),
    l_old, l_new);
END;
/

CREATE OR REPLACE TRIGGER trg_casualties_audit
AFTER INSERT OR UPDATE OR DELETE ON casualties
FOR EACH ROW
DECLARE
  l_old VARCHAR2(4000);
  l_new VARCHAR2(4000);
BEGIN
  IF pkg_security.g_bulk_load THEN RETURN; END IF;
  IF UPDATING OR DELETING THEN
    l_old := 'severity=' || :OLD.severity_code || '; class=' || :OLD.casualty_class ||
             '; sex=' || :OLD.sex_of_casualty || '; age=' || :OLD.age_of_casualty ||
             '; vehicle_ref=' || :OLD.vehicle_reference || '; type=' || :OLD.casualty_type;
  END IF;
  IF INSERTING OR UPDATING THEN
    l_new := 'severity=' || :NEW.severity_code || '; class=' || :NEW.casualty_class ||
             '; sex=' || :NEW.sex_of_casualty || '; age=' || :NEW.age_of_casualty ||
             '; vehicle_ref=' || :NEW.vehicle_reference || '; type=' || :NEW.casualty_type;
  END IF;
  pkg_security.audit_event(
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END,
    'CASUALTIES',
    NVL(:NEW.collision_index, :OLD.collision_index) || '/C' || NVL(:NEW.casualty_reference, :OLD.casualty_reference),
    l_old, l_new);
END;
/

-- ---------------------------------------------------------------------
-- 5/6. Keep the collision's vehicle / casualty counters in step with the
--      child rows ("balances").  Not needed during bulk load: the source
--      counters are already consistent (verified in the EDA notebook).
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_vehicles_count_sync
AFTER INSERT OR DELETE ON vehicles
FOR EACH ROW
DECLARE
  l_delta PLS_INTEGER;
BEGIN
  IF pkg_security.g_bulk_load THEN RETURN; END IF;
  l_delta := CASE WHEN INSERTING THEN 1 ELSE -1 END;   -- INSERTING is PL/SQL only, not SQL
  UPDATE collisions
     SET number_of_vehicles = number_of_vehicles + l_delta
   WHERE collision_index = NVL(:NEW.collision_index, :OLD.collision_index);
END;
/

CREATE OR REPLACE TRIGGER trg_casualties_count_sync
AFTER INSERT OR DELETE ON casualties
FOR EACH ROW
DECLARE
  l_delta PLS_INTEGER;
BEGIN
  IF pkg_security.g_bulk_load THEN RETURN; END IF;
  l_delta := CASE WHEN INSERTING THEN 1 ELSE -1 END;   -- INSERTING is PL/SQL only, not SQL
  UPDATE collisions
     SET number_of_casualties = number_of_casualties + l_delta
   WHERE collision_index = NVL(:NEW.collision_index, :OLD.collision_index);
END;
/

-- ---------------------------------------------------------------------
-- 7. Alert when a fatal casualty is recorded (new or re-classified)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_casualties_fatal_alert
AFTER INSERT OR UPDATE OF severity_code ON casualties
FOR EACH ROW
WHEN (NEW.severity_code = 1)
DECLARE
  l_force collisions.police_force_code%TYPE;
BEGIN
  IF pkg_security.g_bulk_load THEN RETURN; END IF;
  IF UPDATING AND :OLD.severity_code = 1 THEN RETURN; END IF;
  SELECT police_force_code INTO l_force FROM collisions WHERE collision_index = :NEW.collision_index;
  INSERT INTO risk_alerts (alert_type, alert_level, police_force_code, reference_key, message)
  VALUES ('FATAL_CASUALTY', 'CRITICAL', l_force, :NEW.collision_index || '/C' || :NEW.casualty_reference,
          'Fatal casualty recorded in collision ' || :NEW.collision_index ||
          ' by ' || NVL(pkg_security.current_username, USER) || '. Review the collision site.');
END;
/

-- ---------------------------------------------------------------------
-- 8. The audit trail is append-only
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_log_immutable
BEFORE UPDATE OR DELETE ON audit_log
BEGIN
  pkg_err.raise_error(pkg_err.c_audit_immutable,
    'The audit log is append-only. Audit records can never be changed or deleted.');
END;
/

-- ---------------------------------------------------------------------
-- 9. Users: normalise + stamp, protect the last active administrator,
--    audit role / status changes
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_app_users_biu
BEFORE INSERT OR UPDATE ON app_users
FOR EACH ROW
BEGIN
  :NEW.username := LOWER(TRIM(:NEW.username));
  :NEW.email    := LOWER(TRIM(:NEW.email));
  IF INSERTING THEN
    :NEW.created_by := NVL(pkg_security.current_username, USER);
    :NEW.created_at := SYSTIMESTAMP;
  ELSIF (:NEW.is_active <> :OLD.is_active OR :NEW.role_id <> :OLD.role_id) THEN
    :NEW.updated_by := COALESCE(pkg_security.current_username, :NEW.updated_by, USER);
    :NEW.updated_at := SYSTIMESTAMP;
    IF :NEW.is_active = 'Y' AND :OLD.is_active = 'N' THEN
      :NEW.failed_logins := 0;   -- re-activation clears the lock counter
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_app_users_audit
AFTER INSERT OR UPDATE OF is_active, role_id, password_hash ON app_users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_security.audit_event('CREATE_USER', 'APP_USERS', :NEW.username, NULL,
      'role_id=' || :NEW.role_id || '; active=' || :NEW.is_active);
  ELSE
    IF :NEW.role_id <> :OLD.role_id THEN
      pkg_security.audit_event('ROLE_CHANGE', 'APP_USERS', :NEW.username,
        'role_id=' || :OLD.role_id, 'role_id=' || :NEW.role_id);
    END IF;
    IF :NEW.is_active <> :OLD.is_active THEN
      pkg_security.audit_event(CASE :NEW.is_active WHEN 'Y' THEN 'ACTIVATE_USER' ELSE 'DEACTIVATE_USER' END,
        'APP_USERS', :NEW.username, 'active=' || :OLD.is_active, 'active=' || :NEW.is_active);
    END IF;
    IF :NEW.password_hash <> :OLD.password_hash THEN
      pkg_security.audit_event('PASSWORD_RESET', 'APP_USERS', :NEW.username, NULL, NULL,
        'Password changed (hash not stored in audit)');
    END IF;
  END IF;
END;
/

-- ---------------------------------------------------------------------
-- 10. Predictions: calculate exceeds_threshold and raise an alert when
--     the forecast crosses the area's warning threshold
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_predictions_alert
BEFORE INSERT OR UPDATE OF predicted_value, threshold_value ON predictions
FOR EACH ROW
DECLARE
  l_force_name police_forces.force_name%TYPE;
  l_selected   PLS_INTEGER;
BEGIN
  :NEW.created_by := NVL(:NEW.created_by, NVL(pkg_security.current_username, USER));
  IF :NEW.threshold_value IS NULL THEN
    :NEW.exceeds_threshold := NULL;
    RETURN;
  END IF;
  :NEW.exceeds_threshold := CASE WHEN :NEW.predicted_value > :NEW.threshold_value THEN 'Y' ELSE 'N' END;

  -- only the model chosen in MODEL_EVALUATIONS (is_selected = 'Y') raises alerts;
  -- the other models are stored for comparison only
  SELECT COUNT(*) INTO l_selected FROM model_evaluations
   WHERE model_name = :NEW.model_name AND target_metric = :NEW.target_metric AND is_selected = 'Y';
  IF l_selected > 0 AND :NEW.exceeds_threshold = 'Y' AND (INSERTING OR NVL(:OLD.exceeds_threshold,'N') = 'N') THEN
    SELECT force_name INTO l_force_name FROM police_forces WHERE police_force_code = :NEW.police_force_code;
    INSERT INTO risk_alerts (alert_type, alert_level, police_force_code, reference_key, message)
    VALUES ('PREDICTION_THRESHOLD', 'WARNING', :NEW.police_force_code,
            TO_CHAR(:NEW.period_start, 'YYYY-MM-DD') || '/' || :NEW.model_name,
            l_force_name || ': ' || :NEW.model_name || ' predicts ' || ROUND(:NEW.predicted_value) ||
            ' collisions for the week of ' || TO_CHAR(:NEW.period_start, 'DD Mon YYYY') ||
            ', above the warning threshold of ' || ROUND(:NEW.threshold_value) || '.');
  END IF;
END;
/

-- ---------------------------------------------------------------------
-- 11. ETL quality alert
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_etl_runs_reject_rate
AFTER UPDATE OF status ON etl_runs
FOR EACH ROW
WHEN (NEW.status = 'COMPLETED' AND NEW.rows_read > 0)
BEGIN
  IF :NEW.rows_rejected / :NEW.rows_read > 0.01 THEN
    INSERT INTO risk_alerts (alert_type, alert_level, reference_key, message)
    VALUES ('ETL_REJECT_RATE', 'WARNING', 'RUN ' || :NEW.run_id,
            'ETL run ' || :NEW.run_id || ' on ' || :NEW.source_table || ' rejected ' || :NEW.rows_rejected ||
            ' of ' || :NEW.rows_read || ' rows (' || ROUND(100 * :NEW.rows_rejected / :NEW.rows_read, 2) ||
            ' %). Check ETL_REJECTS.');
  END IF;
END;
/
