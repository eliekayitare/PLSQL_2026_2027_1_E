-- ===========================================
-- SCRIPT  : 12_views.sql
-- Phase   : 6 - one view per proposal question (Q1 to Q5)
-- Used by : charts (notebook), AI assistant (read-only), interface
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON
SET TIMING ON

-- ===========================================
-- VIEW : v_q1_busiest_stations
-- Q1   : Which stations are the busiest?
-- ===========================================
CREATE OR REPLACE VIEW v_q1_busiest_stations AS
WITH dep AS (
    SELECT start_station_id AS station_id, COUNT(*) AS departures
    FROM   trips
    WHERE  start_station_id IS NOT NULL
    GROUP  BY start_station_id
), arr AS (
    SELECT end_station_id AS station_id, COUNT(*) AS arrivals
    FROM   trips
    WHERE  end_station_id IS NOT NULL
    GROUP  BY end_station_id
)
SELECT s.station_id,
       s.station_name,
       s.capacity,
       NVL(d.departures, 0)                        AS departures,
       NVL(a.arrivals, 0)                          AS arrivals,
       NVL(d.departures, 0) + NVL(a.arrivals, 0)   AS total_trips,
       RANK() OVER (ORDER BY NVL(d.departures, 0) + NVL(a.arrivals, 0) DESC) AS busy_rank
FROM   stations s
LEFT JOIN dep d ON d.station_id = s.station_id
LEFT JOIN arr a ON a.station_id = s.station_id;

-- ===========================================
-- VIEW : v_q2_peak_hours
-- Q2   : What are the peak hours? (average trips per day, weekday vs weekend)
-- ===========================================
CREATE OR REPLACE VIEW v_q2_peak_hours AS
WITH t AS (
    SELECT EXTRACT(HOUR FROM started_at) AS hour_of_day,
           CASE WHEN TO_CHAR(started_at, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT', 'SUN')
                THEN 'WEEKEND' ELSE 'WEEKDAY' END AS day_type,
           rider_type
    FROM   trips
), days AS (
    SELECT SUM(CASE WHEN TO_CHAR(d, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT', 'SUN') THEN 0 ELSE 1 END) AS weekdays,
           SUM(CASE WHEN TO_CHAR(d, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT', 'SUN') THEN 1 ELSE 0 END) AS weekend_days
    FROM   (SELECT DISTINCT TRUNC(CAST(started_at AS DATE)) AS d FROM trips)
)
SELECT t.hour_of_day,
       COUNT(*)                                                    AS total_trips,
       SUM(CASE WHEN t.day_type = 'WEEKDAY' THEN 1 ELSE 0 END)     AS weekday_trips,
       SUM(CASE WHEN t.day_type = 'WEEKEND' THEN 1 ELSE 0 END)     AS weekend_trips,
       ROUND(SUM(CASE WHEN t.day_type = 'WEEKDAY' THEN 1 ELSE 0 END) / MAX(days.weekdays), 1)     AS avg_per_weekday,
       ROUND(SUM(CASE WHEN t.day_type = 'WEEKEND' THEN 1 ELSE 0 END) / MAX(days.weekend_days), 1) AS avg_per_weekend_day,
       SUM(CASE WHEN t.rider_type = 'member' THEN 1 ELSE 0 END)    AS member_trips,
       SUM(CASE WHEN t.rider_type = 'casual' THEN 1 ELSE 0 END)    AS casual_trips
FROM   t
CROSS JOIN days
GROUP  BY t.hour_of_day;

-- ===========================================
-- VIEW : v_q3_member_vs_casual
-- Q3   : Members or casual riders: how do they compare?
-- ===========================================
CREATE OR REPLACE VIEW v_q3_member_vs_casual AS
SELECT t.rider_type,
       COUNT(*)                                                         AS trips,
       ROUND(RATIO_TO_REPORT(COUNT(*)) OVER () * 100, 1)                AS share_pct,
       ROUND(AVG(t.duration_min), 1)                                    AS avg_minutes,
       ROUND(MEDIAN(t.duration_min), 1)                                 AS median_minutes,
       ROUND(AVG(CASE WHEN b.type_code = 'electric_bike' THEN 100 ELSE 0 END), 1) AS electric_pct,
       ROUND(AVG(CASE WHEN TO_CHAR(t.started_at, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH')
                           IN ('SAT', 'SUN') THEN 100 ELSE 0 END), 1)   AS weekend_pct,
       ROUND(AVG(CASE WHEN t.start_station_id = t.end_station_id THEN 100 ELSE 0 END), 1) AS round_trip_pct
FROM   trips t
JOIN   bike_types b ON b.bike_type_id = t.bike_type_id
GROUP  BY t.rider_type;

-- ===========================================
-- VIEW : v_station_daily_flow
-- Base : departures and arrivals per station per day (Q4 and prediction)
-- ===========================================
CREATE OR REPLACE VIEW v_station_daily_flow AS
SELECT station_id,
       trip_date,
       SUM(departure)                  AS departures,
       SUM(arrival)                    AS arrivals,
       SUM(arrival) - SUM(departure)   AS net_flow
FROM (
    SELECT start_station_id AS station_id, TRUNC(CAST(started_at AS DATE)) AS trip_date,
           1 AS departure, 0 AS arrival
    FROM   trips
    WHERE  start_station_id IS NOT NULL
    UNION ALL
    SELECT end_station_id, TRUNC(CAST(ended_at AS DATE)), 0, 1
    FROM   trips
    WHERE  end_station_id IS NOT NULL
)
GROUP  BY station_id, trip_date;

-- ===========================================
-- VIEW : v_q4_stations_running_low
-- Q4   : Which stations often run low on bikes? (net flow = arrivals - departures)
-- ===========================================
CREATE OR REPLACE VIEW v_q4_stations_running_low AS
SELECT s.station_id,
       s.station_name,
       s.capacity,
       SUM(f.departures)                                          AS departures,
       SUM(f.arrivals)                                            AS arrivals,
       SUM(f.net_flow)                                            AS net_flow,
       ROUND(SUM(f.net_flow) / COUNT(*), 1)                       AS avg_daily_net,
       COUNT(CASE WHEN f.net_flow < 0 THEN 1 END)                 AS days_losing_bikes,
       COUNT(*)                                                   AS active_days,
       CASE
           WHEN SUM(f.net_flow) < 0 AND COUNT(CASE WHEN f.net_flow < 0 THEN 1 END) >= 20 THEN 'HIGH'
           WHEN SUM(f.net_flow) < 0 AND COUNT(CASE WHEN f.net_flow < 0 THEN 1 END) >= 15 THEN 'MEDIUM'
           ELSE 'LOW'
       END                                                        AS risk_level
FROM   v_station_daily_flow f
JOIN   stations s ON s.station_id = f.station_id
WHERE  f.trip_date < DATE '2026-10-01'
GROUP  BY s.station_id, s.station_name, s.capacity;

-- ===========================================
-- VIEW : v_q5_duration_by_bike_type
-- Q5   : How long are rides for each bike type?
-- ===========================================
CREATE OR REPLACE VIEW v_q5_duration_by_bike_type AS
SELECT b.type_code                                                AS bike_type,
       COUNT(*)                                                   AS trips,
       ROUND(AVG(t.duration_min), 1)                              AS avg_minutes,
       ROUND(MEDIAN(t.duration_min), 1)                           AS median_minutes,
       ROUND(PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY t.duration_min), 1) AS p90_minutes,
       ROUND(AVG(CASE WHEN t.rider_type = 'member' THEN t.duration_min END), 1) AS avg_member_minutes,
       ROUND(AVG(CASE WHEN t.rider_type = 'casual' THEN t.duration_min END), 1) AS avg_casual_minutes
FROM   trips t
JOIN   bike_types b ON b.bike_type_id = t.bike_type_id
GROUP  BY b.type_code;

-- ===========================================
-- VIEW : v_daily_rides
-- Base : trips per day (findings and charts)
-- ===========================================
CREATE OR REPLACE VIEW v_daily_rides AS
SELECT TRUNC(CAST(started_at AS DATE))                             AS trip_date,
       TO_CHAR(started_at, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH')      AS day_name,
       COUNT(*)                                                    AS trips,
       SUM(CASE WHEN rider_type = 'member' THEN 1 ELSE 0 END)      AS member_trips,
       SUM(CASE WHEN rider_type = 'casual' THEN 1 ELSE 0 END)      AS casual_trips,
       ROUND(AVG(duration_min), 1)                                 AS avg_minutes
FROM   trips
GROUP  BY TRUNC(CAST(started_at AS DATE)),
          TO_CHAR(started_at, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH');

-- ---------- the answers ----------
-- Q1: top 10 busiest stations
SELECT busy_rank, station_name, departures, arrivals, total_trips
FROM   v_q1_busiest_stations
WHERE  busy_rank <= 10
ORDER  BY busy_rank;

-- Q2: peak hours
SELECT hour_of_day, avg_per_weekday, avg_per_weekend_day, total_trips
FROM   v_q2_peak_hours
ORDER  BY hour_of_day;

-- Q3: members vs casual
SELECT * FROM v_q3_member_vs_casual ORDER BY trips DESC;

-- Q4: stations most at risk of running low
SELECT station_name, capacity, departures, arrivals, net_flow,
       avg_daily_net, days_losing_bikes, risk_level
FROM   v_q4_stations_running_low
ORDER  BY net_flow
FETCH FIRST 10 ROWS ONLY;

SELECT risk_level, COUNT(*) AS stations
FROM   v_q4_stations_running_low
GROUP  BY risk_level
ORDER  BY risk_level;

-- Q5: ride length per bike type
SELECT * FROM v_q5_duration_by_bike_type ORDER BY bike_type;

-- daily trend: busiest and quietest days
SELECT trip_date, day_name, trips, member_trips, casual_trips
FROM   v_daily_rides
ORDER  BY trip_date;