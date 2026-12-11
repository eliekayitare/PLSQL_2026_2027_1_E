-- ============================================================================
-- TRIGGER 1: Immutable Audit Trail & Delete Protection on TOURISM_STATS
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_tourism_stats_audit
BEFORE INSERT OR UPDATE OR DELETE ON tourism_stats
FOR EACH ROW
DECLARE
    v_action VARCHAR2(20);
BEGIN
    IF DELETING THEN
        RAISE_APPLICATION_ERROR(-20004, 'DELETE BLOCKED: Historical tourism records cannot be deleted.');
    END IF;

    IF INSERTING THEN
        v_action := 'INSERT';
    ELSE
        v_action := 'UPDATE';
    END IF;

    INSERT INTO audit_log (
        audit_id, table_name, action_type, record_id, changed_by, change_timestamp, old_value, new_value
    ) VALUES (
        (SELECT NVL(MAX(audit_id), 0) + 1 FROM audit_log),
        'TOURISM_STATS',
        v_action,
        TO_CHAR(:NEW.stat_id),
        USER,
        SYSTIMESTAMP,
        TO_CHAR(:OLD.tourist_arrivals),
        TO_CHAR(:NEW.tourist_arrivals)
    );
END;
/
-- ============================================================================

-- ============================================================================
-- TRIGGER 2: Automatic Under-Preferred Destination Alert
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_under_visited_alert
AFTER INSERT OR UPDATE OF tourist_arrivals ON tourism_stats
FOR EACH ROW
DECLARE
    v_min_arrivals NUMBER := 200000;
BEGIN
    BEGIN
        SELECT min_annual_arrivals INTO v_min_arrivals
          FROM alert_thresholds
         WHERE threshold_id = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_min_arrivals := 200000;
    END;

    IF :NEW.tourist_arrivals < v_min_arrivals THEN
        INSERT INTO country_alerts (
            alert_id, country_id, alert_type, alert_message, created_at, status
        ) VALUES (
            (SELECT NVL(MAX(alert_id), 0) + 1 FROM country_alerts),
            :NEW.country_id,
            'Under-Preferred',
            'Recorded arrivals (' || :NEW.tourist_arrivals || ') fell below threshold (' || v_min_arrivals || ').',
            SYSTIMESTAMP,
            'Open'
        );
    END IF;
END;
/


-- ============================================================================
-- TRIGGER 3: Auto-Generate Cultural vs. Natural Promotion Strategy on Alert
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_auto_promotion_strategy
AFTER INSERT ON country_alerts
FOR EACH ROW
DECLARE
    v_asset_type VARCHAR2(50);
    v_focus      VARCHAR2(50);
    v_action     VARCHAR2(300);
BEGIN
    SELECT NVL(dominant_asset_type, 'Balanced') INTO v_asset_type
      FROM countries
     WHERE country_id = :NEW.country_id;

    IF v_asset_type = 'Cultural' THEN
        v_focus  := 'Cultural Heritage';
        v_action := 'Auto-Plan: Promote UNESCO heritage festivals, museums, and historical circuits.';
    ELSIF v_asset_type = 'Natural' THEN
        v_focus  := 'Eco-Wildlife';
        v_action := 'Auto-Plan: Launch eco-safari packages, national park trails, and conservation tours.';
    ELSE
        v_focus  := 'Balanced Heritage & Eco';
        v_action := 'Auto-Plan: Bundle cultural heritage tours with flagship wildlife experiences.';
    END IF;

    INSERT INTO promotion_strategies (
        strategy_id, country_id, alert_id, focus_area, recommended_action
    ) VALUES (
        (SELECT NVL(MAX(strategy_id), 0) + 1 FROM promotion_strategies),
        :NEW.country_id,
        :NEW.alert_id,
        v_focus,
        v_action
    );
END;
/

-- ============================================================================
-- TRIGGER 4: User Role & Active Status Governance Audit
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_users_governance_audit
AFTER UPDATE OF is_active, role_id ON users
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (
        audit_id, table_name, action_type, record_id, changed_by, change_timestamp, old_value, new_value
    ) VALUES (
        (SELECT NVL(MAX(audit_id), 0) + 1 FROM audit_log),
        'USERS',
        'UPDATE',
        TO_CHAR(:NEW.user_id),
        USER,
        SYSTIMESTAMP,
        'Active:' || :OLD.is_active || ',Role:' || :OLD.role_id,
        'Active:' || :NEW.is_active || ',Role:' || :NEW.role_id
    );
END;
/







