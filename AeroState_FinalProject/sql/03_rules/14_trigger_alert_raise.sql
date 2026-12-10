-- =====================================================================
-- AeroState: 14_trigger_alert_raise.sql   (run as AEROSTATE)
-- Trigger T1: raises an ALERT automatically when a route has too many
-- delayed flights on one day.
--
-- EVENT   : a row of ROUTE_DAILY_STATS is inserted or its counts change
-- ACTION  : insert a row in ALERTS (status OPEN)
-- LIMITS  : the route's own row in RISK_THRESHOLDS if a controller set one,
--           otherwise the defaults in AEROSTATE_RULES.
--           RISK_THRESHOLDS.window_size is used here as the MINIMUM number
--           of flights in the day before the delay rate is judged.
-- Needs   : 10_rules_pkg.sql
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_stats_raise_alert
AFTER INSERT OR UPDATE OF flights, delayed_flights
ON route_daily_stats
FOR EACH ROW
DECLARE
  l_max_rate    risk_thresholds.max_delay_rate%TYPE;
  l_min_flights risk_thresholds.window_size%TYPE;
  l_rate        NUMBER;
  l_open_alerts NUMBER;
BEGIN
  -- 1. Which limits apply to this route?
  BEGIN
    SELECT max_delay_rate, window_size
    INTO   l_max_rate, l_min_flights
    FROM   risk_thresholds
    WHERE  route_id = :NEW.route_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN       -- no controller setting: use the system default
      l_max_rate    := aerostate_rules.c_default_max_delay_rate;
      l_min_flights := aerostate_rules.c_default_min_flights;
  END;

  -- 2. Judge the day only when there are enough flights to mean something
  IF :NEW.flights >= l_min_flights THEN
    l_rate := ROUND(:NEW.delayed_flights * 100 / :NEW.flights, 2);

    IF l_rate > l_max_rate THEN
      -- 3. One OPEN alert per route is enough: do not flood the controller
      SELECT COUNT(*) INTO l_open_alerts
      FROM   alerts
      WHERE  route_id = :NEW.route_id AND status = 'OPEN';

      IF l_open_alerts = 0 THEN
        -- window_size on the alert records how many flights the rate is based on
        INSERT INTO alerts (route_id, delay_rate, window_size)
        VALUES (:NEW.route_id, l_rate, :NEW.flights);
      END IF;
    END IF;
  END IF;
END trg_stats_raise_alert;
/
SHOW ERRORS
