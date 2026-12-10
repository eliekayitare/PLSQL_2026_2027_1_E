-- =====================================================================
-- AeroState: 16_backfill_daily_stats.sql   (run as AEROSTATE)
-- One-time step: builds ROUTE_DAILY_STATS from the 539,747 flights that
-- are already loaded. (The trigger in file 17 only handles NEW flights.)
-- Run it AFTER file 14, so the alert trigger fires on these rows, and
-- BEFORE file 17. It does nothing if the table already has rows.
--
-- Definitions: delayed = category DELAYED or SEVERE (arrived 15+ minutes
-- late); total_arr_delay = sum of late minutes (early arrivals count 0).
-- =====================================================================
INSERT INTO route_daily_stats
  (route_id, stat_date, flights, delayed_flights, cancelled_flights, total_arr_delay)
SELECT route_id,
       flight_date,
       COUNT(*),
       SUM(CASE WHEN delay_category IN ('DELAYED','SEVERE') THEN 1 ELSE 0 END),
       SUM(CASE WHEN cancelled = 'Y' THEN 1 ELSE 0 END),
       SUM(GREATEST(NVL(arr_delay, 0), 0))
FROM   flights
WHERE  NOT EXISTS (SELECT 1 FROM route_daily_stats)    -- safe to re-run
GROUP  BY route_id, flight_date;

COMMIT;

-- Checks: total flights must be 539747; alerts were raised by trigger T1
SELECT COUNT(*) AS route_days, SUM(flights) AS total_flights FROM route_daily_stats;
SELECT COUNT(*) AS open_alerts FROM alerts WHERE status = 'OPEN';
