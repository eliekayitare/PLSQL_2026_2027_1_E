-- T6  trg_forecast_alert  (AFTER INSERT on POVERTY_FORECAST, each row)      alert from a prediction
--
-- Fires only for the forecast that is USED: the selected method, not a backtest row.
-- Compares the district's forecast with its latest published rate (base_year, new line):
--   forecast above today          -> ALERT CRITICAL  "poverty expected to rise"
--   falling, but by less than     -> ALERT WARNING   "improving too slowly"
--   FORECAST_STALL_PP_YEAR points
--   a year (D19, 0.5)
-- The limit is a parameter: change it with an UPDATE (recorded by the history trigger) and
-- run pkg_forecast.run_forecast again; no code change needed.
-- Reading POVERTY_HISTORY and LOCATION is safe: they are not the table being inserted into.

CREATE OR REPLACE TRIGGER trg_forecast_alert
  AFTER INSERT ON poverty_forecast
  FOR EACH ROW
  WHEN (NEW.is_selected = 'Y' AND NEW.is_backtest = 'N')
DECLARE
  l_now      poverty_history.poverty_rate%TYPE;
  l_district location.name%TYPE;
  l_min_fall NUMBER := pkg_assessment.param('FORECAST_STALL_PP_YEAR');
  l_per_year NUMBER;                        -- points of poverty lost per year (positive = better)
BEGIN
  SELECT MAX(h.poverty_rate), MAX(l.name)
    INTO l_now, l_district
    FROM poverty_history h
    JOIN location l ON l.location_id = h.location_id
   WHERE h.location_id = :NEW.location_id
     AND h.mid_year    = :NEW.base_year
     AND h.poverty_line = 'NEW_2024';
  IF l_now IS NULL THEN
    RETURN;                                 -- no published rate to compare with
  END IF;

  l_per_year := (l_now - :NEW.forecast_rate) / (:NEW.target_year - :NEW.base_year);

  IF :NEW.forecast_rate > l_now THEN
    INSERT INTO alert (alert_type, severity, location_id, message)
    VALUES ('FORECAST', 'CRITICAL', :NEW.location_id,
            l_district || ': poverty expected to RISE from ' || TO_CHAR(l_now, 'FM990.0') || ' % (' ||
            :NEW.base_year || ') to ' || TO_CHAR(:NEW.forecast_rate, 'FM990.0') || ' % (' ||
            :NEW.target_year || ', ' || :NEW.method || ')');
  ELSIF l_per_year < l_min_fall THEN
    INSERT INTO alert (alert_type, severity, location_id, message)
    VALUES ('FORECAST', 'WARNING', :NEW.location_id,
            l_district || ': poverty falls only ' || TO_CHAR(l_per_year, 'FM990.00') ||
            ' points a year, below ' || TO_CHAR(l_min_fall, 'FM990.00') || ' (' ||
            TO_CHAR(l_now, 'FM990.0') || ' % in ' || :NEW.base_year || ', ' ||
            TO_CHAR(:NEW.forecast_rate, 'FM990.0') || ' % in ' || :NEW.target_year || ')');
  END IF;
END trg_forecast_alert;
/
SHOW ERRORS TRIGGER trg_forecast_alert
