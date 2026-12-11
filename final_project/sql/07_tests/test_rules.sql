SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET FEEDBACK OFF
SET LINESIZE 200

PROMPT ================= RULE TESTS R1-R10 =================

BEGIN
    pkg_admin.set_user_status(1, 3, 'INACTIVE');
    pkg_inspector.dispose_batch(3, pkg_lookup.batch_id_of('B-0005'), 'Spoiled ribs, smell test failed');
    DBMS_OUTPUT.PUT_LINE('FAIL R1  : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_inactive_user THEN DBMS_OUTPUT.PUT_LINE('PASS R1  : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R1  : ' || SQLERRM);
END;
/
EXEC pkg_admin.set_user_status(1, 3, 'ACTIVE');

BEGIN
    pkg_inspector.dispose_batch(4, pkg_lookup.batch_id_of('B-0005'), 'I want to throw it away');
    DBMS_OUTPUT.PUT_LINE('FAIL R2  : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_not_permitted THEN DBMS_OUTPUT.PUT_LINE('PASS R2  : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R2  : ' || SQLERRM);
END;
/

BEGIN
    pkg_butcher.record_sale(4, pkg_lookup.batch_id_of('B-0004'), 1);
    DBMS_OUTPUT.PUT_LINE('FAIL R3  : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_wrong_site THEN DBMS_OUTPUT.PUT_LINE('PASS R3  : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R3  : ' || SQLERRM);
END;
/

BEGIN
    pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), pkg_lookup.next_minute('B-0001'),
                                  24, 140, 580, 300, 20, 1400, 21, 200, 600, 40);
    DBMS_OUTPUT.PUT_LINE('FAIL R4  : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_out_of_range THEN DBMS_OUTPUT.PUT_LINE('PASS R4  : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R4  : ' || SQLERRM);
END;
/

BEGIN
    pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), pkg_lookup.next_minute('B-0001'),
                                  24, 78, 580, 300, 20, 1400, 5000, 200, 600, 40);
    DBMS_OUTPUT.PUT_LINE('FAIL R4b : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_out_of_range THEN DBMS_OUTPUT.PUT_LINE('PASS R4b : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R4b : ' || SQLERRM);
END;
/

DECLARE
    v_session_id NUMBER;
BEGIN
    SELECT session_id INTO v_session_id
    FROM   monitoring_sessions
    WHERE  batch_id = pkg_lookup.batch_id_of('REF-0001');
    pkg_technician.submit_reading(6, v_session_id, 5000, 30, 80, 580, 300, 20, 1400, 21, 200, 600, 40);
    DBMS_OUTPUT.PUT_LINE('FAIL R5a : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_session_closed THEN DBMS_OUTPUT.PUT_LINE('PASS R5a : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R5a : ' || SQLERRM);
END;
/

BEGIN
    pkg_technician.set_device_status(6, pkg_lookup.device_id_of('ENOSE-01'), 'FAULTY');
    pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), pkg_lookup.next_minute('B-0001'),
                                  24, 78, 580, 300, 20, 1400, 21, 200, 600, 40);
    DBMS_OUTPUT.PUT_LINE('FAIL R5b : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_session_closed THEN DBMS_OUTPUT.PUT_LINE('PASS R5b : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R5b : ' || SQLERRM);
END;
/
EXEC pkg_technician.calibrate_device(6, pkg_lookup.device_id_of('ENOSE-01'));

BEGIN
    pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), 2,
                                  24, 78, 580, 300, 20, 1400, 21, 200, 600, 40);
    DBMS_OUTPUT.PUT_LINE('FAIL R5c : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_out_of_sequence THEN DBMS_OUTPUT.PUT_LINE('PASS R5c : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R5c : ' || SQLERRM);
END;
/

DECLARE
    v_flag   VARCHAR2(12);
    v_class  NUMBER;
    v_alerts NUMBER;
BEGIN
    pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), pkg_lookup.next_minute('B-0001'),
                                  24, 78, 580, 300, 20, 1400, 45, 200, 600, 40);
    SELECT quality_flag, class_id INTO v_flag, v_class
    FROM  (SELECT quality_flag, class_id FROM sensor_readings
           WHERE  session_id = pkg_lookup.open_session_of('B-0001')
           ORDER  BY minute_no DESC)
    WHERE  ROWNUM = 1;
    SELECT COUNT(*) INTO v_alerts FROM spoilage_alerts
    WHERE  batch_id = pkg_lookup.batch_id_of('B-0001') AND alert_type = 'SENSOR_FAULT';

    IF v_flag = 'SPIKE' AND v_class IS NULL AND v_alerts = 1 THEN
        DBMS_OUTPUT.PUT_LINE('PASS R6  : reading saved, flag SPIKE, no class, 1 SENSOR_FAULT alert');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL R6  : flag ' || v_flag || ', class ' || v_class || ', alerts ' || v_alerts);
    END IF;
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R6  : ' || SQLERRM);
END;
/

BEGIN
    pkg_butcher.record_sale(4, pkg_lookup.batch_id_of('B-0005'), 5);
    DBMS_OUTPUT.PUT_LINE('FAIL R7a : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_spoiled_sale THEN DBMS_OUTPUT.PUT_LINE('PASS R7a : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R7a : ' || SQLERRM);
END;
/

BEGIN
    INSERT INTO batch_decisions (batch_id, decision_type, decided_by, weight_kg)
    VALUES (pkg_lookup.batch_id_of('B-0005'), 'SELL', 4, 5);
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('FAIL R7b : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_spoiled_sale THEN DBMS_OUTPUT.PUT_LINE('PASS R7b : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R7b : ' || SQLERRM);
END;
/

BEGIN
    pkg_inspector.release_batch(2, pkg_lookup.batch_id_of('B-0005'), 'Looks fine to me');
    DBMS_OUTPUT.PUT_LINE('FAIL R7c : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_spoiled_sale THEN DBMS_OUTPUT.PUT_LINE('PASS R7c : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R7c : ' || SQLERRM);
END;
/

BEGIN
    pkg_butcher.record_sale(4, pkg_lookup.batch_id_of('B-0002'), 6);
    DBMS_OUTPUT.PUT_LINE('FAIL R8a : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_needs_approval THEN DBMS_OUTPUT.PUT_LINE('PASS R8a : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R8a : ' || SQLERRM);
END;
/

DECLARE
    v_status VARCHAR2(12);
BEGIN
    pkg_inspector.approve_sale(2, pkg_lookup.batch_id_of('B-0002'), 'Checked at the counter');
    pkg_butcher.record_sale(4, pkg_lookup.batch_id_of('B-0002'), 6);
    SELECT status INTO v_status FROM beef_batches WHERE batch_code = 'B-0002';
    IF v_status = 'SOLD' THEN
        DBMS_OUTPUT.PUT_LINE('PASS R8b : approved, then sold; batch status SOLD');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL R8b : status ' || v_status);
    END IF;
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R8b : ' || SQLERRM);
END;
/

BEGIN
    pkg_butcher.start_monitoring(4, pkg_lookup.batch_id_of('B-0001'), pkg_lookup.device_id_of('ENOSE-06'));
    DBMS_OUTPUT.PUT_LINE('FAIL R9a : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_device_busy THEN DBMS_OUTPUT.PUT_LINE('PASS R9a : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R9a : ' || SQLERRM);
END;
/

BEGIN
    pkg_butcher.register_batch(4, 'T-0001', 'Test cut', 1, 'Test');
    pkg_butcher.start_monitoring(4, pkg_lookup.batch_id_of('T-0001'), pkg_lookup.device_id_of('ENOSE-01'));
    DBMS_OUTPUT.PUT_LINE('FAIL R9b : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_device_busy THEN DBMS_OUTPUT.PUT_LINE('PASS R9b : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R9b : ' || SQLERRM);
END;
/

BEGIN
    pkg_inspector.dispose_batch(2, pkg_lookup.batch_id_of('B-0005'), 'bad');
    DBMS_OUTPUT.PUT_LINE('FAIL R10a: no error was raised');
EXCEPTION
    WHEN pkg_errors.e_reason_required THEN DBMS_OUTPUT.PUT_LINE('PASS R10a: ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R10a: ' || SQLERRM);
END;
/

DECLARE
    v_alert_id NUMBER;
BEGIN
    SELECT alert_id INTO v_alert_id FROM spoilage_alerts
    WHERE  batch_id = pkg_lookup.batch_id_of('B-0005') AND severity = 'CRITICAL' AND status = 'OPEN';
    pkg_inspector.close_alert(2, v_alert_id, 'ok');
    DBMS_OUTPUT.PUT_LINE('FAIL R10b: no error was raised');
EXCEPTION
    WHEN pkg_errors.e_reason_required THEN DBMS_OUTPUT.PUT_LINE('PASS R10b: ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R10b: ' || SQLERRM);
END;
/

BEGIN
    pkg_butcher.record_sale(4, pkg_lookup.batch_id_of('B-0002'), 1);
    DBMS_OUTPUT.PUT_LINE('FAIL R10c: no error was raised');
EXCEPTION
    WHEN pkg_errors.e_batch_closed THEN DBMS_OUTPUT.PUT_LINE('PASS R10c: ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL R10c: ' || SQLERRM);
END;
/

DECLARE
    v_user_id NUMBER;
    v_role    VARCHAR2(20);
BEGIN
    pkg_security.login('salim_butcher', 'wrong-password', v_user_id, v_role);
    DBMS_OUTPUT.PUT_LINE('FAIL LOGIN: no error was raised');
EXCEPTION
    WHEN pkg_errors.e_bad_login THEN DBMS_OUTPUT.PUT_LINE('PASS LOGIN: ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL LOGIN: ' || SQLERRM);
END;
/
BEGIN
    pkg_butcher.record_sale(4, 999999, 1);
    DBMS_OUTPUT.PUT_LINE('FAIL ID   : no error was raised');
EXCEPTION
    WHEN pkg_errors.e_not_found THEN DBMS_OUTPUT.PUT_LINE('PASS ID   : ' || SQLERRM);
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FAIL ID   : ' || SQLERRM);
END;
/

PROMPT ================= END OF RULE TESTS (run 02_seed/reset_batches.sql now) =================
