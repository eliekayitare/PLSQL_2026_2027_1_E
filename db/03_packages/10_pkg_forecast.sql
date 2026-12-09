-- PKG_FORECAST (phase 6): district poverty forecast, two methods compared on a backtest.
--
-- Data (POVERTY_HISTORY, decision D17): two poverty lines that are never mixed.
--   OLD_2014 line: EICV3 (2011), EICV4 (2014), EICV5 (2017) -> BACKTEST
--   NEW_2024 line: EICV5 re-modelled (2017), EICV7 (2024)   -> FORECAST for 2027 (D18)
--
-- Methods, from the last two rounds: rate p1 in year y1, p2 in y2, forecast for year y3,
-- step = (y3 - y2) / (y2 - y1), the forecast distance counted in "gaps between the rounds":
--   LINEAR          p3 = p2 + (p2 - p1) * step       (the same number of points per year)
--   RELATIVE_CHANGE p3 = p2 * (p2 / p1) ^ step       (the same percentage change per year;
--                                                     never below 0, gentle for low rates)
-- Both are kept between 0 and 100.
--
-- Backtest: rounds N-2 and N-1 of the old line predict round N, which is already known.
-- The error of each district = |forecast - actual|; MAE = the mean of the 30 errors. The
-- method with the lower MAE is SELECTED, and its 2027 forecast is the one used: trigger T6
-- writes an ALERT for districts that are getting worse or improving too slowly.
-- Result and caveats (both methods lose to "no change"): docs/metrics.md

CREATE OR REPLACE PACKAGE pkg_forecast AS
  c_target_year CONSTANT PLS_INTEGER  := 2027;               -- D18: 3 years after EICV7
  c_linear      CONSTANT VARCHAR2(15) := 'LINEAR';
  c_relative    CONSTANT VARCHAR2(15) := 'RELATIVE_CHANGE';

  -- One forecast: rate p_rate1 in year p_year1, p_rate2 in p_year2, forecast for p_year3.
  -- Raises -20025 for an unknown method or years out of order.
  FUNCTION predict (p_method VARCHAR2,
                    p_rate1  NUMBER, p_rate2 NUMBER,
                    p_year1  NUMBER, p_year2 NUMBER, p_year3 NUMBER) RETURN NUMBER;

  -- ANALYST or ADMIN. Replaces every forecast and forecast alert:
  --   1. backtest both methods on the old line,
  --   2. select the method with the lower mean absolute error (MAE),
  --   3. forecast 2027 on the new line with both methods; the selected one is flagged,
  --      and trigger T6 writes the alerts from it.
  PROCEDURE run_forecast;
END pkg_forecast;
/
SHOW ERRORS PACKAGE pkg_forecast

CREATE OR REPLACE PACKAGE BODY pkg_forecast AS

  TYPE t_numbers IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  FUNCTION predict (p_method VARCHAR2,
                    p_rate1  NUMBER, p_rate2 NUMBER,
                    p_year1  NUMBER, p_year2 NUMBER, p_year3 NUMBER) RETURN NUMBER IS
    l_step NUMBER;
    l_rate NUMBER;
  BEGIN
    IF p_rate1 IS NULL OR p_rate2 IS NULL OR NOT (p_year1 < p_year2 AND p_year2 < p_year3) THEN
      pkg_errors.raise_error(pkg_errors.c_bad_simulation, 'a forecast needs two rates and years in time order');
    END IF;
    l_step := (p_year3 - p_year2) / (p_year2 - p_year1);

    IF p_method = c_linear THEN
      l_rate := p_rate2 + (p_rate2 - p_rate1) * l_step;
    ELSIF p_method = c_relative THEN
      IF p_rate1 = 0 THEN
        l_rate := p_rate2;                                  -- no ratio from 0: assume no change
      ELSE
        l_rate := p_rate2 * POWER(p_rate2 / p_rate1, l_step);
      END IF;
    ELSE
      pkg_errors.raise_error(pkg_errors.c_bad_simulation, 'unknown forecast method ' || p_method);
    END IF;
    RETURN ROUND(LEAST(100, GREATEST(0, l_rate)), 2);
  END predict;

  ----------------------------------------------------------------------------------------
  PROCEDURE run_forecast IS
    l_location t_numbers;     -- one element per district (BULK COLLECT fills them together)
    l_year1    t_numbers;
    l_rate1    t_numbers;
    l_year2    t_numbers;
    l_rate2    t_numbers;
    l_year3    t_numbers;
    l_actual   t_numbers;
    l_linear   t_numbers;
    l_relative t_numbers;
    l_mae_lin  NUMBER;
    l_mae_rel  NUMBER;
    l_best     VARCHAR2(15);
    l_alerts   PLS_INTEGER;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN');
    DELETE FROM alert WHERE alert_type = 'FORECAST';        -- they are written again below (T6)
    DELETE FROM poverty_forecast;

    -- 1. BACKTEST. Per district, the last three rounds of the old line (n = 1 is the newest):
    --    the two older rounds predict the newest, which is already known.
    SELECT location_id,
           MAX(CASE WHEN n = 3 THEN mid_year END), MAX(CASE WHEN n = 3 THEN poverty_rate END),
           MAX(CASE WHEN n = 2 THEN mid_year END), MAX(CASE WHEN n = 2 THEN poverty_rate END),
           MAX(CASE WHEN n = 1 THEN mid_year END), MAX(CASE WHEN n = 1 THEN poverty_rate END)
      BULK COLLECT INTO l_location, l_year1, l_rate1, l_year2, l_rate2, l_year3, l_actual
      FROM (SELECT location_id, mid_year, poverty_rate,
                   ROW_NUMBER() OVER (PARTITION BY location_id ORDER BY eicv_round DESC) AS n
              FROM poverty_history
             WHERE poverty_line = 'OLD_2014')
     WHERE n <= 3
     GROUP BY location_id
    HAVING COUNT(*) = 3
     ORDER BY location_id;
    IF l_location.COUNT = 0 THEN
      pkg_errors.raise_error(pkg_errors.c_bad_simulation,
        'no poverty history: run 07_seed/06_poverty_history.sql first');
    END IF;

    FOR i IN 1 .. l_location.COUNT LOOP
      l_linear(i)   := predict(c_linear,   l_rate1(i), l_rate2(i), l_year1(i), l_year2(i), l_year3(i));
      l_relative(i) := predict(c_relative, l_rate1(i), l_rate2(i), l_year1(i), l_year2(i), l_year3(i));
    END LOOP;

    FORALL i IN 1 .. l_location.COUNT                       -- one round trip for 30 rows
      INSERT INTO poverty_forecast (location_id, method, base_year, target_year, forecast_rate,
                                    actual_rate, backtest_error, is_backtest)
      VALUES (l_location(i), c_linear, l_year2(i), l_year3(i), l_linear(i),
              l_actual(i), ABS(l_linear(i) - l_actual(i)), 'Y');
    FORALL i IN 1 .. l_location.COUNT
      INSERT INTO poverty_forecast (location_id, method, base_year, target_year, forecast_rate,
                                    actual_rate, backtest_error, is_backtest)
      VALUES (l_location(i), c_relative, l_year2(i), l_year3(i), l_relative(i),
              l_actual(i), ABS(l_relative(i) - l_actual(i)), 'Y');

    -- 2. SELECT the method with the lower mean absolute error
    SELECT AVG(CASE WHEN method = c_linear   THEN backtest_error END),
           AVG(CASE WHEN method = c_relative THEN backtest_error END)
      INTO l_mae_lin, l_mae_rel
      FROM poverty_forecast
     WHERE is_backtest = 'Y';
    l_best := CASE WHEN l_mae_rel < l_mae_lin THEN c_relative ELSE c_linear END;
    UPDATE poverty_forecast SET is_selected = 'Y' WHERE is_backtest = 'Y' AND method = l_best;

    -- 3. FORECAST from the last two rounds of the new line (the collections are refilled)
    SELECT location_id,
           MAX(CASE WHEN n = 2 THEN mid_year END), MAX(CASE WHEN n = 2 THEN poverty_rate END),
           MAX(CASE WHEN n = 1 THEN mid_year END), MAX(CASE WHEN n = 1 THEN poverty_rate END)
      BULK COLLECT INTO l_location, l_year1, l_rate1, l_year2, l_rate2
      FROM (SELECT location_id, mid_year, poverty_rate,
                   ROW_NUMBER() OVER (PARTITION BY location_id ORDER BY eicv_round DESC) AS n
              FROM poverty_history
             WHERE poverty_line = 'NEW_2024')
     WHERE n <= 2
     GROUP BY location_id
    HAVING COUNT(*) = 2
     ORDER BY location_id;

    FOR i IN 1 .. l_location.COUNT LOOP
      l_linear(i)   := predict(c_linear,   l_rate1(i), l_rate2(i), l_year1(i), l_year2(i), c_target_year);
      l_relative(i) := predict(c_relative, l_rate1(i), l_rate2(i), l_year1(i), l_year2(i), c_target_year);
    END LOOP;

    -- T6 fires on each inserted row of the selected method and writes the alerts
    FORALL i IN 1 .. l_location.COUNT
      INSERT INTO poverty_forecast (location_id, method, base_year, target_year, forecast_rate, is_selected)
      VALUES (l_location(i), c_linear, l_year2(i), c_target_year, l_linear(i),
              CASE WHEN l_best = c_linear THEN 'Y' ELSE 'N' END);
    FORALL i IN 1 .. l_location.COUNT
      INSERT INTO poverty_forecast (location_id, method, base_year, target_year, forecast_rate, is_selected)
      VALUES (l_location(i), c_relative, l_year2(i), c_target_year, l_relative(i),
              CASE WHEN l_best = c_relative THEN 'Y' ELSE 'N' END);

    SELECT COUNT(*) INTO l_alerts FROM alert WHERE alert_type = 'FORECAST';
    pkg_audit.log_action('FORECAST_RUN', 'POVERTY_FORECAST', NULL, NULL,
      'backtest MAE ' || c_linear || ' ' || ROUND(l_mae_lin, 2) || ', ' || c_relative || ' ' ||
      ROUND(l_mae_rel, 2) || '; selected ' || l_best || '; ' || l_location.COUNT ||
      ' districts forecast for ' || c_target_year || '; ' || l_alerts || ' alerts');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Backtest MAE: ' || c_linear || ' ' || TO_CHAR(l_mae_lin, 'FM990.00') || ' points, '
                         || c_relative || ' ' || TO_CHAR(l_mae_rel, 'FM990.00') || ' points. Selected: ' || l_best || '.');
    DBMS_OUTPUT.PUT_LINE('Forecast ' || c_target_year || ' for ' || l_location.COUNT || ' districts; '
                         || l_alerts || ' alerts written by T6.');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END run_forecast;

END pkg_forecast;
/
SHOW ERRORS PACKAGE BODY pkg_forecast
