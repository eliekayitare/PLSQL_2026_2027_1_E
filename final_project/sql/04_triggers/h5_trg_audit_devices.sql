CREATE OR REPLACE TRIGGER trg_audit_devices
AFTER INSERT OR UPDATE OF status, last_calibrated_at ON sensor_devices
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        pkg_security.write_audit('INSERT', 'SENSOR_DEVICES', :NEW.serial_no, NULL, :NEW.status);
        RETURN;
    END IF;

    IF :NEW.status <> :OLD.status THEN
        pkg_security.write_audit('UPDATE', 'SENSOR_DEVICES', :NEW.serial_no,
                                 'status ' || :OLD.status, 'status ' || :NEW.status);
    END IF;

    IF NVL(:NEW.last_calibrated_at, SYSDATE - 9999) <> NVL(:OLD.last_calibrated_at, SYSDATE - 9999) THEN
        pkg_security.write_audit('UPDATE', 'SENSOR_DEVICES', :NEW.serial_no, NULL,
                                 'calibrated by user ' || :NEW.calibrated_by);
    END IF;
END;
/
