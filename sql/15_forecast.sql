-- 15_forecast.sql
-- Prediction: moving average vs linear trend, compared on the same test years.

-- 1. Table that records the error of each method (the comparison)
CREATE TABLE forecast_runs (
  run_id         NUMBER GENERATED ALWAYS AS IDENTITY,
  forecast_year  NUMBER(4)    NOT NULL,
  method         VARCHAR2(30) NOT NULL,
  mae            NUMBER(10,2) NOT NULL,
  chosen         CHAR(1)      DEFAULT 'N' NOT NULL,
  run_at         TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_forecast_runs        PRIMARY KEY (run_id),
  CONSTRAINT ck_forecast_runs_chosen CHECK (chosen IN ('Y', 'N')),
  CONSTRAINT ck_forecast_runs_method CHECK (method IN ('MOVING_AVG', 'LINEAR_TREND'))
);

-- 2. Only an admin may run a forecast
INSERT INTO role_permissions (role_id, action_code)
  SELECT role_id, 'RUN_FORECAST' FROM roles WHERE role_name = 'ADMIN';
COMMIT;

-- 3. Trigger: a forecast below the threshold raises an alert by itself
CREATE OR REPLACE TRIGGER trg_forecast_low_alert
AFTER INSERT ON species_forecasts
FOR EACH ROW
DECLARE
  v_min  NUMBER;
  v_open PLS_INTEGER;
  v_name species.species_name%TYPE;
BEGIN
  SELECT MAX(min_sightings) INTO v_min
    FROM alert_thresholds
   WHERE species_id = :NEW.species_id AND period_type = 'YEAR';

  IF v_min IS NOT NULL AND :NEW.predicted_sightings < v_min THEN
    SELECT COUNT(*) INTO v_open FROM alerts
     WHERE species_id = :NEW.species_id
       AND alert_type = 'LOW_FORECAST' AND status = 'OPEN';
    IF v_open = 0 THEN
      SELECT species_name INTO v_name FROM species WHERE species_id = :NEW.species_id;
      INSERT INTO alerts (species_id, alert_type, message)
      VALUES (:NEW.species_id, 'LOW_FORECAST',
              'Forecast for ' || v_name || ' in ' || :NEW.forecast_year ||
              ' is ' || ROUND(:NEW.predicted_sightings) ||
              ', below the threshold of ' || v_min);
    END IF;
  END IF;
END;
/

-- 4. The forecast package
CREATE OR REPLACE PACKAGE pkg_forecast AS
  c_ma_years    CONSTANT PLS_INTEGER := 3;   -- moving average looks back 3 years
  c_trend_years CONSTANT PLS_INTEGER := 5;   -- linear trend looks back 5 years
  c_test_years  CONSTANT PLS_INTEGER := 2;   -- the last 2 full years are the test

  FUNCTION fn_yearly_count (p_species_id NUMBER, p_year NUMBER) RETURN NUMBER;
  FUNCTION fn_moving_avg   (p_species_id NUMBER, p_year NUMBER) RETURN NUMBER;
  FUNCTION fn_linear_trend (p_species_id NUMBER, p_year NUMBER) RETURN NUMBER;
  FUNCTION fn_threshold_status (p_species_id NUMBER, p_year NUMBER) RETURN VARCHAR2;

  PROCEDURE run_forecast (p_username      VARCHAR2,
                          p_forecast_year NUMBER  DEFAULT 2026,
                          p_commit        BOOLEAN DEFAULT TRUE);
  PROCEDURE print_forecast (p_year NUMBER DEFAULT 2026);
END pkg_forecast;
/

CREATE OR REPLACE PACKAGE BODY pkg_forecast AS

  e_no_history EXCEPTION;

  TYPE t_num_tab IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  -- Cursor with a parameter: the saved forecasts of one year, next to the threshold
  CURSOR c_fc (p_year NUMBER) IS
    SELECT sp.species_name, f.method, f.predicted_sightings, t.min_sightings
      FROM species_forecasts f
      JOIN species sp ON sp.species_id = f.species_id
      LEFT JOIN alert_thresholds t
             ON t.species_id = f.species_id AND t.period_type = 'YEAR'
     WHERE f.forecast_year = p_year
     ORDER BY sp.species_name;

  ------------------------------------------------------------------
  FUNCTION fn_yearly_count (p_species_id NUMBER, p_year NUMBER) RETURN NUMBER IS
    v_start DATE := TO_DATE(p_year || '-01-01', 'YYYY-MM-DD');
    v_n     NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_n
      FROM sightings
     WHERE species_id  = p_species_id
       AND record_type = 'OBSERVATION'
       AND event_date >= v_start
       AND event_date <  ADD_MONTHS(v_start, 12);
    RETURN v_n;
  END fn_yearly_count;

  ------------------------------------------------------------------
  -- Method 1: average of the 3 previous years
  FUNCTION fn_moving_avg (p_species_id NUMBER, p_year NUMBER) RETURN NUMBER IS
    v_sum NUMBER := 0;
  BEGIN
    FOR i IN 1 .. c_ma_years LOOP
      v_sum := v_sum + fn_yearly_count(p_species_id, p_year - i);
    END LOOP;
    RETURN ROUND(v_sum / c_ma_years, 2);
  END fn_moving_avg;

  ------------------------------------------------------------------
  -- Method 2: straight line (least squares) through the 5 previous years
  FUNCTION fn_linear_trend (p_species_id NUMBER, p_year NUMBER) RETURN NUMBER IS
    n      CONSTANT PLS_INTEGER := c_trend_years;
    v_x    NUMBER;
    v_y    NUMBER;
    v_sx   NUMBER := 0;
    v_sy   NUMBER := 0;
    v_sxy  NUMBER := 0;
    v_sxx  NUMBER := 0;
    v_slope     NUMBER;
    v_intercept NUMBER;
  BEGIN
    FOR i IN 1 .. n LOOP
      v_x := i;                                          -- 1 = oldest year
      v_y := fn_yearly_count(p_species_id, p_year - (n - i + 1));
      v_sx  := v_sx  + v_x;
      v_sy  := v_sy  + v_y;
      v_sxy := v_sxy + v_x * v_y;
      v_sxx := v_sxx + v_x * v_x;
    END LOOP;
    v_slope     := (n * v_sxy - v_sx * v_sy) / (n * v_sxx - v_sx * v_sx);
    v_intercept := (v_sy - v_slope * v_sx) / n;
    RETURN ROUND(GREATEST(v_intercept + v_slope * (n + 1), 0), 2);
  END fn_linear_trend;

  ------------------------------------------------------------------
  FUNCTION fn_threshold_status (p_species_id NUMBER, p_year NUMBER) RETURN VARCHAR2 IS
    v_min NUMBER;
  BEGIN
    SELECT MAX(min_sightings) INTO v_min
      FROM alert_thresholds
     WHERE species_id = p_species_id AND period_type = 'YEAR';
    IF v_min IS NULL THEN
      RETURN 'NO THRESHOLD';
    END IF;
    RETURN CASE WHEN fn_yearly_count(p_species_id, p_year) < v_min
                THEN 'BELOW' ELSE 'OK' END;
  END fn_threshold_status;

  ------------------------------------------------------------------
  PROCEDURE print_forecast (p_year NUMBER DEFAULT 2026) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Forecast for ' || p_year || ' ---');
    FOR r IN c_fc(p_year) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.species_name, 28) ||
        LPAD(TO_CHAR(r.predicted_sightings, 'FM99990.0'), 9) ||
        '   threshold ' || NVL(TO_CHAR(r.min_sightings), '-'));
    END LOOP;
  END print_forecast;

  ------------------------------------------------------------------
  PROCEDURE run_forecast (p_username      VARCHAR2,
                          p_forecast_year NUMBER  DEFAULT 2026,
                          p_commit        BOOLEAN DEFAULT TRUE) IS
    v_uid      NUMBER;
    v_ids      t_num_tab;     -- protected species, read with BULK COLLECT
    v_sid_f    t_num_tab;     -- species that get a forecast
    v_pred_f   t_num_tab;     -- their predicted sightings
    v_n        PLS_INTEGER := 0;
    v_points   PLS_INTEGER := 0;
    v_err_ma   NUMBER := 0;
    v_err_tr   NUMBER := 0;
    v_mae_ma   NUMBER;
    v_mae_tr   NUMBER;
    v_actual   NUMBER;
    v_hist     NUMBER;
    v_method   VARCHAR2(30);
  BEGIN
    v_uid := pkg_security.check_access(p_username, 'RUN_FORECAST');

    IF p_forecast_year NOT BETWEEN 2000 AND 2100 THEN
      RAISE_APPLICATION_ERROR(-20004,
        'Rule R8: the forecast year must be between 2000 and 2100');
    END IF;

    SELECT species_id BULK COLLECT INTO v_ids
      FROM protected_species ORDER BY species_id;
    IF v_ids.COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20006, 'There are no protected species to forecast');
    END IF;

    -- Compare both methods on the same test years (the last 2 full years)
    FOR t IN (p_forecast_year - c_test_years) .. (p_forecast_year - 1) LOOP
      FOR i IN 1 .. v_ids.COUNT LOOP
        v_actual := fn_yearly_count(v_ids(i), t);
        v_err_ma := v_err_ma + ABS(fn_moving_avg(v_ids(i), t)   - v_actual);
        v_err_tr := v_err_tr + ABS(fn_linear_trend(v_ids(i), t) - v_actual);
        v_points := v_points + 1;
      END LOOP;
    END LOOP;
    v_mae_ma := ROUND(v_err_ma / v_points, 2);
    v_mae_tr := ROUND(v_err_tr / v_points, 2);
    v_method := CASE WHEN v_mae_tr < v_mae_ma THEN 'LINEAR_TREND' ELSE 'MOVING_AVG' END;

    -- Predict the forecast year with the better method
    FOR i IN 1 .. v_ids.COUNT LOOP
      BEGIN
        v_hist := 0;
        FOR k IN 1 .. c_trend_years LOOP
          v_hist := v_hist + fn_yearly_count(v_ids(i), p_forecast_year - k);
        END LOOP;
        IF v_hist = 0 THEN
          RAISE e_no_history;
        END IF;
        v_n := v_n + 1;
        v_sid_f(v_n)  := v_ids(i);
        v_pred_f(v_n) := CASE v_method
                           WHEN 'LINEAR_TREND' THEN fn_linear_trend(v_ids(i), p_forecast_year)
                           ELSE fn_moving_avg(v_ids(i), p_forecast_year)
                         END;
      EXCEPTION
        WHEN e_no_history THEN
          DBMS_OUTPUT.PUT_LINE('Skipped species_id ' || v_ids(i) ||
            ': no sightings in the last ' || c_trend_years || ' years');
      END;
    END LOOP;

    -- Save: replace the year, then write all predictions with FORALL
    DELETE FROM species_forecasts WHERE forecast_year = p_forecast_year;
    FORALL i IN 1 .. v_n
      INSERT INTO species_forecasts (species_id, forecast_year, method, predicted_sightings)
      VALUES (v_sid_f(i), p_forecast_year, v_method, v_pred_f(i));

    INSERT INTO forecast_runs (forecast_year, method, mae, chosen)
    VALUES (p_forecast_year, 'MOVING_AVG', v_mae_ma, CASE WHEN v_method = 'MOVING_AVG' THEN 'Y' ELSE 'N' END);
    INSERT INTO forecast_runs (forecast_year, method, mae, chosen)
    VALUES (p_forecast_year, 'LINEAR_TREND', v_mae_tr, CASE WHEN v_method = 'LINEAR_TREND' THEN 'Y' ELSE 'N' END);

    DBMS_OUTPUT.PUT_LINE('Test years ' || (p_forecast_year - c_test_years) || ' to ' ||
                         (p_forecast_year - 1) || ', ' || v_points || ' predictions each');
    DBMS_OUTPUT.PUT_LINE('Moving average, average error : ' || v_mae_ma);
    DBMS_OUTPUT.PUT_LINE('Linear trend, average error   : ' || v_mae_tr);
    DBMS_OUTPUT.PUT_LINE('Method used                   : ' || v_method);
    print_forecast(p_forecast_year);

    IF p_commit THEN COMMIT; END IF;
  END run_forecast;

END pkg_forecast;
/

SELECT object_type, status FROM user_objects
WHERE object_name IN ('PKG_FORECAST', 'TRG_FORECAST_LOW_ALERT')
ORDER BY object_name, object_type;
