-- =====================================================================
-- 12_area_names.sql       
-- Adds place names: a SECTORS table (from the official NISR boundaries), a link from every
-- grid area to its sector, and new versions of the views that now show names.
-- Source of the boundaries: NISR, "Rwanda - Subnational Administrative Boundaries", Humanitarian Data Exchange.
-- Method: the centre point of each tile is matched to the sector polygon that contains it.
-- =====================================================================

CREATE TABLE sectors (
  sector_code    VARCHAR2(10) CONSTRAINT pk_sectors PRIMARY KEY,
  sector_name    VARCHAR2(60) NOT NULL,
  district_name  VARCHAR2(60) NOT NULL,
  province_name  VARCHAR2(60) NOT NULL
);

ALTER TABLE grid_areas ADD (sector_code VARCHAR2(10) CONSTRAINT fk_areas_sector REFERENCES sectors (sector_code));

-- ---------------- views, now with place names ----------------
CREATE OR REPLACE VIEW v_q1_area_pollution AS
SELECT r.area_id,
 s.sector_name,
  s.district_name,
  a.center_lat,
  a.center_lon,
    COUNT(*)  AS readings,
  ROUND(AVG(r.pm25), 1)    AS avg_pm25,
       ROUND(100 * AVG(CASE WHEN r.pm25 > 15 THEN 1 ELSE 0 END), 1)  AS pct_above_who
  FROM air_readings r
  JOIN grid_areas a   ON a.area_id  = r.area_id
  LEFT JOIN sectors s ON s.sector_code = a.sector_code
 GROUP BY r.area_id, s.sector_name, s.district_name, a.center_lat, a.center_lon;


CREATE OR REPLACE VIEW v_q1_sector_pollution AS
SELECT s.sector_name,
s.district_name,
 COUNT(*)   AS readings,
COUNT(DISTINCT r.area_id)   AS areas,
 ROUND(AVG(r.pm25), 1)   AS avg_pm25,
 ROUND(100 * AVG(CASE WHEN r.pm25 > 15 THEN 1 ELSE 0 END), 1)  AS pct_above_who
  FROM air_readings r
  JOIN grid_areas a ON a.area_id     = r.area_id
  JOIN sectors s    ON s.sector_code = a.sector_code
 GROUP BY s.sector_name, s.district_name;

CREATE OR REPLACE VIEW v_q5_alert_areas AS
SELECT h.area_id,
  s.sector_name,
   s.district_name,
  COUNT(*)   AS alert_level_hours,
   ROUND(AVG(h.avg_pm25), 1) AS avg_pm25_in_those_hours
  FROM hourly_area_stats h
  JOIN aqi_categories c ON c.category_id = h.category_id
  JOIN grid_areas a     ON a.area_id     = h.area_id
  LEFT JOIN sectors s   ON s.sector_code = a.sector_code
 WHERE h.confidence = 'NORMAL' AND c.alert_level >= 4
 GROUP BY h.area_id, s.sector_name, s.district_name;

CREATE OR REPLACE VIEW v_q6_latest_advice AS
SELECT h.area_id, s.sector_name, s.district_name, a.center_lat, a.center_lon,
       h.hour_start, h.avg_pm25, c.category_name, c.health_advice
  FROM hourly_area_stats h
  JOIN aqi_categories c ON c.category_id = h.category_id
  JOIN grid_areas a     ON a.area_id     = h.area_id
  LEFT JOIN sectors s   ON s.sector_code = a.sector_code
 WHERE h.hour_start = (SELECT MAX(h2.hour_start) FROM hourly_area_stats h2 WHERE h2.area_id = h.area_id);

-- ---------------- views for the AI ----------------
CREATE OR REPLACE VIEW v_ai_areas AS
SELECT a.area_id, s.sector_name, s.district_name, a.center_lat, a.center_lon
  FROM grid_areas a
  LEFT JOIN sectors s ON s.sector_code = a.sector_code;

CREATE OR REPLACE VIEW v_ai_hourly AS
SELECT h.area_id, s.sector_name, s.district_name, h.hour_start, TRUNC(h.hour_start)   AS report_date,  EXTRACT(HOUR FROM h.hour_start) AS local_hour,
TO_CHAR(h.hour_start, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS weekday, h.avg_pm25, h.reading_count, h.confidence, c.category_name, c.alert_level
  FROM hourly_area_stats h
  JOIN aqi_categories c ON c.category_id = h.category_id
  JOIN grid_areas a     ON a.area_id     = h.area_id
  LEFT JOIN sectors s   ON s.sector_code = a.sector_code;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT al.alert_id, al.area_id, s.sector_name, s.district_name, c.category_name,
       al.avg_pm25, al.status, al.source, al.created_at, al.handled_at
  FROM alerts al
  JOIN aqi_categories c ON c.category_id = al.category_id
  JOIN grid_areas a     ON a.area_id     = al.area_id
  LEFT JOIN sectors s   ON s.sector_code = a.sector_code;

