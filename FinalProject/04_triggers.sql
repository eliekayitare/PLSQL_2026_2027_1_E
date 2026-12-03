-- 🟢 [SAVE IN FILE: 04_triggers.sql]
CREATE OR REPLACE TRIGGER trg_high_tariff_alert
AFTER INSERT OR UPDATE OF applied_rate ON tariffs
FOR EACH ROW
BEGIN
    IF :NEW.applied_rate > 50 THEN
        INSERT INTO alerts (alert_id, tariff_id, alert_message)
        VALUES (seq_alert.NEXTVAL, :NEW.tariff_id, 
                'WARNING: High tariff rate of ' || :NEW.applied_rate || '% on product ' || :NEW.product_code);
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_tariff_history_update
AFTER UPDATE ON tariffs
FOR EACH ROW
BEGIN
    INSERT INTO history_log (log_id, action_type, performed_by, action_details)
    VALUES (seq_log.NEXTVAL, 'TARIFF_UPDATED', USER, 
            'Updated rate for product ' || :NEW.product_code || ' from ' || :OLD.applied_rate || ' to ' || :NEW.applied_rate);
END;
/

CREATE OR REPLACE TRIGGER trg_tariff_history_delete
AFTER DELETE ON tariffs
FOR EACH ROW
BEGIN
    INSERT INTO history_log (log_id, action_type, performed_by, action_details)
    VALUES (seq_log.NEXTVAL, 'TARIFF_DELETED', USER, 
            'Deleted tariff for product ' || :OLD.product_code || ' (Rate: ' || :OLD.applied_rate || ')');
END;
/

CREATE OR REPLACE TRIGGER trg_inactive_user_analyst
BEFORE UPDATE OF role ON users
FOR EACH ROW
BEGIN
    IF :NEW.role = 'Analyst' AND :NEW.is_active = 'N' THEN
        RAISE_APPLICATION_ERROR(-20005, 'Cannot promote an inactive user to Analyst.');
    END IF;
END;
/