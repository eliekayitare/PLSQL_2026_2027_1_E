SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET FEEDBACK OFF
SET LINESIZE 200

BEGIN
    DELETE FROM tvc_predictions WHERE batch_id IN (SELECT batch_id FROM beef_batches WHERE is_reference = 'N');
    DELETE FROM spoilage_alerts WHERE batch_id IN (SELECT batch_id FROM beef_batches WHERE is_reference = 'N');
    DELETE FROM batch_decisions WHERE batch_id IN (SELECT batch_id FROM beef_batches WHERE is_reference = 'N');
    DELETE FROM sensor_readings
    WHERE  session_id IN (SELECT s.session_id FROM monitoring_sessions s
                          JOIN beef_batches b ON b.batch_id = s.batch_id
                          WHERE b.is_reference = 'N');
    DELETE FROM monitoring_sessions WHERE batch_id IN (SELECT batch_id FROM beef_batches WHERE is_reference = 'N');
    DELETE FROM beef_batches WHERE is_reference = 'N';

    UPDATE app_users      SET status = 'ACTIVE' WHERE status <> 'ACTIVE';
    UPDATE sensor_devices SET status = 'ACTIVE' WHERE status <> 'ACTIVE';
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Old sample batches removed.');
END;
/

EXEC pkg_butcher.register_batch(4, 'B-0001', 'Sirloin', 4.5, 'Nyagatare Farm');
EXEC pkg_butcher.register_batch(4, 'B-0002', 'Brisket', 6,   'Bugesera Ranch');
EXEC pkg_butcher.register_batch(4, 'B-0003', 'Minced',  3,   'Bugesera Ranch');
EXEC pkg_butcher.register_batch(5, 'B-0004', 'Fillet',  2,   'Rwamagana Farm');
EXEC pkg_butcher.register_batch(4, 'B-0005', 'Ribs',    5,   'Nyagatare Farm');

EXEC pkg_butcher.start_monitoring(4, pkg_lookup.batch_id_of('B-0001'), pkg_lookup.device_id_of('ENOSE-01'));
EXEC pkg_butcher.start_monitoring(4, pkg_lookup.batch_id_of('B-0002'), pkg_lookup.device_id_of('ENOSE-02'));
EXEC pkg_butcher.start_monitoring(4, pkg_lookup.batch_id_of('B-0003'), pkg_lookup.device_id_of('ENOSE-03'));
EXEC pkg_butcher.start_monitoring(5, pkg_lookup.batch_id_of('B-0004'), pkg_lookup.device_id_of('ENOSE-04'));
EXEC pkg_butcher.start_monitoring(4, pkg_lookup.batch_id_of('B-0005'), pkg_lookup.device_id_of('ENOSE-06'));

EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), 1, 24, 78, 580, 300, 20, 1400,  18, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), 2, 24, 78, 580, 300, 20, 1400,  19, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0001'), 3, 24, 78, 580, 300, 20, 1400,  20, 200, 600, 40);

EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0002'), 1, 24, 78, 580, 300, 20, 1400, 110, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0002'), 2, 24, 78, 580, 300, 20, 1400, 120, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0002'), 3, 24, 78, 580, 300, 20, 1400, 130, 200, 600, 40);

EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0003'), 1, 24, 78, 580, 300, 20, 1400, 150, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0003'), 2, 24, 78, 580, 300, 20, 1400, 170, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0003'), 3, 24, 78, 580, 300, 20, 1400, 190, 200, 600, 40);

EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0004'), 1, 22, 75, 580, 300, 20, 1400,  25, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0004'), 2, 22, 75, 580, 300, 20, 1400,  26, 200, 600, 40);

EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0005'), 1, 25, 80, 580, 300, 20, 1400, 400, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0005'), 2, 25, 80, 580, 300, 20, 1400, 420, 200, 600, 40);
EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of('B-0005'), 3, 25, 80, 580, 300, 20, 1400, 440, 200, 600, 40);

EXEC pkg_predict.refresh_predictions(1);
EXEC pkg_report.q5(2);

PROMPT Sample batches ready.
