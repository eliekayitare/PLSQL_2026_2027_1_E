-- Additional business actions; run as CONFLICT_MONITOR.
-- The existing STAGING_OFFICER_ACCESS_TRG is the fourth non-audit action.

-- Keep the stored event year consistent with the recorded start date.
CREATE OR REPLACE TRIGGER incident_event_year_trg
BEFORE INSERT OR UPDATE OF event_year, date_start ON incidents
FOR EACH ROW
BEGIN
    IF :NEW.date_start IS NOT NULL THEN
        IF :NEW.event_year IS NULL THEN
            :NEW.event_year := EXTRACT(YEAR FROM :NEW.date_start);
        ELSIF :NEW.event_year <> EXTRACT(YEAR FROM :NEW.date_start) THEN
            RAISE_APPLICATION_ERROR(-20501, 'Event year must match the recorded start date.');
        END IF;
    END IF;
END;
/
SHOW ERRORS TRIGGER incident_event_year_trg;

-- The database supplies the authenticated reviewer and review time.
CREATE OR REPLACE TRIGGER regional_review_identity_trg
BEFORE INSERT ON regional_alert_reviews
FOR EACH ROW
BEGIN
    :NEW.reviewer := SYS_CONTEXT('USERENV', 'SESSION_USER');
    :NEW.reviewed_at := SYSTIMESTAMP;
END;
/
SHOW ERRORS TRIGGER regional_review_identity_trg;

-- Do not allow an alert snapshot that fails the configured alert rule.
CREATE OR REPLACE TRIGGER regional_alert_rule_trg
BEFORE INSERT ON regional_alerts
FOR EACH ROW
BEGIN
    IF :NEW.event_count IS NULL OR :NEW.baseline_average IS NULL OR
       :NEW.minimum_events IS NULL OR :NEW.baseline_multiplier IS NULL OR
       :NEW.event_count < 0 OR :NEW.event_count <> TRUNC(:NEW.event_count) OR
       :NEW.baseline_average < 0 OR :NEW.minimum_events <= 0 OR
       :NEW.minimum_events <> TRUNC(:NEW.minimum_events) OR :NEW.baseline_multiplier <= 0 OR
       :NEW.event_count < :NEW.minimum_events OR
       (:NEW.baseline_average > 0 AND :NEW.event_count <= :NEW.baseline_average * :NEW.baseline_multiplier) THEN
        RAISE_APPLICATION_ERROR(-20502, 'Alert snapshot does not meet the regional threshold rule.');
    END IF;
END;
/
SHOW ERRORS TRIGGER regional_alert_rule_trg;
