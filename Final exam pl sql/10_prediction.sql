-- =============================================================
-- Clean Water Access Tracker
-- File   : 10_prediction.sql
-- Purpose: Predict the % of Rwandans with basic drinking water
--          for 2025-2030 and warn users.
-- Data   : World Bank SH.H2O.BASW.ZS, Rwanda, 2000-2024 (25 years)
-- Methods:
--   LINEAR_TREND : best straight line through the years (REGR_SLOPE)
--   MOVING_AVG   : last value + average yearly increase of the last 3 years
-- Test   : both methods learn from 2000-2019 and are tested on
--          2020-2024. The smaller error (MAE) wins.
-- Use    : the winning prediction creates a PREDICTION alert for
--          every flagged district.
-- Run    : SET SERVEROUTPUT ON
--          EXEC pkg_predict.run_prediction(3);
-- =============================================================

DELETE FROM water_access_trend;

INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2000, 47.57);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2001, 48.37);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2002, 49.19);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2003, 49.76);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2004, 50.29);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2005, 50.82);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2006, 51.36);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2007, 51.90);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2008, 52.43);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2009, 52.97);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2010, 53.51);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2011, 54.04);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2012, 54.58);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2013, 55.12);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2014, 55.67);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2015, 56.22);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2016, 56.77);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2017, 57.33);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2018, 57.90);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2019, 58.47);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2020, 59.05);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2021, 59.64);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2022, 60.23);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2023, 60.83);
INSERT INTO water_access_trend (trend_year, pct_basic) VALUES (2024, 61.39);
COMMIT;

CREATE OR REPLACE PACKAGE pkg_predict AS
  c_train_end   CONSTANT NUMBER := 2019;
  c_test_end    CONSTANT NUMBER := 2024;
  c_target_pct  CONSTANT NUMBER := 100;
  c_target_year CONSTANT NUMBER := 2030;

  FUNCTION moving_avg_change(p_last_year NUMBER) RETURN NUMBER;
  PROCEDURE run_prediction(p_user_id NUMBER);
END pkg_predict;
/

CREATE OR REPLACE PACKAGE BODY pkg_predict AS

  FUNCTION moving_avg_change(p_last_year NUMBER) RETURN NUMBER IS
    v_now    NUMBER;
    v_before NUMBER;
  BEGIN
    SELECT pct_basic INTO v_now    FROM water_access_trend WHERE trend_year = p_last_year;
    SELECT pct_basic INTO v_before FROM water_access_trend WHERE trend_year = p_last_year - 3;
    RETURN (v_now - v_before) / 3;
  END moving_avg_change;

  PROCEDURE run_prediction(p_user_id NUMBER) IS
    v_slope      NUMBER;
    v_intercept  NUMBER;
    v_last       NUMBER;
    v_change     NUMBER;
    v_mae_lin    NUMBER;
    v_mae_ma     NUMBER;
    v_best       VARCHAR2(20);
    v_best_mae   NUMBER;
    v_pred_2030  NUMBER;

    CURSOR c_flagged IS
      SELECT district_id, district_name, unsafe_water_pct
      FROM districts
      WHERE is_flagged = 'Y';
  BEGIN
    pkg_access.check_access(p_user_id, 'RUN_PREDICTION');

    SELECT REGR_SLOPE(pct_basic, trend_year), REGR_INTERCEPT(pct_basic, trend_year)
    INTO v_slope, v_intercept
    FROM water_access_trend
    WHERE trend_year <= c_train_end;

    SELECT AVG(ABS(pct_basic - (v_intercept + v_slope * trend_year)))
    INTO v_mae_lin
    FROM water_access_trend
    WHERE trend_year > c_train_end AND trend_year <= c_test_end;

    SELECT pct_basic INTO v_last FROM water_access_trend WHERE trend_year = c_train_end;
    v_change := moving_avg_change(c_train_end);

    SELECT AVG(ABS(pct_basic - (v_last + v_change * (trend_year - c_train_end))))
    INTO v_mae_ma
    FROM water_access_trend
    WHERE trend_year > c_train_end AND trend_year <= c_test_end;

    IF v_mae_ma < v_mae_lin THEN
      v_best := 'MOVING_AVG';
      v_best_mae := v_mae_ma;
    ELSE
      v_best := 'LINEAR_TREND';
      v_best_mae := v_mae_lin;
    END IF;

    SELECT REGR_SLOPE(pct_basic, trend_year), REGR_INTERCEPT(pct_basic, trend_year)
    INTO v_slope, v_intercept
    FROM water_access_trend;

    SELECT pct_basic INTO v_last FROM water_access_trend WHERE trend_year = c_test_end;
    v_change := moving_avg_change(c_test_end);

    DELETE FROM predictions;

    FOR y IN c_test_end + 1 .. c_target_year LOOP
      INSERT INTO predictions (target_year, method, predicted_pct, mae)
      VALUES (y, 'LINEAR_TREND', ROUND(v_intercept + v_slope * y, 2), ROUND(v_mae_lin, 3));

      INSERT INTO predictions (target_year, method, predicted_pct, mae)
      VALUES (y, 'MOVING_AVG', ROUND(v_last + v_change * (y - c_test_end), 2), ROUND(v_mae_ma, 3));
    END LOOP;

    SELECT predicted_pct INTO v_pred_2030
    FROM predictions
    WHERE target_year = c_target_year AND method = v_best;

    DELETE FROM district_alerts WHERE alert_type = 'PREDICTION';

    IF v_pred_2030 < c_target_pct THEN
      FOR d IN c_flagged LOOP
        INSERT INTO district_alerts (district_id, alert_type, message)
        VALUES (d.district_id, 'PREDICTION',
                'At the current pace Rwanda reaches only ' || v_pred_2030 ||
                '% basic water by ' || c_target_year || ' (target ' || c_target_pct || '%). ' ||
                d.district_name || ' (' || d.unsafe_water_pct || '% unsafe) needs action first.');
      END LOOP;
    END IF;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('========== PREDICTION: % with basic drinking water ==========');
    DBMS_OUTPUT.PUT_LINE('Tested on ' || (c_train_end + 1) || '-' || c_test_end || ' (5 years)');
    DBMS_OUTPUT.PUT_LINE('LINEAR_TREND  error (MAE): ' || ROUND(v_mae_lin, 3) || ' points');
    DBMS_OUTPUT.PUT_LINE('MOVING_AVG    error (MAE): ' || ROUND(v_mae_ma, 3) || ' points');
    DBMS_OUTPUT.PUT_LINE('Best method : ' || v_best || ' (smaller error)');
    DBMS_OUTPUT.PUT_LINE('--- Forecast (' || v_best || ') ---');
    FOR p IN (SELECT target_year, predicted_pct FROM predictions
              WHERE method = v_best ORDER BY target_year) LOOP
      DBMS_OUTPUT.PUT_LINE(p.target_year || ' : ' || p.predicted_pct || '%');
    END LOOP;
    IF v_pred_2030 < c_target_pct THEN
      DBMS_OUTPUT.PUT_LINE('WARNING: target of ' || c_target_pct || '% by ' || c_target_year ||
                           ' will be missed. Alerts created for flagged districts.');
    END IF;
  END run_prediction;

END pkg_predict;
/

CREATE OR REPLACE VIEW v_ai_predictions AS
SELECT target_year, method, predicted_pct, mae
FROM predictions;

SELECT COUNT(*) FROM water_access_trend;

SET SERVEROUTPUT ON
EXEC pkg_predict.run_prediction(3);