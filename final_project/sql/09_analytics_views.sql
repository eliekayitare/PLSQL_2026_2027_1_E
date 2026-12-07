-- =============================================================
-- Final Project | Phase 9 : analytics_views
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : views that answer the project questions, and the
--           monthly counts used by the prediction
-- =============================================================

SET SERVEROUTPUT ON

-- Q1: regions with the most earthquakes
CREATE OR REPLACE VIEW v_q1_top_regions AS
SELECT r.region_name,
       COUNT(*)                    AS total_events,
       ROUND(AVG(e.magnitude), 2)  AS avg_magnitude,
       MAX(e.magnitude)            AS max_magnitude
FROM   earthquake_events e
JOIN   regions r ON r.region_id = e.region_id
GROUP  BY r.region_name;

-- Q2: events per decade
CREATE OR REPLACE VIEW v_q2_events_per_decade AS
SELECT TRUNC(EXTRACT(YEAR FROM event_date), -1) AS decade,
       COUNT(*)                                 AS total_events,
       ROUND(AVG(magnitude), 2)                 AS avg_magnitude
FROM   earthquake_events
GROUP  BY TRUNC(EXTRACT(YEAR FROM event_date), -1);

-- Q3: depth versus magnitude
CREATE OR REPLACE VIEW v_q3_depth_vs_magnitude AS
SELECT FLOOR(magnitude)           AS magnitude_band,
       COUNT(*)                   AS events_with_depth,
       ROUND(AVG(depth_km), 1)    AS avg_depth_km,
       MAX(depth_km)              AS max_depth_km
FROM   earthquake_events
WHERE  depth_km IS NOT NULL
GROUP  BY FLOOR(magnitude);

-- Q4: activity by year and by month of the year
CREATE OR REPLACE VIEW v_q4_activity_by_year AS
SELECT EXTRACT(YEAR FROM event_date) AS event_year,
       COUNT(*)                      AS total_events
FROM   earthquake_events
GROUP  BY EXTRACT(YEAR FROM event_date);

CREATE OR REPLACE VIEW v_q4_activity_by_month AS
SELECT EXTRACT(MONTH FROM event_date) AS event_month,
       COUNT(*)                       AS total_events
FROM   earthquake_events
GROUP  BY EXTRACT(MONTH FROM event_date);

-- Map data for Tableau
CREATE OR REPLACE VIEW v_map_events AS
SELECT e.usgs_id, e.event_date, e.latitude, e.longitude,
       e.depth_km, e.magnitude, e.magnitude_class, r.region_name
FROM   earthquake_events e
JOIN   regions r ON r.region_id = e.region_id;

-- Monthly counts per region (input for the prediction)
DELETE FROM monthly_region_counts;

INSERT INTO monthly_region_counts (region_id, count_year, count_month, event_count)
SELECT region_id,
       EXTRACT(YEAR FROM event_date),
       EXTRACT(MONTH FROM event_date),
       COUNT(*)
FROM   earthquake_events
GROUP  BY region_id, EXTRACT(YEAR FROM event_date), EXTRACT(MONTH FROM event_date);

COMMIT;

-- Checks
SELECT * FROM v_q1_top_regions ORDER BY total_events DESC FETCH FIRST 10 ROWS ONLY;
SELECT * FROM v_q2_events_per_decade ORDER BY decade;
SELECT * FROM v_q3_depth_vs_magnitude ORDER BY magnitude_band;
SELECT * FROM v_q4_activity_by_year ORDER BY total_events DESC FETCH FIRST 5 ROWS ONLY;
SELECT * FROM v_q4_activity_by_month ORDER BY event_month;
SELECT COUNT(*) AS monthly_rows FROM monthly_region_counts;