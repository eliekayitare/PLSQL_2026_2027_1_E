CREATE OR REPLACE PACKAGE BODY pkg_butcher AS

    PROCEDURE register_batch (p_user_id    IN NUMBER,
                              p_batch_code IN VARCHAR2,
                              p_cut_type   IN VARCHAR2,
                              p_weight_kg  IN NUMBER,
                              p_supplier   IN VARCHAR2 DEFAULT NULL) IS
        v_site_id NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'REGISTER_BATCH');

        IF p_batch_code IS NULL OR p_cut_type IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'Batch code and cut type are required.');
        END IF;
        IF p_weight_kg IS NULL OR p_weight_kg <= 0 THEN
            RAISE_APPLICATION_ERROR(-20014, 'Weight must be more than 0 kg.');
        END IF;

        SELECT site_id INTO v_site_id FROM app_users WHERE user_id = p_user_id;
        IF v_site_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'Your account has no site. Ask the admin to set one.');
        END IF;

        INSERT INTO beef_batches (batch_code, site_id, supplier_name, cut_type, weight_kg, created_by)
        VALUES (UPPER(p_batch_code), v_site_id, p_supplier, p_cut_type, p_weight_kg, p_user_id);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Batch ' || UPPER(p_batch_code) || ' registered (' || p_cut_type || ', ' ||
                             p_weight_kg || ' kg).');
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20014, 'Batch code ' || p_batch_code || ' is already used.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END register_batch;


    PROCEDURE start_monitoring (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_device_id IN NUMBER) IS
        v_batch_code   VARCHAR2(20);
        v_batch_site   NUMBER;
        v_serial       VARCHAR2(30);
        v_device_site  NUMBER;
        v_device_state VARCHAR2(10);
        v_busy_with    VARCHAR2(20);
    BEGIN
        pkg_security.check_access(p_user_id, 'START_MONITORING');
        pkg_security.check_site_scope(p_user_id, p_batch_id);
        pkg_security.check_batch_open(p_batch_id);

        SELECT batch_code, site_id INTO v_batch_code, v_batch_site FROM beef_batches WHERE batch_id = p_batch_id;
        BEGIN
            SELECT serial_no, site_id, status INTO v_serial, v_device_site, v_device_state
            FROM   sensor_devices WHERE device_id = p_device_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20040, 'Device ' || p_device_id || ' does not exist.');
        END;

        IF v_device_state <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20011, 'Device ' || v_serial || ' is ' || v_device_state || ' (rule R5).');
        END IF;
        IF v_device_site <> v_batch_site THEN
            RAISE_APPLICATION_ERROR(-20014, 'Device ' || v_serial || ' is at another site than batch ' || v_batch_code || '.');
        END IF;

        BEGIN
            SELECT d.serial_no INTO v_busy_with
            FROM   monitoring_sessions s JOIN sensor_devices d ON d.device_id = s.device_id
            WHERE  s.batch_id = p_batch_id AND s.status = 'OPEN';
            RAISE_APPLICATION_ERROR(-20013, 'Batch ' || v_batch_code || ' is already monitored by device ' ||
                                    v_busy_with || ' (rule R9).');
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;

        BEGIN
            SELECT b.batch_code INTO v_busy_with
            FROM   monitoring_sessions s JOIN beef_batches b ON b.batch_id = s.batch_id
            WHERE  s.device_id = p_device_id AND s.status = 'OPEN';
            RAISE_APPLICATION_ERROR(-20013, 'Device ' || v_serial || ' is already monitoring batch ' ||
                                    v_busy_with || ' (rule R9).');
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;

        INSERT INTO monitoring_sessions (batch_id, device_id) VALUES (p_batch_id, p_device_id);
        UPDATE beef_batches SET status = 'MONITORING' WHERE batch_id = p_batch_id AND status = 'REGISTERED';
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Device ' || v_serial || ' is now monitoring batch ' || v_batch_code || '.');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END start_monitoring;


    PROCEDURE end_monitoring (p_user_id IN NUMBER, p_batch_id IN NUMBER) IS
        v_session_id NUMBER;
        v_batch_code VARCHAR2(20);
    BEGIN
        pkg_security.check_access(p_user_id, 'END_MONITORING');
        pkg_security.check_site_scope(p_user_id, p_batch_id);

        SELECT batch_code INTO v_batch_code FROM beef_batches WHERE batch_id = p_batch_id;
        BEGIN
            SELECT session_id INTO v_session_id
            FROM   monitoring_sessions WHERE batch_id = p_batch_id AND status = 'OPEN';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20014, 'Batch ' || v_batch_code || ' has no open monitoring session.');
        END;

        UPDATE monitoring_sessions SET status = 'CLOSED', ended_at = SYSDATE WHERE session_id = v_session_id;
        UPDATE beef_batches SET status = 'REGISTERED' WHERE batch_id = p_batch_id AND status = 'MONITORING';
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Monitoring of batch ' || v_batch_code || ' stopped (session ' || v_session_id || ').');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END end_monitoring;


    PROCEDURE record_sale (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_weight_kg IN NUMBER) IS
        v_batch_code VARCHAR2(20);
        v_class_id   NUMBER;
        v_tvc        NUMBER;
        v_status     VARCHAR2(12);
        v_weight     NUMBER;
        v_approvals  NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'SELL_BATCH');
        pkg_security.check_site_scope(p_user_id, p_batch_id);
        pkg_security.check_batch_open(p_batch_id);

        SELECT batch_code, current_class_id, last_tvc_est, status, weight_kg
        INTO   v_batch_code, v_class_id, v_tvc, v_status, v_weight
        FROM   beef_batches
        WHERE  batch_id = p_batch_id;

        IF v_class_id = 4 THEN
            RAISE_APPLICATION_ERROR(-20020, 'Batch ' || v_batch_code || ' is SPOILED (TVC ' ||
                                    TO_CHAR(v_tvc, 'FM990.00') || '). It cannot be sold (rule R7).');
        END IF;

        IF v_class_id = 3 THEN
            SELECT COUNT(*) INTO v_approvals
            FROM   batch_decisions
            WHERE  batch_id = p_batch_id
            AND    decision_type = 'APPROVE_SALE'
            AND    valid_until >= SYSDATE;

            IF v_approvals = 0 THEN
                RAISE_APPLICATION_ERROR(-20021, 'Batch ' || v_batch_code ||
                    ' is ACCEPTABLE. An inspector must approve the sale first (rule R8).');
            END IF;
        END IF;

        IF v_class_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'Batch ' || v_batch_code || ' has no reading yet. Its freshness is unknown.');
        END IF;
        IF v_status = 'QUARANTINED' THEN
            RAISE_APPLICATION_ERROR(-20014, 'Batch ' || v_batch_code || ' is QUARANTINED. An inspector must release it first.');
        END IF;
        IF p_weight_kg IS NULL OR p_weight_kg <= 0 OR p_weight_kg > v_weight THEN
            RAISE_APPLICATION_ERROR(-20014, 'Sale weight must be more than 0 and at most ' || v_weight || ' kg.');
        END IF;

        INSERT INTO batch_decisions (batch_id, decision_type, decided_by, weight_kg, class_at_decision)
        VALUES (p_batch_id, 'SELL', p_user_id, p_weight_kg, v_class_id);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Batch ' || v_batch_code || ' sold (' || p_weight_kg || ' kg).');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END record_sale;


    PROCEDURE acknowledge_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER) IS
        v_batch_id NUMBER;
        v_status   VARCHAR2(12);
        v_type     VARCHAR2(20);
    BEGIN
        pkg_security.check_access(p_user_id, 'ACK_ALERT');

        SELECT batch_id, status, alert_type INTO v_batch_id, v_status, v_type
        FROM   spoilage_alerts WHERE alert_id = p_alert_id;
        pkg_security.check_site_scope(p_user_id, v_batch_id);

        IF v_status <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(-20031, 'Alert ' || p_alert_id || ' is already ' || v_status || '.');
        END IF;

        UPDATE spoilage_alerts
        SET    status = 'ACKNOWLEDGED', ack_by = p_user_id, ack_at = SYSDATE
        WHERE  alert_id = p_alert_id;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' (' || v_type || ') acknowledged.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Alert ' || p_alert_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END acknowledge_alert;

END pkg_butcher;
/
