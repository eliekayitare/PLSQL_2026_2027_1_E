-- ===========================================
-- TRIGGER 1: Audit Log for Distributions
-- Purpose: Automatically records who gave what to whom
-- ===========================================
CREATE OR REPLACE TRIGGER trg_audit_distribution
AFTER INSERT ON distributions
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (log_id, table_name, action_performed, record_id, new_value, changed_by)
    VALUES (seq_audit.NEXTVAL, 'DISTRIBUTIONS', 'INSERT', :NEW.distribution_id, 
            'Farmer ' || :NEW.farmer_id || ' got ' || :NEW.quantity_given || ' bags of input ' || :NEW.input_id, USER);
END;
/

-- ===========================================
-- TRIGGER 2: Low Stock Alert
-- Purpose: Creates an emergency alert if inventory drops below 10 bags
-- ===========================================
CREATE OR REPLACE TRIGGER trg_low_stock_alert
AFTER UPDATE OF stock_quantity ON inventory
FOR EACH ROW
WHEN (NEW.stock_quantity < 10 AND OLD.stock_quantity >= 10)
BEGIN
    INSERT INTO alerts (alert_id, hub_id, input_id, alert_message)
    VALUES (seq_alert.NEXTVAL, :NEW.hub_id, :NEW.input_id, 'EMERGENCY: Stock dropped below 10 bags!');
END;
/

-- ===========================================
-- TRIGGER 3: Quota Enforcement (Anti-Fraud)
-- Purpose: Blocks any farmer from getting more than 2 bags per hectare
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enforce_quota
BEFORE INSERT ON distributions
FOR EACH ROW
DECLARE
    v_total_land_ha NUMBER;
    v_max_allowed_bags NUMBER;
    v_current_bags NUMBER;
BEGIN
    -- 1. Calculate the farmer's total land size
    SELECT NVL(SUM(land_size_hectares), 0) INTO v_total_land_ha 
    FROM land_parcels WHERE farmer_id = :NEW.farmer_id;

    -- 2. Rule: 2 bags allowed per 1 hectare
    v_max_allowed_bags := v_total_land_ha * 2;

    -- 3. Calculate how many bags they already received
    SELECT NVL(SUM(quantity_given), 0) INTO v_current_bags 
    FROM distributions WHERE farmer_id = :NEW.farmer_id;

    -- 4. Block the insert if they exceed the quota
    IF (v_current_bags + :NEW.quantity_given) > v_max_allowed_bags THEN
        RAISE_APPLICATION_ERROR(-20001, 'FRAUD BLOCKED: Quota exceeded. Max allowed: ' || v_max_allowed_bags || ' bags.');
    END IF;
END;
/