CREATE OR REPLACE TRIGGER trg_reading_alert
AFTER INSERT ON sensor_readings
FOR EACH ROW
FOLLOWS trg_session_totals
DECLARE
    v_batch_id   NUMBER;
    v_batch_code VARCHAR2(20);
    v_prev_class NUMBER;
    v_severity   VARCHAR2(10);
    v_minutes    NUMBER;
BEGIN
    IF pkg_load.g_loading THEN
        RETURN;
    END IF;

    SELECT b.batch_id, b.batch_code, b.current_class_id
    INTO   v_batch_id, v_batch_code, v_prev_class
    FROM   monitoring_sessions s
    JOIN   beef_batches b ON b.batch_id = s.batch_id
    WHERE  s.session_id = :NEW.session_id;

    IF :NEW.class_id = 4 AND NVL(v_prev_class, 0) < 4 THEN
        BEGIN
            INSERT INTO spoilage_alerts (batch_id, reading_id, alert_type, severity, message)
            VALUES (v_batch_id, :NEW.reading_id, 'SPOILED', 'CRITICAL',
                    'Batch ' || v_batch_code || ' is SPOILED (estimated TVC ' || TO_CHAR(:NEW.tvc_est, 'FM990.00') ||
                    '). Do not sell. Dispose under inspection.');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN NULL;
        END;

    ELSIF :NEW.class_id > v_prev_class THEN
        IF :NEW.class_id = 3 THEN
            v_severity := 'WARNING';
        ELSE
            v_severity := 'INFO';
        END IF;
        BEGIN
            INSERT INTO spoilage_alerts (batch_id, reading_id, alert_type, severity, message)
            VALUES (v_batch_id, :NEW.reading_id, 'CLASS_UP', v_severity,
                    'Batch ' || v_batch_code || ' moved up to class ' || :NEW.class_id ||
                    ' (estimated TVC ' || TO_CHAR(:NEW.tvc_est, 'FM990.00') || ').');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN NULL;
        END;
    END IF;

    IF :NEW.temperature_c > pkg_rules.c_max_storage_temp THEN
        BEGIN
            INSERT INTO spoilage_alerts (batch_id, reading_id, alert_type, severity, message)
            VALUES (v_batch_id, :NEW.reading_id, 'HIGH_TEMP', 'WARNING',
                    'Batch ' || v_batch_code || ' is stored at ' || :NEW.temperature_c || ' C, above the ' ||
                    pkg_rules.c_max_storage_temp || ' C cold-chain limit.');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN NULL;
        END;
    END IF;

    IF :NEW.quality_flag = 'SPIKE' THEN
        BEGIN
            INSERT INTO spoilage_alerts (batch_id, reading_id, alert_type, severity, message)
            VALUES (v_batch_id, :NEW.reading_id, 'SENSOR_FAULT', 'WARNING',
                    'Reading at minute ' || :NEW.minute_no || ' of batch ' || v_batch_code || ' jumped more than ' ||
                    pkg_rules.c_max_jump_pct || '% (rule R6). Saved but not used to classify.');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN NULL;
        END;
    END IF;

    IF :NEW.class_id < 4 THEN
        v_minutes := pkg_predict.minutes_to_spoil(:NEW.session_id);
        IF v_minutes < pkg_rules.c_warn_minutes THEN
            BEGIN
                INSERT INTO spoilage_alerts (batch_id, reading_id, alert_type, severity, message)
                VALUES (v_batch_id, :NEW.reading_id, 'PREDICTED_SPOIL', 'WARNING',
                        'Batch ' || v_batch_code || ' is predicted to spoil in about ' || v_minutes ||
                        ' minutes. Sell or cool it now.');
            EXCEPTION
                WHEN DUP_VAL_ON_INDEX THEN NULL;
            END;
        END IF;
    END IF;
END;
/
