CREATE OR REPLACE PACKAGE BODY pkg_lookup AS

    FUNCTION batch_id_of (p_batch_code IN VARCHAR2) RETURN NUMBER IS
        v_batch_id NUMBER;
    BEGIN
        SELECT batch_id INTO v_batch_id
        FROM   beef_batches
        WHERE  batch_code = UPPER(p_batch_code);
        RETURN v_batch_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Batch ' || p_batch_code || ' does not exist.');
    END batch_id_of;


    FUNCTION device_id_of (p_serial_no IN VARCHAR2) RETURN NUMBER IS
        v_device_id NUMBER;
    BEGIN
        SELECT device_id INTO v_device_id
        FROM   sensor_devices
        WHERE  serial_no = UPPER(p_serial_no);
        RETURN v_device_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Device ' || p_serial_no || ' does not exist.');
    END device_id_of;


    FUNCTION open_session_of (p_batch_code IN VARCHAR2) RETURN NUMBER IS
        v_session_id NUMBER;
    BEGIN
        SELECT s.session_id INTO v_session_id
        FROM   monitoring_sessions s
        JOIN   beef_batches b ON b.batch_id = s.batch_id
        WHERE  b.batch_code = UPPER(p_batch_code)
        AND    s.status = 'OPEN';
        RETURN v_session_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END open_session_of;


    FUNCTION next_minute (p_batch_code IN VARCHAR2) RETURN NUMBER IS
        v_session_id NUMBER;
        v_last       NUMBER;
    BEGIN
        v_session_id := open_session_of(p_batch_code);

        SELECT NVL(MAX(minute_no), 0) INTO v_last
        FROM   sensor_readings
        WHERE  session_id = v_session_id;

        RETURN v_last + 1;
    END next_minute;

END pkg_lookup;
/
