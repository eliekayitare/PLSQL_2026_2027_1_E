-- =====================================================================
-- AeroState: 22_views.sql
-- One view per question of the proposal. The charts and the AI
-- ("Ask your system") read ONLY these views, never the base tables.
--
--   Q1 worst routes          -> v_q1_worst_routes
--   Q2 when delays peak      -> v_q2_delay_by_hour, v_q2_delay_by_weekday
--   Q3 causes of delay       -> v_q3_delay_causes
--   Q4 best / worst carrier  -> v_q4_carrier_ontime
--   Q5 daily delay rate      -> v_q5_daily_network_rate (input of the forecast)
--
-- DEFINITIONS used in every view
--  * "Operated flight" = not cancelled and not diverted (those have no real delay).
--  * Averages exclude outliers (is_outlier = 'N', delays over 600 minutes) so a few
--    extreme flights do not distort them. The outliers stay in the table.
--  * "Delayed" = delay_category DELAYED or SEVERE (arrival delay of 15+ minutes),
--    the same definition the alert trigger uses.
--  * The data covers January 2025 only, so Q2 is answered by hour and weekday
--    (not by month).
-- =====================================================================

-- ---------- Q1: the 10 routes with the highest average departure delay ----------
-- Routes with fewer than 100 flights are ignored: an average over a handful of
-- flights would not be reliable. LISTAGG DISTINCT lists each carrier once.
CREATE OR REPLACE VIEW v_q1_worst_routes AS
SELECT r.origin_code || ' -> ' || r.dest_code                       AS route,
       COUNT(*)                                                     AS flights,
       ROUND(AVG(f.dep_delay), 1)                                   AS avg_dep_delay_min,
       LISTAGG(DISTINCT f.carrier_code, ', ')
         WITHIN GROUP (ORDER BY f.carrier_code)                     AS carriers
FROM   flights f
JOIN   routes  r ON r.route_id = f.route_id
WHERE  f.cancelled = 'N' AND f.diverted = 'N'
AND    f.dep_delay IS NOT NULL AND f.is_outlier = 'N'
GROUP  BY r.route_id, r.origin_code, r.dest_code
HAVING COUNT(*) >= 100
ORDER  BY AVG(f.dep_delay) DESC
FETCH FIRST 10 ROWS ONLY;

-- ---------- Q2 (a): delays by scheduled hour of the day ----------
CREATE OR REPLACE VIEW v_q2_delay_by_hour AS
SELECT crs_dep_hour                                                 AS hour_of_day,
       COUNT(*)                                                     AS flights,
       ROUND(AVG(dep_delay), 1)                                     AS avg_dep_delay_min,
       ROUND(100 * SUM(CASE WHEN delay_category IN ('DELAYED','SEVERE') THEN 1 ELSE 0 END)
             / COUNT(*), 2)                                         AS pct_delayed
FROM   flights
WHERE  cancelled = 'N' AND diverted = 'N'
AND    dep_delay IS NOT NULL AND is_outlier = 'N'
GROUP  BY crs_dep_hour
ORDER  BY crs_dep_hour;

-- ---------- Q2 (b): delays by day of the week ----------
-- weekday_no is 1 = Monday ... 7 = Sunday, calculated from the date itself
-- (TRUNC(date,'IW') is that week's Monday), so it does not depend on the
-- database language settings.
CREATE OR REPLACE VIEW v_q2_delay_by_weekday AS
SELECT TRUNC(flight_date) - TRUNC(flight_date, 'IW') + 1            AS weekday_no,
       TO_CHAR(flight_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH')      AS weekday,
       COUNT(*)                                                     AS flights,
       ROUND(AVG(dep_delay), 1)                                     AS avg_dep_delay_min,
       ROUND(100 * SUM(CASE WHEN delay_category IN ('DELAYED','SEVERE') THEN 1 ELSE 0 END)
             / COUNT(*), 2)                                         AS pct_delayed
FROM   flights
WHERE  cancelled = 'N' AND diverted = 'N'
AND    dep_delay IS NOT NULL AND is_outlier = 'N'
GROUP  BY TRUNC(flight_date) - TRUNC(flight_date, 'IW') + 1,
          TO_CHAR(flight_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH')
ORDER  BY weekday_no;

-- ---------- Q3: share of delay minutes by cause ----------
-- Only flights with a recorded cause are counted. Outliers are KEPT here:
-- these are real delay minutes and the question is about total minutes.
-- UNPIVOT turns the five cause columns into five rows (easy to chart).
CREATE OR REPLACE VIEW v_q3_delay_causes AS
SELECT cause,
       minutes,
       ROUND(100 * minutes / SUM(minutes) OVER (), 2)               AS pct_of_minutes
FROM  (SELECT SUM(carrier_delay)       AS carrier,
              SUM(weather_delay)       AS weather,
              SUM(nas_delay)           AS air_traffic,
              SUM(security_delay)      AS security,
              SUM(late_aircraft_delay) AS late_aircraft
       FROM   flight_delay_causes)
UNPIVOT (minutes FOR cause IN (carrier       AS 'Carrier',
                               weather       AS 'Weather',
                               air_traffic   AS 'Air traffic system',
                               security      AS 'Security',
                               late_aircraft AS 'Late aircraft'));

-- ---------- Q4: on-time and cancellation rate per carrier ----------
-- on_time_pct counts operated flights only; cancel_pct counts all scheduled
-- flights. rank_no 1 = best on-time rate.
CREATE OR REPLACE VIEW v_q4_carrier_ontime AS
SELECT RANK() OVER (ORDER BY ontime_pct DESC)                       AS rank_no,
       carrier_code,
       carrier_name,
       total_flights,
       ontime_pct,
       cancel_pct
FROM  (SELECT f.carrier_code,
              c.carrier_name,
              COUNT(*)                                              AS total_flights,
              ROUND(100 * SUM(CASE WHEN f.delay_category = 'ON_TIME' THEN 1 ELSE 0 END)
                    / NULLIF(SUM(CASE WHEN f.cancelled = 'N' AND f.diverted = 'N'
                                      THEN 1 ELSE 0 END), 0), 2)   AS ontime_pct,
              ROUND(100 * SUM(CASE WHEN f.cancelled = 'Y' THEN 1 ELSE 0 END)
                    / COUNT(*), 2)                                  AS cancel_pct
       FROM   flights  f
       JOIN   carriers c ON c.carrier_code = f.carrier_code
       GROUP  BY f.carrier_code, c.carrier_name)
ORDER  BY rank_no;

-- ---------- Q5: network delay rate per day (input of the forecast) ----------
-- Built from ROUTE_DAILY_STATS, the same totals the alert trigger uses, so the
-- forecast and the alerts speak about the same "delay rate".
-- weekday_no is 1 = Monday ... 7 = Sunday, used by the day-of-week method.
CREATE OR REPLACE VIEW v_q5_daily_network_rate AS
SELECT stat_date,
       TRUNC(stat_date) - TRUNC(stat_date, 'IW') + 1                AS weekday_no,
       SUM(flights)                                                 AS flights,
       SUM(delayed_flights)                                         AS delayed_flights,
       ROUND(100 * SUM(delayed_flights) / SUM(flights), 2)          AS delay_rate
FROM   route_daily_stats
GROUP  BY stat_date
ORDER  BY stat_date;

-- ---------- Check: every view must return rows ----------
SELECT 'v_q1_worst_routes'       AS view_name, COUNT(*) AS rows_returned FROM v_q1_worst_routes
UNION ALL SELECT 'v_q2_delay_by_hour',     COUNT(*) FROM v_q2_delay_by_hour
UNION ALL SELECT 'v_q2_delay_by_weekday',  COUNT(*) FROM v_q2_delay_by_weekday
UNION ALL SELECT 'v_q3_delay_causes',      COUNT(*) FROM v_q3_delay_causes
UNION ALL SELECT 'v_q4_carrier_ontime',    COUNT(*) FROM v_q4_carrier_ontime
UNION ALL SELECT 'v_q5_daily_network_rate',COUNT(*) FROM v_q5_daily_network_rate;
