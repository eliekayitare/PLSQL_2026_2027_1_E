-- =====================================================================
-- AeroState: 23_forecast_pkg.sql
-- Prediction part (requirement 8): forecasts the network delay rate per day
-- with TWO methods, back-tests both on past days, compares their error and
-- uses the better one to forecast the coming days.
--
--   MOVING_AVG  : average delay rate of the 7 days before the day to predict
--   DAY_OF_WEEK : average delay rate of the same weekday in earlier weeks
--
-- Fair test: every back-test prediction uses ONLY data from before the day
-- it predicts (p_as_of), so a method can never "see" the answer.
-- Error measure: MAE = average of |predicted - actual|, in points of delay rate.
-- Data used: v_q5_daily_network_rate (the same rate the alerts use).
-- Results are stored in DELAY_FORECAST (route_id NULL = whole network).
-- =====================================================================

-- ---------- Error comparison of the two methods (reads back-test rows only) ----------
-- Created BEFORE the package because the package body reads it.
CREATE OR REPLACE VIEW v_forecast_accuracy AS
SELECT method,
       COUNT(*)                                          AS days_tested,
       ROUND(AVG(ABS(predicted_rate - actual_rate)), 2)  AS mae,
       ROUND(MAX(ABS(predicted_rate - actual_rate)), 2)  AS worst_error,
       RANK() OVER (ORDER BY AVG(ABS(predicted_rate - actual_rate))) AS rank_no  -- 1 = best
FROM   delay_forecast
WHERE  route_id IS NULL AND actual_rate IS NOT NULL      -- network level, back-test rows
GROUP  BY method
ORDER  BY rank_no;

-- ---------- The coming days' forecast (rows without an actual rate yet) ----------
-- Read by users and by the "Ask your system" AI, which may only see views.
CREATE OR REPLACE VIEW v_forecast_next AS
SELECT forecast_date,
       TO_CHAR(forecast_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS weekday,
       method,
       predicted_rate                                            AS predicted_delay_rate
FROM   delay_forecast
WHERE  route_id IS NULL AND actual_rate IS NULL
ORDER  BY forecast_date;

CREATE OR REPLACE PACKAGE aerostate_forecast AS
  -- Forecast settings (change here, recompile, and re-run the back-test)
  c_window      CONSTANT PLS_INTEGER := 7;    -- days averaged by MOVING_AVG
  c_min_history CONSTANT PLS_INTEGER := 14;   -- days of data needed before the first prediction
  c_moving_avg  CONSTANT VARCHAR2(30) := 'MOVING_AVG';
  c_day_of_week CONSTANT VARCHAR2(30) := 'DAY_OF_WEEK';

  -- Raised when a forecast is requested before any back-test exists
  e_no_backtest EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_no_backtest, -20030);

  -- Method 1: average of the c_window days before p_as_of
  FUNCTION predict_moving_avg (p_as_of IN DATE) RETURN NUMBER;

  -- Method 2: average of the days with the same weekday as p_target,
  -- using only days before p_as_of
  FUNCTION predict_day_of_week (p_target IN DATE, p_as_of IN DATE) RETURN NUMBER;

  -- Name of the method with the lowest MAE in the back-test
  FUNCTION best_method RETURN VARCHAR2;

  -- ADMIN or CONTROLLER: predicts every past day from day 15 on with both
  -- methods and stores each prediction next to the actual rate
  PROCEDURE run_backtest (p_username IN VARCHAR2);

  -- ADMIN or CONTROLLER: forecasts the next p_days days (1-14) with the better method
  PROCEDURE forecast_next (p_username IN VARCHAR2, p_days IN NUMBER DEFAULT 7);
END aerostate_forecast;
/

CREATE OR REPLACE PACKAGE BODY aerostate_forecast AS

  FUNCTION predict_moving_avg (p_as_of IN DATE) RETURN NUMBER IS
    l_avg NUMBER;
  BEGIN
    -- AVG over no rows gives NULL (not an error), so no exception handler is needed
    SELECT ROUND(AVG(delay_rate), 2) INTO l_avg
    FROM   v_q5_daily_network_rate
    WHERE  stat_date >= TRUNC(p_as_of) - c_window
    AND    stat_date <  TRUNC(p_as_of);
    RETURN l_avg;
  END predict_moving_avg;

  FUNCTION predict_day_of_week (p_target IN DATE, p_as_of IN DATE) RETURN NUMBER IS
    l_avg NUMBER;
  BEGIN
    -- weekday_no: 1 = Monday ... 7 = Sunday (same calculation as the view)
    SELECT ROUND(AVG(delay_rate), 2) INTO l_avg
    FROM   v_q5_daily_network_rate
    WHERE  stat_date < TRUNC(p_as_of)
    AND    weekday_no = TRUNC(p_target) - TRUNC(p_target, 'IW') + 1;
    RETURN l_avg;
  END predict_day_of_week;

  FUNCTION best_method RETURN VARCHAR2 IS
    l_method delay_forecast.method%TYPE;
  BEGIN
    -- rank_no 1 = lowest error; the name breaks a tie so exactly one row returns
    SELECT method INTO l_method
    FROM   v_forecast_accuracy
    ORDER  BY rank_no, method
    FETCH FIRST 1 ROW ONLY;
    RETURN l_method;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20030,
        'No back-test yet: run the forecast back-test before forecasting.');
  END best_method;

  PROCEDURE run_backtest (p_username IN VARCHAR2) IS
    l_first DATE;
    l_days  PLS_INTEGER := 0;
  BEGIN
    aerostate_security.check_access(p_username, 'ADMIN,CONTROLLER');

    SELECT MIN(stat_date) INTO l_first FROM v_q5_daily_network_rate;

    -- Re-runnable: remove the previous back-test rows (forecast rows are kept)
    DELETE FROM delay_forecast WHERE route_id IS NULL AND actual_rate IS NOT NULL;

    -- Every day with at least c_min_history days of history before it
    FOR d IN (SELECT stat_date, delay_rate
              FROM   v_q5_daily_network_rate
              WHERE  stat_date >= l_first + c_min_history
              ORDER  BY stat_date) LOOP
      -- As-of date = the day itself: only earlier days are used (fair test)
      INSERT INTO delay_forecast (route_id, forecast_date, method, predicted_rate, actual_rate)
      VALUES (NULL, d.stat_date, c_moving_avg,
              predict_moving_avg(d.stat_date), d.delay_rate);

      INSERT INTO delay_forecast (route_id, forecast_date, method, predicted_rate, actual_rate)
      VALUES (NULL, d.stat_date, c_day_of_week,
              predict_day_of_week(d.stat_date, d.stat_date), d.delay_rate);

      l_days := l_days + 1;
    END LOOP;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Back-test done on ' || l_days || ' days. Average error (MAE):');
    FOR m IN (SELECT method, mae, worst_error FROM v_forecast_accuracy ORDER BY rank_no) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(m.method, 12) || ' MAE ' || m.mae
                           || ' points (worst day ' || m.worst_error || ')');
    END LOOP;
  END run_backtest;

  PROCEDURE forecast_next (p_username IN VARCHAR2, p_days IN NUMBER DEFAULT 7) IS
    l_method delay_forecast.method%TYPE;
    l_as_of  DATE;
    l_target DATE;
    l_pred   NUMBER;
  BEGIN
    aerostate_security.check_access(p_username, 'ADMIN,CONTROLLER');

    IF p_days IS NULL OR p_days NOT BETWEEN 1 AND 14 THEN
      RAISE_APPLICATION_ERROR(-20031, 'Forecast horizon must be between 1 and 14 days.');
    END IF;

    l_method := best_method;     -- raises -20030 if the back-test was never run

    -- The forecast starts the day after the last day of data
    SELECT MAX(stat_date) + 1 INTO l_as_of FROM v_q5_daily_network_rate;

    -- Re-runnable: replace the previous forecast rows (back-test rows are kept)
    DELETE FROM delay_forecast WHERE route_id IS NULL AND actual_rate IS NULL;

    DBMS_OUTPUT.PUT_LINE('Forecast with ' || l_method || ' (lowest back-test error):');
    FOR i IN 0 .. p_days - 1 LOOP
      l_target := l_as_of + i;
      IF l_method = c_moving_avg THEN
        l_pred := predict_moving_avg(l_as_of);
      ELSE
        l_pred := predict_day_of_week(l_target, l_as_of);
      END IF;

      -- actual_rate stays NULL: the day has not happened in our data
      INSERT INTO delay_forecast (route_id, forecast_date, method, predicted_rate)
      VALUES (NULL, l_target, l_method, l_pred);

      DBMS_OUTPUT.PUT_LINE('  ' || TO_CHAR(l_target, 'DY DD-MON-YYYY', 'NLS_DATE_LANGUAGE=ENGLISH')
                           || '  ' || l_pred || '% of flights delayed');
    END LOOP;
    COMMIT;
  END forecast_next;

END aerostate_forecast;
/
SHOW ERRORS
