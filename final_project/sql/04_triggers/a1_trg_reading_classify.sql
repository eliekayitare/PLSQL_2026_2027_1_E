CREATE OR REPLACE TRIGGER trg_reading_classify
BEFORE INSERT ON sensor_readings
FOR EACH ROW
FOLLOWS trg_reading_quality
BEGIN
    IF :NEW.read_at IS NULL THEN
        :NEW.read_at := SYSDATE;
    END IF;
    IF :NEW.entered_by IS NULL THEN
        :NEW.entered_by := pkg_security.g_user_id;
    END IF;

    IF :NEW.source <> 'LIVE' THEN
        RETURN;
    END IF;

    :NEW.tvc_est := pkg_predict.estimate_tvc(:NEW.minute_no, :NEW.mq2, :NEW.mq3, :NEW.mq4, :NEW.mq5,
                                             :NEW.mq135, :NEW.mq136, :NEW.mq137, :NEW.mq138);

    IF :NEW.quality_flag = 'SPIKE' THEN
        :NEW.class_id := NULL;
    ELSE
        :NEW.class_id := pkg_predict.class_for_tvc(:NEW.tvc_est);
    END IF;
END;
/
