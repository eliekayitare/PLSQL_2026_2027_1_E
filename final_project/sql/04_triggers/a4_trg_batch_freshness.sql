CREATE OR REPLACE TRIGGER trg_batch_freshness
AFTER INSERT ON sensor_readings
FOR EACH ROW
FOLLOWS trg_reading_alert
DECLARE
    v_batch_id NUMBER;
BEGIN
    IF pkg_load.g_loading OR :NEW.class_id IS NULL THEN
        RETURN;
    END IF;

    SELECT batch_id INTO v_batch_id
    FROM   monitoring_sessions
    WHERE  session_id = :NEW.session_id;

    UPDATE beef_batches
    SET    current_class_id = :NEW.class_id,
           last_tvc_est     = :NEW.tvc_est,
           last_reading_at  = :NEW.read_at
    WHERE  batch_id = v_batch_id;

    IF :NEW.class_id = 4 THEN
        UPDATE beef_batches
        SET    status = 'QUARANTINED'
        WHERE  batch_id = v_batch_id
        AND    status = 'MONITORING';
    END IF;
END;
/
