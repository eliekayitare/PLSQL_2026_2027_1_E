-- =====================================================================
-- AeroState: 19_trigger_audit.sql   (run as AEROSTATE)
-- Requirement 6 (history): every important change is recorded in AUDIT_LOG
-- with WHO (the application user), WHAT (old and new value) and WHEN.
--
-- Three AFTER ... FOR EACH ROW triggers, all calling aerostate_audit.log_action:
--   trg_thresholds_audit : controller sets, changes or removes a risk limit
--   trg_alerts_audit     : an alert is opened or closed (with its note)
--   trg_users_audit      : an account is created or activated/deactivated
-- They are AFTER triggers, so a change that another rule blocks (for example
-- trg_alerts_close_rule) is never written to the history.
-- The history row is part of the same transaction: it is saved or undone
-- together with the change it describes.
-- Needs: 11_audit_alter.sql, 12_audit_pkg.sql
-- =====================================================================

-- ---------- Risk limits ----------
CREATE OR REPLACE TRIGGER trg_thresholds_audit
AFTER INSERT OR UPDATE OR DELETE
ON risk_thresholds
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    aerostate_audit.log_action('RISK_THRESHOLDS', 'SET_THRESHOLD', :NEW.route_id, NULL,
      'max_delay_rate=' || :NEW.max_delay_rate || '; min_flights=' || :NEW.window_size);

  ELSIF UPDATING THEN
    aerostate_audit.log_action('RISK_THRESHOLDS', 'SET_THRESHOLD', :NEW.route_id,
      'max_delay_rate=' || :OLD.max_delay_rate || '; min_flights=' || :OLD.window_size,
      'max_delay_rate=' || :NEW.max_delay_rate || '; min_flights=' || :NEW.window_size);

  ELSE  -- DELETING: the route goes back to the system default limits
    aerostate_audit.log_action('RISK_THRESHOLDS', 'DELETE', :OLD.route_id,
      'max_delay_rate=' || :OLD.max_delay_rate || '; min_flights=' || :OLD.window_size, NULL);
  END IF;
END trg_thresholds_audit;
/
SHOW ERRORS

-- ---------- Alerts ----------
CREATE OR REPLACE TRIGGER trg_alerts_audit
AFTER INSERT OR UPDATE OF status
ON alerts
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    -- an alert was raised (by trigger trg_stats_raise_alert)
    aerostate_audit.log_action('ALERTS', 'OPEN_ALERT', :NEW.alert_id, NULL,
      'route_id=' || :NEW.route_id || '; delay_rate=' || :NEW.delay_rate);

  ELSIF :OLD.status = 'OPEN' AND :NEW.status = 'CLOSED' THEN
    -- a controller closed it; the note explains the decision taken
    aerostate_audit.log_action('ALERTS', 'CLOSE_ALERT', :NEW.alert_id,
      'OPEN', 'CLOSED; note=' || :NEW.action_note);
  END IF;
END trg_alerts_audit;
/
SHOW ERRORS

-- ---------- User accounts ----------
CREATE OR REPLACE TRIGGER trg_users_audit
AFTER INSERT OR UPDATE OF status
ON users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    aerostate_audit.log_action('USERS', 'CREATE_USER', :NEW.user_id, NULL,
      'username=' || :NEW.username || '; role_id=' || :NEW.role_id || '; status=' || :NEW.status);

  ELSIF :OLD.status <> :NEW.status THEN
    -- activating or deactivating an account
    aerostate_audit.log_action('USERS', 'SET_STATUS', :NEW.user_id,
      :OLD.status, :NEW.status);
  END IF;
END trg_users_audit;
/
SHOW ERRORS
