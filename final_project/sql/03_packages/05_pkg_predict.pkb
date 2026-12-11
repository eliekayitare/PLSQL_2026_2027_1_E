CREATE OR REPLACE PACKAGE BODY pkg_predict AS

    FUNCTION class_for_tvc (p_tvc IN NUMBER) RETURN NUMBER IS
        v_class_id NUMBER;
    BEGIN
        IF p_tvc IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT class_id INTO v_class_id
        FROM   freshness_classes
        WHERE  p_tvc >= tvc_min
        AND    p_tvc <  tvc_max;

        RETURN v_class_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            IF p_tvc < 0 THEN
                RETURN 1;
            ELSE
                RETURN 4;
            END IF;
    END class_for_tvc;


    FUNCTION estimate_tvc (p_minute_no IN NUMBER,
                           p_mq2   IN NUMBER, p_mq3   IN NUMBER, p_mq4   IN NUMBER, p_mq5   IN NUMBER,
                           p_mq135 IN NUMBER, p_mq136 IN NUMBER, p_mq137 IN NUMBER, p_mq138 IN NUMBER)
        RETURN NUMBER IS
        v_method    VARCHAR2(20);
        v_feature   VARCHAR2(20);
        v_intercept NUMBER;
        v_slope     NUMBER;
        v_x         NUMBER;
    BEGIN
        SELECT method_code, feature_name, intercept, slope
        INTO   v_method, v_feature, v_intercept, v_slope
        FROM   prediction_models
        WHERE  is_active = 'Y';

        IF v_feature = 'MINUTE_NO' THEN v_x := p_minute_no;
        ELSIF v_feature = 'MQ2'    THEN v_x := p_mq2;
        ELSIF v_feature = 'MQ3'    THEN v_x := p_mq3;
        ELSIF v_feature = 'MQ4'    THEN v_x := p_mq4;
        ELSIF v_feature = 'MQ5'    THEN v_x := p_mq5;
        ELSIF v_feature = 'MQ135'  THEN v_x := p_mq135;
        ELSIF v_feature = 'MQ136'  THEN v_x := p_mq136;
        ELSIF v_feature = 'MQ137'  THEN v_x := p_mq137;
        ELSIF v_feature = 'MQ138'  THEN v_x := p_mq138;
        END IF;

        IF v_x IS NULL OR (v_method = 'SENSOR_REGRESSION' AND v_x = 0) THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(GREATEST(v_intercept + v_slope * v_x, 0), 3);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END estimate_tvc;


    FUNCTION minutes_to_spoil (p_session_id IN NUMBER) RETURN NUMBER IS
        v_first_min NUMBER;
        v_first_tvc NUMBER;
        v_last_min  NUMBER;
        v_last_tvc  NUMBER;
        v_slope     NUMBER;
    BEGIN
        SELECT first_minute_no, first_tvc_est, last_minute_no, last_tvc_est
        INTO   v_first_min, v_first_tvc, v_last_min, v_last_tvc
        FROM   monitoring_sessions
        WHERE  session_id = p_session_id;

        IF v_last_tvc IS NULL THEN
            RETURN NULL;
        ELSIF v_last_tvc >= pkg_rules.c_spoiled_tvc THEN
            RETURN 0;
        END IF;

        IF v_last_min = v_first_min THEN
            RETURN NULL;
        END IF;

        v_slope := (v_last_tvc - v_first_tvc) / (v_last_min - v_first_min);
        IF v_slope <= 0 THEN
            RETURN NULL;
        END IF;

        RETURN ROUND((pkg_rules.c_spoiled_tvc - v_last_tvc) / v_slope);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END minutes_to_spoil;


    PROCEDURE score_method (p_feature     IN  VARCHAR2,
                            p_test_sensor IN  VARCHAR2,
                            p_intercept   IN  NUMBER,
                            p_slope       IN  NUMBER,
                            p_from        IN  NUMBER,
                            o_minutes     OUT NUMBER,
                            o_mae         OUT NUMBER,
                            o_rmse        OUT NUMBER,
                            o_accuracy    OUT NUMBER) IS
        v_hits NUMBER;
    BEGIN
        SELECT COUNT(*), AVG(ABS(predicted - tvc)), SQRT(AVG(POWER(predicted - tvc, 2)))
        INTO   o_minutes, o_mae, o_rmse
        FROM  (SELECT tvc,
                      p_intercept + p_slope * DECODE(p_feature, 'MINUTE_NO', minute_no, sensor_value) AS predicted
               FROM   v_minute_sensor_long
               WHERE  sensor_code = p_test_sensor
               AND    minute_no >= p_from);

        SELECT COUNT(*)
        INTO   v_hits
        FROM  (SELECT tvc,
                      p_intercept + p_slope * DECODE(p_feature, 'MINUTE_NO', minute_no, sensor_value) AS predicted
               FROM   v_minute_sensor_long
               WHERE  sensor_code = p_test_sensor
               AND    minute_no >= p_from)
        WHERE  pkg_predict.class_for_tvc(predicted) = pkg_predict.class_for_tvc(tvc);

        o_accuracy := 100 * v_hits / o_minutes;
    END score_method;


    PROCEDURE save_model (p_user_id IN NUMBER, p_method IN VARCHAR2, p_feature IN VARCHAR2,
                          p_intercept IN NUMBER, p_slope IN NUMBER, p_train_to IN NUMBER,
                          p_test_sensor IN VARCHAR2, o_model_id OUT NUMBER, o_mae OUT NUMBER) IS
        v_minutes  NUMBER;
        v_rmse     NUMBER;
        v_accuracy NUMBER;
    BEGIN
        score_method(p_feature, p_test_sensor, p_intercept, p_slope, p_train_to + 1,
                     v_minutes, o_mae, v_rmse, v_accuracy);

        INSERT INTO prediction_models (method_code, feature_name, slope, intercept, train_to_min, test_from_min,
                                       test_minutes, mae, rmse, class_accuracy_pct, trained_by)
        VALUES (p_method, p_feature, p_slope, p_intercept, p_train_to, p_train_to + 1,
                v_minutes, o_mae, v_rmse, v_accuracy, p_user_id)
        RETURNING model_id INTO o_model_id;

        DBMS_OUTPUT.PUT_LINE(RPAD(p_method, 18) || 'TVC = ' || TO_CHAR(p_intercept, 'FM990.0000') || ' + ' ||
                             TO_CHAR(p_slope, 'FM0.000000') || ' x ' || RPAD(p_feature, 10) ||
                             ' MAE ' || TO_CHAR(o_mae, 'FM0.000') || '  RMSE ' || TO_CHAR(v_rmse, 'FM0.000') ||
                             '  class accuracy ' || TO_CHAR(v_accuracy, 'FM990.0') || '%');
    END save_model;


    PROCEDURE train_and_evaluate (p_user_id IN NUMBER) IS
        v_max_min   NUMBER;
        v_train_to  NUMBER;
        v_sensor    VARCHAR2(10);
        v_intercept NUMBER;
        v_slope     NUMBER;
        v_a_id      NUMBER;
        v_a_mae     NUMBER;
        v_b_id      NUMBER;
        v_b_mae     NUMBER;
        v_winner    VARCHAR2(20);
    BEGIN
        pkg_security.check_access(p_user_id, 'TRAIN_MODEL');

        SELECT MAX(minute_no) INTO v_max_min FROM v_minute_avg;
        IF v_max_min IS NULL THEN
            RAISE_APPLICATION_ERROR(-20060, 'No loaded data to train on. Run pkg_load.run_load first.');
        END IF;
        v_train_to := FLOOR(v_max_min * pkg_rules.c_train_pct / 100);

        SELECT sensor_code INTO v_sensor
        FROM  (SELECT sensor_code
               FROM   v_minute_sensor_long
               WHERE  minute_no <= v_train_to
               GROUP  BY sensor_code
               ORDER  BY ABS(CORR(sensor_value, tvc)) DESC)
        WHERE  ROWNUM = 1;

        UPDATE prediction_models SET is_active = 'N' WHERE is_active = 'Y';
        DBMS_OUTPUT.PUT_LINE('Train on minutes 1-' || v_train_to || ', test on minutes ' ||
                             (v_train_to + 1) || '-' || v_max_min || ' (same test minutes for both).');

        SELECT REGR_INTERCEPT(tvc, minute_no), REGR_SLOPE(tvc, minute_no)
        INTO   v_intercept, v_slope
        FROM   v_minute_avg
        WHERE  minute_no <= v_train_to;
        save_model(p_user_id, 'TIME_TREND', 'MINUTE_NO', v_intercept, v_slope, v_train_to, v_sensor, v_a_id, v_a_mae);

        SELECT REGR_INTERCEPT(tvc, sensor_value), REGR_SLOPE(tvc, sensor_value)
        INTO   v_intercept, v_slope
        FROM   v_minute_sensor_long
        WHERE  sensor_code = v_sensor
        AND    minute_no <= v_train_to;
        save_model(p_user_id, 'SENSOR_REGRESSION', v_sensor, v_intercept, v_slope, v_train_to, v_sensor, v_b_id, v_b_mae);

        IF v_b_mae <= v_a_mae THEN
            UPDATE prediction_models SET is_active = 'Y' WHERE model_id = v_b_id;
            v_winner := 'SENSOR_REGRESSION';
        ELSE
            UPDATE prediction_models SET is_active = 'Y' WHERE model_id = v_a_id;
            v_winner := 'TIME_TREND';
        END IF;

        pkg_security.write_audit('TRAIN', 'PREDICTION_MODELS', v_a_id || ',' || v_b_id, NULL, v_winner,
                                 'Trained on minutes 1-' || v_train_to || ', best sensor ' || v_sensor);
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Active method: ' || v_winner || ' (lower MAE).');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END train_and_evaluate;
    PROCEDURE refresh_predictions (p_user_id IN NUMBER) IS
        CURSOR c_open IS
            SELECT s.batch_id, s.session_id, s.last_tvc_est,
                   pkg_predict.minutes_to_spoil(s.session_id) AS minutes_left,
                   pkg_predict.class_for_tvc(s.last_tvc_est) AS class_id
            FROM   monitoring_sessions s
            JOIN   beef_batches b ON b.batch_id = s.batch_id
            WHERE  s.status = 'OPEN'
            AND    b.is_reference = 'N';
        TYPE t_open_tab IS TABLE OF c_open%ROWTYPE;
        v_rows     t_open_tab;
        v_model_id NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'VIEW_REPORTS');

        SELECT model_id INTO v_model_id FROM prediction_models WHERE is_active = 'Y';

        OPEN c_open;
        FETCH c_open BULK COLLECT INTO v_rows;
        CLOSE c_open;

        FORALL i IN 1 .. v_rows.COUNT
            INSERT INTO tvc_predictions (batch_id, session_id, model_id, tvc_est_now, minutes_to_spoil, predicted_class_id)
            VALUES (v_rows(i).batch_id, v_rows(i).session_id, v_model_id, v_rows(i).last_tvc_est,
                    v_rows(i).minutes_left, v_rows(i).class_id);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Saved ' || v_rows.COUNT || ' predictions for open monitoring sessions.');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'No active prediction model. Run pkg_predict.train_and_evaluate first.');
    END refresh_predictions;

END pkg_predict;
/
