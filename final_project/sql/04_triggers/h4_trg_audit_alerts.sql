CREATE OR REPLACE TRIGGER trg_audit_alerts
AFTER INSERT OR UPDATE OF status ON spoilage_alerts
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pkg_security.write_audit('INSERT', 'SPOILAGE_ALERTS', :NEW.alert_id, NULL,
                                 :NEW.alert_type || ' ' || :NEW.severity, :NEW.message);
    ELSIF :NEW.status <> :OLD.status THEN
        pkg_security.write_audit('UPDATE', 'SPOILAGE_ALERTS', :NEW.alert_id,
                                 'status ' || :OLD.status, 'status ' || :NEW.status, :NEW.close_note);
    END IF;
END;
/
