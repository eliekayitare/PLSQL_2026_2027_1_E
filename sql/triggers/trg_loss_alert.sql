
-- Trigger: rule R8, a loss above the limit creates an alert.


-- Rule R8: a loss above c_alert_loss_pct % of the harvest
-- an alert that an officer must look at
CREATE OR REPLACE TRIGGER trg_loss_alert
AFTER INSERT ON loss_records
FOR EACH ROW
DECLARE
    v_harvest    NUMBER;
    v_entered_by NUMBER;
    v_pct        NUMBER;
BEGIN
    SELECT crop_harvest_kg, entered_by INTO v_harvest, v_entered_by
    FROM   harvest_records WHERE record_id = :NEW.record_id;

    IF v_entered_by IS NOT NULL AND v_harvest > 0 THEN
        v_pct := ROUND(:NEW.total_loss_kg / v_harvest * 100, 1);
        IF v_pct > pkg_rules.c_alert_loss_pct THEN
            INSERT INTO loss_alerts (record_id, loss_pct, message)
            VALUES (:NEW.record_id, v_pct,
                    'Loss is ' || v_pct || '% of the harvest (limit '
                    || pkg_rules.c_alert_loss_pct || '%).');
        END IF;
    END IF;
END;
/

-- Check
SELECT object_name, object_type, status FROM user_objects
WHERE  object_name = 'TRG_LOSS_ALERT';
