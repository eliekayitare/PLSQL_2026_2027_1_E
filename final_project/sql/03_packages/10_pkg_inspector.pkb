CREATE OR REPLACE PACKAGE BODY pkg_inspector AS

    PROCEDURE approve_sale (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL) IS
        v_batch_code  VARCHAR2(20);
        v_class_id    NUMBER;
        v_valid_until DATE;
    BEGIN
        pkg_security.check_access(p_user_id, 'APPROVE_SALE');
        pkg_security.check_batch_open(p_batch_id);

        SELECT batch_code, current_class_id INTO v_batch_code, v_class_id
        FROM   beef_batches WHERE batch_id = p_batch_id;

        IF v_class_id = 4 THEN
            RAISE_APPLICATION_ERROR(-20020, 'Batch ' || v_batch_code || ' is SPOILED. It cannot be approved for sale (rule R7).');
        END IF;

        IF v_class_id IS NULL OR v_class_id <> 3 THEN
            RAISE_APPLICATION_ERROR(-20014, 'Batch ' || v_batch_code || ' is not ACCEPTABLE, so it needs no approval (rule R8).');
        END IF;

        v_valid_until := SYSDATE + pkg_rules.c_approval_valid_min / 1440;
        INSERT INTO batch_decisions (batch_id, decision_type, decided_by, reason, class_at_decision, valid_until)
        VALUES (p_batch_id, 'APPROVE_SALE', p_user_id, p_reason, v_class_id, v_valid_until);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Sale of batch ' || v_batch_code || ' approved until ' ||
                             TO_CHAR(v_valid_until, 'DD-MON-YYYY HH24:MI') || ' (rule R8).');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Batch ' || p_batch_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END approve_sale;


    PROCEDURE quarantine_batch (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2) IS
        v_batch_code VARCHAR2(20);
        v_status     VARCHAR2(12);
        v_class_id   NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'QUARANTINE_BATCH');
        pkg_security.check_batch_open(p_batch_id);

        IF TRIM(p_reason) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'A reason is required to quarantine a batch.');
        END IF;

        SELECT batch_code, status, current_class_id INTO v_batch_code, v_status, v_class_id
        FROM   beef_batches WHERE batch_id = p_batch_id;
        IF v_status = 'QUARANTINED' THEN
            RAISE_APPLICATION_ERROR(-20014, 'Batch ' || v_batch_code || ' is already QUARANTINED.');
        END IF;

        INSERT INTO batch_decisions (batch_id, decision_type, decided_by, reason, class_at_decision)
        VALUES (p_batch_id, 'QUARANTINE', p_user_id, p_reason, v_class_id);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Batch ' || v_batch_code || ' QUARANTINED.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Batch ' || p_batch_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END quarantine_batch;


    PROCEDURE release_batch (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2) IS
        v_batch_code VARCHAR2(20);
        v_status     VARCHAR2(12);
        v_class_id   NUMBER;
        v_tvc        NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'RELEASE_BATCH');
        pkg_security.check_batch_open(p_batch_id);

        SELECT batch_code, status, current_class_id, last_tvc_est
        INTO   v_batch_code, v_status, v_class_id, v_tvc
        FROM   beef_batches WHERE batch_id = p_batch_id;

        IF v_class_id = 4 THEN
            RAISE_APPLICATION_ERROR(-20020, 'Batch ' || v_batch_code || ' is SPOILED (TVC ' ||
                                    TO_CHAR(v_tvc, 'FM990.00') || '). It cannot be released (rule R7).');
        END IF;

        IF v_status <> 'QUARANTINED' THEN
            RAISE_APPLICATION_ERROR(-20014, 'Batch ' || v_batch_code || ' is not QUARANTINED.');
        END IF;
        IF TRIM(p_reason) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'A reason is required to release a batch.');
        END IF;

        INSERT INTO batch_decisions (batch_id, decision_type, decided_by, reason, class_at_decision)
        VALUES (p_batch_id, 'RELEASE', p_user_id, p_reason, v_class_id);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Batch ' || v_batch_code || ' released.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Batch ' || p_batch_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END release_batch;


    PROCEDURE dispose_batch (p_user_id IN NUMBER, p_batch_id IN NUMBER, p_reason IN VARCHAR2) IS
        v_batch_code VARCHAR2(20);
        v_weight     NUMBER;
        v_class_id   NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'DISPOSE_BATCH');
        pkg_security.check_batch_open(p_batch_id);

        IF p_reason IS NULL OR LENGTH(TRIM(p_reason)) < pkg_rules.c_min_reason_len THEN
            RAISE_APPLICATION_ERROR(-20030, 'A reason of at least ' || pkg_rules.c_min_reason_len ||
                                    ' characters is required (rule R10).');
        END IF;

        SELECT batch_code, weight_kg, current_class_id
        INTO   v_batch_code, v_weight, v_class_id
        FROM   beef_batches
        WHERE  batch_id = p_batch_id;

        INSERT INTO batch_decisions (batch_id, decision_type, decided_by, reason, weight_kg, class_at_decision)
        VALUES (p_batch_id, 'DISPOSE', p_user_id, p_reason, v_weight, v_class_id);

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Batch ' || v_batch_code || ' DISPOSED (' || v_weight || ' kg).');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Batch ' || p_batch_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END dispose_batch;


    PROCEDURE close_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER, p_note IN VARCHAR2) IS
        v_status   VARCHAR2(12);
        v_severity VARCHAR2(10);
    BEGIN
        pkg_security.check_access(p_user_id, 'CLOSE_ALERT');

        SELECT status, severity INTO v_status, v_severity FROM spoilage_alerts WHERE alert_id = p_alert_id;
        IF v_status = 'CLOSED' THEN
            RAISE_APPLICATION_ERROR(-20031, 'Alert ' || p_alert_id || ' is already CLOSED.');
        END IF;

        IF v_severity = 'CRITICAL' AND (p_note IS NULL OR LENGTH(TRIM(p_note)) < pkg_rules.c_min_reason_len) THEN
            RAISE_APPLICATION_ERROR(-20030, 'Closing a CRITICAL alert needs a note of at least ' ||
                                    pkg_rules.c_min_reason_len || ' characters (rule R10).');
        END IF;

        UPDATE spoilage_alerts
        SET    status = 'CLOSED', closed_by = p_user_id, closed_at = SYSDATE, close_note = p_note
        WHERE  alert_id = p_alert_id;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' closed.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Alert ' || p_alert_id || ' does not exist.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END close_alert;

END pkg_inspector;
/
