-- =====================================================================
-- 09_views.sql  (run as RSAMS)
-- V_COLLISION_FACTS : one labelled row per collision (internal analysis)
-- V_AI_*            : READ-ONLY, AGGREGATED views. They are the ONLY
--                     objects the chatbot account RSAMS_AI can see.
--                     No collision IDs, coordinates, LSOA codes, user
--                     names or vehicle make/model are exposed.
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_label (p_field IN VARCHAR2, p_code IN NUMBER) RETURN VARCHAR2
  RESULT_CACHE
IS
  l_label lookup_codes.label%TYPE;
BEGIN
  IF p_code IS NULL THEN RETURN 'Unknown / missing'; END IF;
  SELECT label INTO l_label FROM lookup_codes WHERE field_name = p_field AND code = p_code;
  RETURN l_label;
EXCEPTION WHEN NO_DATA_FOUND THEN
  RETURN 'Code ' || p_code;
END fn_label;
/

CREATE OR REPLACE VIEW v_collision_facts AS
SELECT c.collision_index,
       c.collision_date,
       c.collision_month,
       TO_CHAR(c.collision_date, 'Mon', 'NLS_DATE_LANGUAGE=ENGLISH')            AS month_name,
       c.day_of_week,
       DECODE(c.day_of_week, 1,'Sunday',2,'Monday',3,'Tuesday',4,'Wednesday',
                             5,'Thursday',6,'Friday',7,'Saturday')               AS day_name,
       c.hour_of_day,
       c.is_weekend,
       c.is_dark,
       c.police_force_code,
       f.force_name                                                              AS police_force,
       f.nation,
       c.la_code,
       NVL(la.la_name, 'Unknown')                                                AS local_authority,
       c.severity_code,
       s.severity_name                                                           AS collision_severity,
       c.number_of_vehicles,
       c.number_of_casualties,
       NVL(rt.road_type_name, 'Unknown / missing')                               AS road_type,
       c.speed_limit,
       NVL(lc.light_name, 'Unknown / missing')                                   AS light_condition,
       NVL(w.weather_name, 'Unknown / missing')                                  AS weather,
       NVL(rs.surface_name, 'Unknown / missing')                                 AS road_surface,
       NVL(l_ur.label, 'Unknown / missing')                                      AS urban_rural,
       NVL(l_jd.label, 'Unknown / missing')                                      AS junction_detail,
       NVL(l_jc.label, 'Unknown / missing')                                      AS junction_control,
       NVL(l_ch.label, 'Unknown / missing')                                      AS carriageway_hazard,
       NVL(l_sc.label, 'Unknown / missing')                                      AS special_conditions,
       c.latitude, c.longitude,
       c.is_verified
  FROM collisions c
  JOIN police_forces f        ON f.police_force_code = c.police_force_code
  JOIN severity_levels s      ON s.severity_code     = c.severity_code
  LEFT JOIN local_authorities la  ON la.la_code         = c.la_code
  LEFT JOIN road_types rt         ON rt.road_type_code  = c.road_type_code
  LEFT JOIN light_conditions lc   ON lc.light_code      = c.light_code
  LEFT JOIN weather_conditions w  ON w.weather_code     = c.weather_code
  LEFT JOIN road_surfaces rs      ON rs.surface_code    = c.surface_code
  LEFT JOIN lookup_codes l_ur ON l_ur.field_name = 'urban_or_rural_area'        AND l_ur.code = c.urban_rural
  LEFT JOIN lookup_codes l_jd ON l_jd.field_name = 'junction_detail'            AND l_jd.code = c.junction_detail
  LEFT JOIN lookup_codes l_jc ON l_jc.field_name = 'junction_control'           AND l_jc.code = c.junction_control
  LEFT JOIN lookup_codes l_ch ON l_ch.field_name = 'carriageway_hazards'        AND l_ch.code = c.carriageway_hazards
  LEFT JOIN lookup_codes l_sc ON l_sc.field_name = 'special_conditions_at_site' AND l_sc.code = c.special_conditions;

-- ---------------------------------------------------------------------
-- AI VIEWS (all WITH READ ONLY)
-- ---------------------------------------------------------------------

-- Q1: where do collisions happen?
CREATE OR REPLACE VIEW v_ai_area_summary AS
SELECT police_force, nation, local_authority, urban_rural,
       COUNT(*)                                         AS collisions,
       SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal_collisions,
       SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious_collisions,
       SUM(CASE WHEN severity_code = 3 THEN 1 ELSE 0 END) AS slight_collisions,
       SUM(number_of_casualties)                        AS casualties,
       SUM(number_of_vehicles)                          AS vehicles_involved
  FROM v_collision_facts
 GROUP BY police_force, nation, local_authority, urban_rural
WITH READ ONLY;

-- Q2: when do collisions happen (month)?
CREATE OR REPLACE VIEW v_ai_monthly_trend AS
SELECT EXTRACT(YEAR FROM collision_date)                AS year,
       collision_month                                  AS month_number,
       month_name,
       police_force,
       COUNT(*)                                         AS collisions,
       SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal_collisions,
       SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious_collisions,
       SUM(number_of_casualties)                        AS casualties
  FROM v_collision_facts
 GROUP BY EXTRACT(YEAR FROM collision_date), collision_month, month_name, police_force
WITH READ ONLY;

-- day / hour patterns
CREATE OR REPLACE VIEW v_ai_time_patterns AS
SELECT day_of_week AS day_number, day_name, is_weekend, hour_of_day,
       COUNT(*)                                         AS collisions,
       SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal_collisions,
       SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious_collisions,
       SUM(number_of_casualties)                        AS casualties
  FROM v_collision_facts
 GROUP BY day_of_week, day_name, is_weekend, hour_of_day
WITH READ ONLY;

-- Q3 + Q6: road, light, weather and surface conditions
CREATE OR REPLACE VIEW v_ai_conditions AS
SELECT weather, road_surface, light_condition, road_type, speed_limit, urban_rural,
       COUNT(*)                                         AS collisions,
       SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal_collisions,
       SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious_collisions,
       SUM(CASE WHEN severity_code = 3 THEN 1 ELSE 0 END) AS slight_collisions,
       SUM(number_of_casualties)                        AS casualties
  FROM v_collision_facts
 GROUP BY weather, road_surface, light_condition, road_type, speed_limit, urban_rural
WITH READ ONLY;

-- Q3: site factors (junctions, hazards, special conditions)
CREATE OR REPLACE VIEW v_ai_site_factors AS
SELECT junction_detail, junction_control, carriageway_hazard, special_conditions,
       COUNT(*)                                         AS collisions,
       SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal_collisions,
       SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious_collisions
  FROM v_collision_facts
 GROUP BY junction_detail, junction_control, carriageway_hazard, special_conditions
WITH READ ONLY;

-- Q3 + Q4: vehicles and what they were doing
CREATE OR REPLACE VIEW v_ai_vehicle_involvement AS
SELECT vehicle_type, vehicle_group, manoeuvre, skidding_overturning, driver_sex, driver_age_band,
       collision_severity,
       COUNT(*)                        AS vehicles_involved,
       COUNT(DISTINCT collision_index) AS collisions
  FROM (SELECT v.collision_index,
               NVL(vt.vehicle_type_name, 'Unknown / missing') AS vehicle_type,
               NVL(vt.vehicle_group, 'Unknown')              AS vehicle_group,
               NVL(l_m.label, 'Unknown / missing')           AS manoeuvre,
               NVL(l_s.label, 'Unknown / missing')           AS skidding_overturning,
               NVL(l_x.label, 'Unknown / missing')           AS driver_sex,
               NVL(l_a.label, 'Unknown / missing')           AS driver_age_band,
               s.severity_name                               AS collision_severity
          FROM vehicles v
          JOIN collisions c        ON c.collision_index = v.collision_index
          JOIN severity_levels s   ON s.severity_code = c.severity_code
          LEFT JOIN vehicle_types vt ON vt.vehicle_type_code = v.vehicle_type_code
          LEFT JOIN lookup_codes l_m ON l_m.field_name = 'vehicle_manoeuvre'        AND l_m.code = v.vehicle_manoeuvre
          LEFT JOIN lookup_codes l_s ON l_s.field_name = 'skidding_and_overturning' AND l_s.code = v.skidding_overturning
          LEFT JOIN lookup_codes l_x ON l_x.field_name = 'sex_of_driver'            AND l_x.code = v.sex_of_driver
          LEFT JOIN lookup_codes l_a ON l_a.field_name = 'age_band_of_driver'       AND l_a.code = v.age_band_of_driver)
 GROUP BY vehicle_type, vehicle_group, manoeuvre, skidding_overturning, driver_sex, driver_age_band, collision_severity
WITH READ ONLY;

-- Q5: casualties by severity
CREATE OR REPLACE VIEW v_ai_casualty_summary AS
SELECT casualty_severity, casualty_class, casualty_type, sex, age_band, police_force,
       COUNT(*) AS casualties
  FROM (SELECT s.severity_name                     AS casualty_severity,
               NVL(l_c.label, 'Unknown / missing') AS casualty_class,
               NVL(l_t.label, 'Unknown / missing') AS casualty_type,
               NVL(l_x.label, 'Unknown / missing') AS sex,
               NVL(l_a.label, 'Unknown / missing') AS age_band,
               f.force_name                        AS police_force
          FROM casualties k
          JOIN severity_levels s ON s.severity_code = k.severity_code
          JOIN collisions c      ON c.collision_index = k.collision_index
          JOIN police_forces f   ON f.police_force_code = c.police_force_code
          LEFT JOIN lookup_codes l_c ON l_c.field_name = 'casualty_class'       AND l_c.code = k.casualty_class
          LEFT JOIN lookup_codes l_t ON l_t.field_name = 'casualty_type'        AND l_t.code = k.casualty_type
          LEFT JOIN lookup_codes l_x ON l_x.field_name = 'sex_of_casualty'      AND l_x.code = k.sex_of_casualty
          LEFT JOIN lookup_codes l_a ON l_a.field_name = 'age_band_of_casualty' AND l_a.code = k.age_band_of_casualty)
 GROUP BY casualty_severity, casualty_class, casualty_type, sex, age_band, police_force
WITH READ ONLY;

-- Prediction results: only the CHOSEN model's forecasts (the official forecast);
-- all three models stay visible in v_ai_model_comparison
CREATE OR REPLACE VIEW v_ai_forecasts AS
SELECT f.force_name AS police_force, p.target_metric, p.period_start AS week_start, p.period_end AS week_end,
       p.model_name, ROUND(p.predicted_value, 1) AS predicted_collisions,
       ROUND(p.threshold_value, 1) AS warning_threshold, p.exceeds_threshold
  FROM predictions p
  JOIN police_forces f ON f.police_force_code = p.police_force_code
  JOIN model_evaluations e ON e.model_name = p.model_name AND e.target_metric = p.target_metric
                          AND e.is_selected = 'Y'
WITH READ ONLY;

CREATE OR REPLACE VIEW v_ai_model_comparison AS
SELECT model_name, target_metric, test_period, mae, rmse, mape_pct, is_selected
  FROM model_evaluations
WITH READ ONLY;

CREATE OR REPLACE VIEW v_ai_risk_alerts AS
SELECT a.alert_type, a.alert_level, f.force_name AS police_force, a.message, a.status, a.created_at
  FROM risk_alerts a LEFT JOIN police_forces f ON f.police_force_code = a.police_force_code
 WHERE a.alert_type IN ('PREDICTION_THRESHOLD', 'FATAL_CASUALTY')
WITH READ ONLY;
