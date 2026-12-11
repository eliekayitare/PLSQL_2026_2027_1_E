CREATE OR REPLACE PACKAGE BODY pkg_report AS

    PROCEDURE q1 (p_user_id IN NUMBER) IS
        CURSOR c_q1 IS SELECT * FROM v_q1_class_timeline ORDER BY class_id;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Q1 Minutes in each freshness class (view v_q1_class_timeline)');
        FOR v_row IN c_q1 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.class_name, 11) || ' minutes ' || v_row.first_minute || '-' ||
                                 v_row.last_minute || ' = ' || v_row.minutes_in_class || ' min (' ||
                                 v_row.hours_in_class || ' h), average TVC ' || v_row.avg_tvc);
        END LOOP;
    END q1;


    PROCEDURE q2 (p_user_id IN NUMBER) IS
        CURSOR c_q2 IS SELECT * FROM v_q2_sensor_correlation ORDER BY ABS(corr_with_tvc) DESC;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Q2 Correlation of each sensor with TVC (view v_q2_sensor_correlation)');
        FOR v_row IN c_q2 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.sensor_code, 6) || ' corr ' ||
                                 TO_CHAR(v_row.corr_with_tvc, 'FM990.000') || '   zero readings ' ||
                                 TO_CHAR(v_row.zero_reading_pct, 'FM990.0') || '%   ' || v_row.target_gases);
        END LOOP;
    END q2;


    PROCEDURE q3 (p_user_id IN NUMBER) IS
        CURSOR c_q3 IS SELECT * FROM v_q3_class_signature ORDER BY sensor_code, class_id;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Q3 Average sensor value per class, raw ADC (view v_q3_class_signature)');
        FOR v_row IN c_q3 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.sensor_code, 6) || RPAD(v_row.class_name, 11) ||
                                 ' avg ' || v_row.avg_value || ' (min ' || v_row.min_value ||
                                 ', max ' || v_row.max_value || ')');
        END LOOP;
    END q3;


    PROCEDURE q4 (p_user_id IN NUMBER) IS
        CURSOR c_q4 IS SELECT * FROM v_q4_climate_by_class ORDER BY class_id;
        v_row c_q4%ROWTYPE;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Q4 Climate in each class (view v_q4_climate_by_class)');
        OPEN c_q4;
        LOOP
            FETCH c_q4 INTO v_row;
            EXIT WHEN c_q4%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.class_name, 11) || ' temperature ' || v_row.avg_temperature_c ||
                                 ' C, humidity ' || v_row.avg_humidity_pct || '%');
        END LOOP;
        CLOSE c_q4;
        DBMS_OUTPUT.PUT_LINE('  Correlation with TVC: humidity ' || TO_CHAR(v_row.humidity_corr_with_tvc, 'FM990.000') ||
                             ', temperature ' || TO_CHAR(v_row.temperature_corr_with_tvc, 'FM990.000'));
    END q4;


    PROCEDURE q5 (p_user_id IN NUMBER) IS
        CURSOR c_q5 IS SELECT * FROM v_q5_batches_at_risk ORDER BY NVL(minutes_to_spoil, 99999), batch_code;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Q5 Batches at risk (view v_q5_batches_at_risk)');
        FOR v_row IN c_q5 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.batch_code, 8) || RPAD(v_row.site_code, 8) ||
                                 RPAD(v_row.status, 12) || RPAD(NVL(v_row.class_name, '-'), 11) ||
                                 ' TVC ' || NVL(TO_CHAR(v_row.last_tvc_est, 'FM990.00'), '-') ||
                                 '  sell within ' || NVL(TO_CHAR(v_row.minutes_to_spoil) || ' min', '- (not rising)'));
        END LOOP;
    END q5;


    PROCEDURE q6 (p_user_id IN NUMBER) IS
        CURSOR c_q6 IS SELECT * FROM v_q6_alert_summary ORDER BY alert_type, severity;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Q6 Alerts (view v_q6_alert_summary)');
        FOR v_row IN c_q6 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.alert_type, 16) || RPAD(v_row.severity, 9) ||
                                 ' total ' || v_row.total_alerts || ', open ' || v_row.still_open ||
                                 ', acknowledged ' || v_row.acknowledged ||
                                 ', avg minutes to ack ' || NVL(TO_CHAR(v_row.avg_minutes_to_ack), '-'));
        END LOOP;
    END q6;


    PROCEDURE q7 (p_user_id IN NUMBER) IS
        CURSOR c_q7 IS SELECT * FROM v_q7_data_quality;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Q7 Data quality of the last real load (view v_q7_data_quality)');
        FOR v_row IN c_q7 LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.category, 15) || RPAD(v_row.item, 18) ||
                                 TO_CHAR(v_row.row_count, 'FM999,999'));
        END LOOP;
    END q7;


    PROCEDURE findings (p_user_id IN NUMBER) IS
        v_good_from   NUMBER;   v_acc_from   NUMBER;   v_spoil_from NUMBER;
        v_acc_minutes NUMBER;   v_avg_temp   NUMBER;
        v_best        VARCHAR2(10);  v_best_corr  NUMBER;
        v_worst       VARCHAR2(10);  v_worst_corr NUMBER;
        v_hum_exc     NUMBER;   v_hum_spoil  NUMBER;   v_hum_corr   NUMBER;
        v_read        NUMBER;   v_dups       NUMBER;   v_mq135_zero NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        SELECT first_minute INTO v_good_from  FROM v_q1_class_timeline WHERE class_id = 2;
        SELECT first_minute, minutes_in_class INTO v_acc_from, v_acc_minutes FROM v_q1_class_timeline WHERE class_id = 3;
        SELECT first_minute INTO v_spoil_from FROM v_q1_class_timeline WHERE class_id = 4;
        SELECT ROUND(AVG(temperature_c), 1) INTO v_avg_temp FROM v_minute_avg;

        SELECT sensor_code, corr_with_tvc INTO v_best, v_best_corr
        FROM  (SELECT sensor_code, corr_with_tvc FROM v_q2_sensor_correlation ORDER BY corr_with_tvc DESC)
        WHERE  ROWNUM = 1;
        SELECT sensor_code, corr_with_tvc INTO v_worst, v_worst_corr
        FROM  (SELECT sensor_code, corr_with_tvc FROM v_q2_sensor_correlation ORDER BY corr_with_tvc)
        WHERE  ROWNUM = 1;

        SELECT avg_humidity_pct, humidity_corr_with_tvc INTO v_hum_exc, v_hum_corr
        FROM   v_q4_climate_by_class WHERE class_id = 1;
        SELECT avg_humidity_pct INTO v_hum_spoil FROM v_q4_climate_by_class WHERE class_id = 4;

        SELECT row_count INTO v_read FROM v_q7_data_quality WHERE item = 'ROWS_IN_FILE';
        SELECT NVL(SUM(row_count), 0) INTO v_dups FROM v_q7_data_quality WHERE item = 'DUPLICATE_ROW';
        SELECT zero_reading_pct INTO v_mq135_zero FROM v_q2_sensor_correlation WHERE sensor_code = 'MQ135';

        DBMS_OUTPUT.PUT_LINE('Finding 1 (Q1, v_q1_class_timeline): at about ' || v_avg_temp ||
            ' C with no cold chain the beef became GOOD at minute ' || v_good_from || ', ACCEPTABLE at minute ' ||
            v_acc_from || ' and SPOILED at minute ' || v_spoil_from || ' (about ' || ROUND(v_spoil_from / 60, 1) ||
            ' hours). It was ACCEPTABLE for only ' || v_acc_minutes || ' minutes.');
        DBMS_OUTPUT.PUT_LINE('Finding 2 (Q2, v_q2_sensor_correlation): ' || v_best || ' has the strongest correlation with TVC (' ||
            TO_CHAR(v_best_corr, 'FM990.000') || '); the weakest is ' || v_worst || ' (' ||
            TO_CHAR(v_worst_corr, 'FM990.000') || ').');
        DBMS_OUTPUT.PUT_LINE('Finding 3 (Q4, v_q4_climate_by_class): humidity was ' || v_hum_exc || '% while EXCELLENT and ' ||
            v_hum_spoil || '% when SPOILED; its correlation with TVC is only ' || TO_CHAR(v_hum_corr, 'FM990.000') ||
            '. Humidity alone cannot tell fresh from spoiled beef.');
        DBMS_OUTPUT.PUT_LINE('Finding 4 (Q7, v_q7_data_quality): ' || TO_CHAR(v_dups, 'FM999,999') || ' of ' ||
            TO_CHAR(v_read, 'FM999,999') || ' rows (' || TO_CHAR(100 * v_dups / v_read, 'FM990.0') ||
            '%) were exact duplicates, and MQ135 read 0 in ' || TO_CHAR(v_mq135_zero, 'FM990.0') ||
            '% of the kept readings.');
        DBMS_OUTPUT.PUT_LINE('Limit: one beef sample in one run. The findings describe that run, not all beef.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'No loaded data yet. Run pkg_load.run_load first.');
    END findings;


    PROCEDURE models (p_user_id IN NUMBER) IS
        CURSOR c_models IS
            SELECT * FROM prediction_models
            WHERE  trained_at = (SELECT MAX(trained_at) FROM prediction_models)
            ORDER  BY mae;
        v_row c_models%ROWTYPE;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        DBMS_OUTPUT.PUT_LINE('Prediction methods (table PREDICTION_MODELS); lower MAE wins');
        OPEN c_models;
        LOOP
            FETCH c_models INTO v_row;
            EXIT WHEN c_models%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_row.method_code, 18) || 'TVC = ' ||
                                 TO_CHAR(v_row.intercept, 'FM990.0000') || ' + ' || TO_CHAR(v_row.slope, 'FM0.000000') ||
                                 ' x ' || RPAD(v_row.feature_name, 10) || ' MAE ' || TO_CHAR(v_row.mae, 'FM0.000') ||
                                 '  RMSE ' || TO_CHAR(v_row.rmse, 'FM0.000') || '  class accuracy ' ||
                                 TO_CHAR(v_row.class_accuracy_pct, 'FM990.0') || '%  active ' || v_row.is_active);
        END LOOP;
        CLOSE c_models;
        DBMS_OUTPUT.PUT_LINE('  Trained on minutes 1-' || v_row.train_to_min || ', tested on ' ||
                             v_row.test_minutes || ' minutes from minute ' || v_row.test_from_min || '.');
    END models;


    PROCEDURE help IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('ColdWatch in SQL Developer (users: 1 salim_admin, 2 salim_inspector, 3 salim_inspector2,');
        DBMS_OUTPUT.PUT_LINE('  4 salim_butcher, 5 salim_butcher2, 6 salim_technician). Examples:');
        DBMS_OUTPUT.PUT_LINE('  EXEC pkg_report.q1(1);  ... pkg_report.q7(1);  EXEC pkg_report.findings(1);');
        DBMS_OUTPUT.PUT_LINE('  EXEC pkg_butcher.record_sale(4, pkg_lookup.batch_id_of(''B-0001''), 4.5);');
        DBMS_OUTPUT.PUT_LINE('  EXEC pkg_inspector.approve_sale(2, pkg_lookup.batch_id_of(''B-0002''), ''Checked'');');
        DBMS_OUTPUT.PUT_LINE('  EXEC pkg_technician.submit_reading(6, pkg_lookup.open_session_of(''B-0001''),');
        DBMS_OUTPUT.PUT_LINE('       pkg_lookup.next_minute(''B-0001''), 24, 78, 580, 300, 20, 1400, 21, 200, 600, 40);');
        DBMS_OUTPUT.PUT_LINE('  EXEC pkg_assistant.ask(4, ''Which batches will spoil soon?'');');
    END help;

END pkg_report;
/
