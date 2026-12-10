-- =====================================================================
-- 10_views.sql      
--   v_q1 ... v_q6   one view for each of the 6 questions in the proposal (the charts read these)
--   v_ai_*   the ONLY views the "ask my system" AI will be allowed to read
-- Views never change data. They only read it.
-- =====================================================================

-- Q1: which areas have the highest average PM2.5, and what share of readings is above the WHO guideline?
CREATE OR REPLACE VIEW v_q1_area_pollution AS
SELECT r.area_id,
    a.center_lat,
     a.center_lon,
     COUNT(*)  AS readings,
    ROUND(AVG(r.pm25), 1)   AS avg_pm25,
  ROUND(100 * AVG(CASE WHEN r.pm25 > 15 THEN 1 ELSE 0 END), 1)  AS pct_above_who
  FROM air_readings r
  JOIN grid_areas a ON a.area_id = r.area_id
 GROUP BY r.area_id, a.center_lat, a.center_lon;

-- Q2: at which hours of the day is pollution worst? (Kigali local time)
CREATE OR REPLACE VIEW v_q2_hour_of_day AS
SELECT EXTRACT(HOUR FROM reading_time_local)  AS local_hour,
    COUNT(*)   AS readings,
    ROUND(AVG(pm25), 1)   AS avg_pm25
  FROM air_readings
 GROUP BY EXTRACT(HOUR FROM reading_time_local);

-- Q3: is the morning (07:00-09:59) PM2.5 lower on car-free Sundays than on other days?
CREATE OR REPLACE VIEW v_q3_morning_by_day AS
SELECT x.day, x.weekday,
  CASE
   WHEN x.weekday = 'SUN' AND (x.dom BETWEEN 1 AND 7 OR x.dom BETWEEN 15 AND 21) THEN 'CAR-FREE SUNDAY'
    WHEN x.weekday = 'SUN' THEN 'NORMAL SUNDAY'
  ELSE 'OTHER DAY' END   AS day_type,
       COUNT(*)   AS readings,
       ROUND(AVG(x.pm25), 1)  AS avg_morning_pm25
  FROM (SELECT TRUNC(reading_time_local)  AS day,
  TO_CHAR(reading_time_local, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH')     AS weekday,
    TO_NUMBER(TO_CHAR(reading_time_local, 'DD'))  AS dom, pm25
    FROM air_readings
    WHERE EXTRACT(HOUR FROM reading_time_local) BETWEEN 7 AND 9) x
 GROUP BY x.day, x.weekday, x.dom;

-- Q4: how many readings were rejected, and why? (latest successful load)
CREATE OR REPLACE VIEW v_q4_rejects_by_reason AS
SELECT j.reason_code,
       COUNT(*)  AS rows_rejected,
       ROUND(100 * COUNT(*) / MAX(lr.rows_read), 4)  AS pct_of_rows_read
  FROM load_rejects j
  JOIN load_runs lr ON lr.run_id = j.run_id
 WHERE j.run_id = (SELECT MAX(run_id) FROM load_runs WHERE status = 'SUCCESS')
 GROUP BY j.reason_code;

-- Q5: which areas and hours reached an alert level (Unhealthy or worse, enough readings)?
CREATE OR REPLACE VIEW v_q5_alert_hours AS
SELECT EXTRACT(HOUR FROM h.hour_start)  AS local_hour,
    COUNT(*)   AS alert_level_hours,
  COUNT(DISTINCT h.area_id)   AS areas
  FROM hourly_area_stats h
  JOIN aqi_categories c ON c.category_id = h.category_id
 WHERE h.confidence = 'NORMAL' AND c.alert_level >= 4
 GROUP BY EXTRACT(HOUR FROM h.hour_start);

CREATE OR REPLACE VIEW v_q5_alert_areas AS
SELECT h.area_id,
  COUNT(*)     AS alert_level_hours,
 ROUND(AVG(h.avg_pm25), 1) AS avg_pm25_in_those_hours
  FROM hourly_area_stats h
  JOIN aqi_categories c ON c.category_id = h.category_id
 WHERE h.confidence = 'NORMAL' AND c.alert_level >= 4
 GROUP BY h.area_id;

-- Q6: what health advice applies right now (the latest hour) to an area?
CREATE OR REPLACE VIEW v_q6_latest_advice AS
SELECT h.area_id, a.center_lat, a.center_lon, h.hour_start, h.avg_pm25,
 c.category_name, c.health_advice
  FROM hourly_area_stats h
  JOIN aqi_categories c ON c.category_id = h.category_id
  JOIN grid_areas a     ON a.area_id     = h.area_id
 WHERE h.hour_start = (SELECT MAX(h2.hour_start) FROM hourly_area_stats h2 WHERE h2.area_id = h.area_id);

-- ---------------------------------------------------------------------
-- VIEWS FOR THE AI (read only, no personal or login data, only air quality facts)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ai_hourly AS
SELECT h.area_id,
 h.hour_start,  TRUNC(h.hour_start)  AS report_date, EXTRACT(HOUR FROM h.hour_start)  AS local_hour,
 TO_CHAR(h.hour_start, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH')  AS weekday, h.avg_pm25, h.reading_count, h.confidence,
  c.category_name, c.alert_level
  FROM hourly_area_stats h
  JOIN aqi_categories c ON c.category_id = h.category_id;

CREATE OR REPLACE VIEW v_ai_daily AS
SELECT TRUNC(reading_time_local)   AS report_date,
   COUNT(*)   AS readings,
   ROUND(AVG(pm25), 1)    AS avg_pm25,
     MAX(pm25)   AS max_pm25,
    ROUND(100 * AVG(CASE WHEN pm25 > 15 THEN 1 ELSE 0 END), 1)      AS pct_above_who
  FROM air_readings
 GROUP BY TRUNC(reading_time_local);

CREATE OR REPLACE VIEW v_ai_areas AS
SELECT area_id, center_lat, center_lon FROM grid_areas;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT a.alert_id, a.area_id, c.category_name, a.avg_pm25, a.status, a.source, a.created_at, a.handled_at
  FROM alerts a
  JOIN aqi_categories c ON c.category_id = a.category_id;

CREATE OR REPLACE VIEW v_ai_rejects AS
SELECT reason_code, rows_rejected, pct_of_rows_read FROM v_q4_rejects_by_reason;

CREATE OR REPLACE VIEW v_ai_levels AS
SELECT alert_level, category_name, pm25_min, range_text, health_advice FROM aqi_categories;


