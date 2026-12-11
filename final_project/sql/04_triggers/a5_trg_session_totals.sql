CREATE OR REPLACE TRIGGER trg_session_totals
AFTER INSERT ON sensor_readings
FOR EACH ROW
BEGIN
    IF pkg_load.g_loading THEN
        RETURN;
    END IF;

    UPDATE monitoring_sessions
    SET    reading_count = reading_count + 1
    WHERE  session_id = :NEW.session_id;

    IF :NEW.tvc_est IS NOT NULL AND :NEW.quality_flag <> 'SPIKE' THEN
        UPDATE monitoring_sessions
        SET    first_minute_no = NVL(first_minute_no, :NEW.minute_no),
               first_tvc_est   = NVL(first_tvc_est, :NEW.tvc_est),
               last_minute_no  = :NEW.minute_no,
               last_tvc_est    = :NEW.tvc_est
        WHERE  session_id = :NEW.session_id;
    END IF;
END;
/
