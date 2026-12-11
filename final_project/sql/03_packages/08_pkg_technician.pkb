CREATE OR REPLACE PACKAGE BODY pkg_technician AS

    PROCEDURE register_device (p_user_id   IN NUMBER,
                               p_serial_no IN VARCHAR2,
                               p_site_code IN VARCHAR2,
                               p_model     IN VARCHAR2 DEFAULT NULL) IS
        v_site_id NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'MANAGE_DEVICES');

        IF p_serial_no IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'A serial number is required.');
        END IF;
        BEGIN
            SELECT site_id INTO v_site_id FROM sites WHERE site_code = UPPER(p_site_code);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20014, 'Site ' || p_site_code || ' does not exist.');
        END;

        INSERT INTO sensor_devices (serial_no, site_id, model)
        VALUES (UPPER(p_serial_no), v_site_id, NVL(p_model, 'ESP32-WROOM 8xMQ + DHT11'));
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Device ' || UPPER(p_serial_no) || ' registered at ' || UPPER(p_site_code) || '.');
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20014, 'Device ' || p_serial_no || ' already exists.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END register_device;


    PROCEDURE calibrate_device (p_user_id IN NUMBER, p_device_id IN NUMBER) IS
        v_serial VARCHAR2(30);
        v_status VARCHAR2(10);
    BEGIN
        pkg_security.check_access(p_user_id, 'CALIBRATE_DEVICE');

        SELECT serial_no, status INTO v_serial, v_status FROM sensor_devices WHERE device_id = p_device_id;
        IF v_status = 'RETIRED' THEN
            RAISE_APPLICATION_ERROR(-20014, 'Device ' || v_serial || ' is RETIRED and cannot be calibrated.');
        END IF;

        UPDATE sensor_devices
        SET    last_calibrated_at = SYSDATE, calibrated_by = p_user_id, status = 'ACTIVE'
        WHERE  device_id = p_device_id;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Device ' || v_serial || ' calibrated and ACTIVE.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Device ' || p_device_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END calibrate_device;


    PROCEDURE set_device_status (p_user_id IN NUMBER, p_device_id IN NUMBER, p_status IN VARCHAR2) IS
        v_serial VARCHAR2(30);
    BEGIN
        pkg_security.check_access(p_user_id, 'MANAGE_DEVICES');

        IF UPPER(p_status) NOT IN ('ACTIVE', 'FAULTY', 'RETIRED') THEN
            RAISE_APPLICATION_ERROR(-20014, 'Device status must be ACTIVE, FAULTY or RETIRED.');
        END IF;

        SELECT serial_no INTO v_serial FROM sensor_devices WHERE device_id = p_device_id;
        UPDATE sensor_devices SET status = UPPER(p_status) WHERE device_id = p_device_id;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Device ' || v_serial || ' is now ' || UPPER(p_status) || '.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Device ' || p_device_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END set_device_status;


    PROCEDURE check_mq (p_sensor IN VARCHAR2, p_value IN NUMBER) IS
    BEGIN
        IF p_value IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'The ' || p_sensor || ' value is missing.');
        END IF;

        IF p_value < pkg_rules.c_mq_min OR p_value > pkg_rules.c_mq_max THEN
            RAISE_APPLICATION_ERROR(-20010, p_sensor || ' value ' || p_value || ' is outside ' ||
                                    pkg_rules.c_mq_min || '-' || pkg_rules.c_mq_max || ' (rule R4).');
        END IF;
    END check_mq;


    PROCEDURE check_values (p_temp IN NUMBER, p_hum IN NUMBER,
                            p_mq2 IN NUMBER, p_mq3 IN NUMBER, p_mq4 IN NUMBER, p_mq5 IN NUMBER,
                            p_mq135 IN NUMBER, p_mq136 IN NUMBER, p_mq137 IN NUMBER, p_mq138 IN NUMBER) IS
    BEGIN
        IF p_temp IS NULL OR p_hum IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'Temperature and humidity are required.');
        END IF;

        IF p_temp < pkg_rules.c_temp_min OR p_temp > pkg_rules.c_temp_max THEN
            RAISE_APPLICATION_ERROR(-20010, 'Temperature ' || p_temp || ' is outside ' ||
                                    pkg_rules.c_temp_min || ' to ' || pkg_rules.c_temp_max || ' C (rule R4).');
        END IF;

        IF p_hum < pkg_rules.c_hum_min OR p_hum > pkg_rules.c_hum_max THEN
            RAISE_APPLICATION_ERROR(-20010, 'Humidity ' || p_hum || ' is outside ' ||
                                    pkg_rules.c_hum_min || '-' || pkg_rules.c_hum_max || '% (rule R4).');
        END IF;

        check_mq('MQ2', p_mq2);
        check_mq('MQ3', p_mq3);
        check_mq('MQ4', p_mq4);
        check_mq('MQ5', p_mq5);
        check_mq('MQ135', p_mq135);
        check_mq('MQ136', p_mq136);
        check_mq('MQ137', p_mq137);
        check_mq('MQ138', p_mq138);
    END check_values;


    PROCEDURE check_session (p_session_id IN NUMBER, p_minute_no IN NUMBER) IS
        v_session_status VARCHAR2(10);
        v_device_status  VARCHAR2(10);
        v_serial         VARCHAR2(30);
        v_batch_id       NUMBER;
        v_last_minute    NUMBER;
    BEGIN
        SELECT s.status, d.status, d.serial_no, s.batch_id
        INTO   v_session_status, v_device_status, v_serial, v_batch_id
        FROM   monitoring_sessions s
        JOIN   sensor_devices d ON d.device_id = s.device_id
        WHERE  s.session_id = p_session_id;

        IF v_session_status <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(-20011, 'Monitoring session ' || p_session_id || ' is CLOSED (rule R5).');
        END IF;

        IF v_device_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20011, 'Device ' || v_serial || ' is ' || v_device_status ||
                                    '. Readings need an ACTIVE device (rule R5).');
        END IF;

        pkg_security.check_batch_open(v_batch_id);

        IF p_minute_no IS NULL OR p_minute_no < 1 THEN
            RAISE_APPLICATION_ERROR(-20014, 'The minute number must be 1 or more.');
        END IF;
        SELECT MAX(minute_no) INTO v_last_minute FROM sensor_readings WHERE session_id = p_session_id;
        IF p_minute_no <= v_last_minute THEN
            RAISE_APPLICATION_ERROR(-20012, 'Minute ' || p_minute_no || ' is not after the last reading (minute ' ||
                                    v_last_minute || ') (rule R5).');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Monitoring session ' || p_session_id || ' does not exist.');
    END check_session;


    PROCEDURE submit_reading (p_user_id    IN NUMBER,
                              p_session_id IN NUMBER,
                              p_minute_no  IN NUMBER,
                              p_temp       IN NUMBER,
                              p_hum        IN NUMBER,
                              p_mq2        IN NUMBER,
                              p_mq3        IN NUMBER,
                              p_mq4        IN NUMBER,
                              p_mq5        IN NUMBER,
                              p_mq135      IN NUMBER,
                              p_mq136      IN NUMBER,
                              p_mq137      IN NUMBER,
                              p_mq138      IN NUMBER) IS
        v_reading_id NUMBER;
        v_tvc        NUMBER;
        v_class_name VARCHAR2(20);
        v_flag       VARCHAR2(12);
    BEGIN
        pkg_security.check_access(p_user_id, 'SUBMIT_READING');

        check_values(p_temp, p_hum, p_mq2, p_mq3, p_mq4, p_mq5, p_mq135, p_mq136, p_mq137, p_mq138);

        check_session(p_session_id, p_minute_no);

        INSERT INTO sensor_readings (session_id, minute_no, temperature_c, humidity_pct,
                                     mq2, mq3, mq4, mq5, mq135, mq136, mq137, mq138, source, entered_by)
        VALUES (p_session_id, p_minute_no, p_temp, p_hum,
                p_mq2, p_mq3, p_mq4, p_mq5, p_mq135, p_mq136, p_mq137, p_mq138, 'LIVE', p_user_id)
        RETURNING reading_id INTO v_reading_id;
        COMMIT;

        SELECT r.tvc_est, c.class_name, r.quality_flag
        INTO   v_tvc, v_class_name, v_flag
        FROM   sensor_readings r
        LEFT JOIN freshness_classes c ON c.class_id = r.class_id
        WHERE  r.reading_id = v_reading_id;

        DBMS_OUTPUT.PUT_LINE('Reading ' || v_reading_id || ' saved (session ' || p_session_id || ', minute ' ||
                             p_minute_no || '): estimated TVC ' || NVL(TO_CHAR(v_tvc, 'FM990.00'), '-') ||
                             ', class ' || NVL(v_class_name, '-') || ', quality ' || v_flag || '.');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END submit_reading;

END pkg_technician;
/
