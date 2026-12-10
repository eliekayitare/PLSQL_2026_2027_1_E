-- =====================================================================
-- AeroState: 17_trigger_daily_stats.sql   (run as AEROSTATE, after 16)
-- Trigger T4: keeps ROUTE_DAILY_STATS up to date automatically.
--
-- EVENT   : a flight is inserted into FLIGHTS
-- ACTION  : adds it to that route's totals for that day (creates the
--           day's row if it is the first flight)
-- It is an AFTER trigger so it sees the final values that the BEFORE
-- trigger trg_flights_derive has filled (delay_category).
-- Flights are historical records and are not updated, so only INSERT is
-- handled. The new totals then fire trigger T1, which may raise an alert.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_flights_daily_stats
AFTER INSERT
ON flights
FOR EACH ROW
BEGIN
  -- MERGE = "update the day's row if it exists, otherwise insert it"
  MERGE INTO route_daily_stats s
  USING (SELECT :NEW.route_id AS route_id, :NEW.flight_date AS stat_date FROM dual) n
  ON    (s.route_id = n.route_id AND s.stat_date = n.stat_date)
  WHEN MATCHED THEN UPDATE SET
        s.flights           = s.flights + 1,
        s.delayed_flights   = s.delayed_flights
                              + CASE WHEN :NEW.delay_category IN ('DELAYED','SEVERE') THEN 1 ELSE 0 END,
        s.cancelled_flights = s.cancelled_flights
                              + CASE WHEN :NEW.cancelled = 'Y' THEN 1 ELSE 0 END,
        s.total_arr_delay   = s.total_arr_delay + GREATEST(NVL(:NEW.arr_delay, 0), 0)
  WHEN NOT MATCHED THEN INSERT
        (route_id, stat_date, flights, delayed_flights, cancelled_flights, total_arr_delay)
        VALUES
        (n.route_id, n.stat_date, 1,
         CASE WHEN :NEW.delay_category IN ('DELAYED','SEVERE') THEN 1 ELSE 0 END,
         CASE WHEN :NEW.cancelled = 'Y' THEN 1 ELSE 0 END,
         GREATEST(NVL(:NEW.arr_delay, 0), 0));
END trg_flights_daily_stats;
/
SHOW ERRORS
