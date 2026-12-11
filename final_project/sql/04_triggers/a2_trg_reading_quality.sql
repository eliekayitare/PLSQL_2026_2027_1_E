CREATE OR REPLACE TRIGGER trg_reading_quality
BEFORE INSERT ON sensor_readings
FOR EACH ROW
DECLARE
    v_last_minute NUMBER;
    v_prev        sensor_readings%ROWTYPE;
    v_limit       NUMBER;
BEGIN
    IF pkg_load.g_loading THEN
        RETURN;
    END IF;

    IF LEAST(:NEW.mq2, :NEW.mq3, :NEW.mq4, :NEW.mq5, :NEW.mq135, :NEW.mq136, :NEW.mq137, :NEW.mq138) = 0 THEN
        :NEW.quality_flag := 'SENSOR_ZERO';
        RETURN;
    END IF;

    SELECT MAX(minute_no) INTO v_last_minute
    FROM   sensor_readings
    WHERE  session_id = :NEW.session_id;

    IF v_last_minute IS NULL THEN
        :NEW.quality_flag := 'OK';
        RETURN;
    END IF;

    SELECT * INTO v_prev
    FROM   sensor_readings
    WHERE  session_id = :NEW.session_id
    AND    minute_no = v_last_minute
    AND    ROWNUM = 1;

    v_limit := pkg_rules.c_max_jump_pct;
    IF    (v_prev.mq2   > 0 AND ABS(:NEW.mq2   - v_prev.mq2)   / v_prev.mq2   * 100 > v_limit)
       OR (v_prev.mq3   > 0 AND ABS(:NEW.mq3   - v_prev.mq3)   / v_prev.mq3   * 100 > v_limit)
       OR (v_prev.mq4   > 0 AND ABS(:NEW.mq4   - v_prev.mq4)   / v_prev.mq4   * 100 > v_limit)
       OR (v_prev.mq5   > 0 AND ABS(:NEW.mq5   - v_prev.mq5)   / v_prev.mq5   * 100 > v_limit)
       OR (v_prev.mq135 > 0 AND ABS(:NEW.mq135 - v_prev.mq135) / v_prev.mq135 * 100 > v_limit)
       OR (v_prev.mq136 > 0 AND ABS(:NEW.mq136 - v_prev.mq136) / v_prev.mq136 * 100 > v_limit)
       OR (v_prev.mq137 > 0 AND ABS(:NEW.mq137 - v_prev.mq137) / v_prev.mq137 * 100 > v_limit)
       OR (v_prev.mq138 > 0 AND ABS(:NEW.mq138 - v_prev.mq138) / v_prev.mq138 * 100 > v_limit) THEN
        :NEW.quality_flag := 'SPIKE';
    ELSE
        :NEW.quality_flag := 'OK';
    END IF;
END;
/
