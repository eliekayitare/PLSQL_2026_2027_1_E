CREATE OR REPLACE TRIGGER trg_audit_batches
AFTER INSERT OR UPDATE OF status, current_class_id ON beef_batches
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pkg_security.write_audit('INSERT', 'BEEF_BATCHES', :NEW.batch_code, NULL,
                                 :NEW.cut_type || ', ' || :NEW.weight_kg || ' kg, ' || :NEW.status);
        RETURN;
    END IF;

    IF :NEW.status <> :OLD.status THEN
        pkg_security.write_audit('UPDATE', 'BEEF_BATCHES', :NEW.batch_code,
                                 'status ' || :OLD.status, 'status ' || :NEW.status);
    END IF;

    IF NVL(:NEW.current_class_id, 0) <> NVL(:OLD.current_class_id, 0) THEN
        pkg_security.write_audit('UPDATE', 'BEEF_BATCHES', :NEW.batch_code,
                                 'class ' || :OLD.current_class_id, 'class ' || :NEW.current_class_id);
    END IF;
END;
/
