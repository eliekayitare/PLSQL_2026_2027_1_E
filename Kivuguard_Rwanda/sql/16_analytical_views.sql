-- 1. District weather summary

CREATE OR REPLACE VIEW vw_district_weather AS
SELECT
    d.district_id,
    d.district_name,
    COUNT(*) AS total_records,
    ROUND(AVG(w.temperature_2m), 2) AS avg_temperature,
    ROUND(AVG(w.wind_speed_10m), 2) AS avg_wind,
    ROUND(MAX(w.wind_gusts_10m), 2) AS max_gust,
    ROUND(SUM(w.rain), 2) AS total_rain
FROM historical_weather w
JOIN districts d
    ON w.district_id = d.district_id
GROUP BY d.district_id, d.district_name;


-- 2. Monthly weather analysis

CREATE OR REPLACE VIEW vw_monthly_weather AS
SELECT
    d.district_name,
    EXTRACT(YEAR FROM w.observation_time) AS year_no,
    EXTRACT(MONTH FROM w.observation_time) AS month_no,
    COUNT(*) AS total_records,
    ROUND(AVG(w.temperature_2m), 2) AS avg_temperature,
    ROUND(AVG(w.wind_speed_10m), 2) AS avg_wind,
    ROUND(MAX(w.wind_gusts_10m), 2) AS max_gust,
    ROUND(SUM(w.rain), 2) AS total_rain
FROM historical_weather w
JOIN districts d
    ON w.district_id = d.district_id
GROUP BY
    d.district_name,
    EXTRACT(YEAR FROM w.observation_time),
    EXTRACT(MONTH FROM w.observation_time);


-- 3. Annual weather trends

CREATE OR REPLACE VIEW vw_annual_weather AS
SELECT
    d.district_name,
    EXTRACT(YEAR FROM w.observation_time) AS year_no,
    ROUND(AVG(w.temperature_2m), 2) AS avg_temperature,
    ROUND(AVG(w.wind_speed_10m), 2) AS avg_wind,
    ROUND(MAX(w.wind_gusts_10m), 2) AS max_gust,
    ROUND(SUM(w.rain), 2) AS total_rain
FROM historical_weather w
JOIN districts d
    ON w.district_id = d.district_id
GROUP BY
    d.district_name,
    EXTRACT(YEAR FROM w.observation_time);


-- 4. Demonstration weather threshold analysis

CREATE OR REPLACE VIEW vw_weather_risk_summary AS
SELECT
    d.district_name,
    COUNT(*) AS total_observations,

    SUM(CASE
        WHEN w.wind_gusts_10m >= 45
        THEN 1 ELSE 0
    END) AS high_gust_observations,

    SUM(CASE
        WHEN w.rain >= 25
        THEN 1 ELSE 0
    END) AS high_rain_observations,

    SUM(CASE
        WHEN w.wind_gusts_10m >= 45
          OR w.rain >= 25
        THEN 1 ELSE 0
    END) AS threshold_exceedances,

    'DEMONSTRATION THRESHOLDS ONLY' AS threshold_basis

FROM historical_weather w
JOIN districts d
    ON w.district_id = d.district_id
GROUP BY d.district_name;


-- 5. Historical methane depth profile

CREATE OR REPLACE VIEW vw_methane_profile AS
SELECT
    depth_m,
    pch4_mbar,
    ch4_mmol_l,
    ch4_percentage,
    source_name,
    source_url
FROM methane_readings;


-- 6. Methane concentration by depth band

CREATE OR REPLACE VIEW vw_methane_depth_summary AS
SELECT
    FLOOR(depth_m / 25) * 25 AS depth_band_start,
    FLOOR(depth_m / 25) * 25 + 25 AS depth_band_end,
    COUNT(*) AS total_readings,
    ROUND(AVG(ch4_mmol_l), 6) AS avg_methane,
    ROUND(MAX(ch4_mmol_l), 6) AS max_methane
FROM methane_readings
GROUP BY FLOOR(depth_m / 25);


-- 7. Published illegal fishing statistics

CREATE OR REPLACE VIEW vw_enforcement_statistics AS
SELECT
    geographic_scope,
    period_label,
    metric_name,
    metric_value,
    unit,
    value_qualifier,
    source_name,
    source_url
FROM enforcement_statistics;


-- 8. Annual fish production

CREATE OR REPLACE VIEW vw_fish_production AS
SELECT
    geographic_scope,
    period_label,
    production_tonnes,
    value_qualifier,
    CASE
        WHEN INSTR(period_label, '/') > 0
        THEN 'FINANCIAL_YEAR'
        ELSE 'CALENDAR_YEAR'
    END AS period_type,
    source_name,
    source_url
FROM fish_production
WHERE geographic_scope IN (
    'Lake Kivu - Rwanda',
    'Rwanda national'
);


-- 9. Monthly sardine collection

CREATE OR REPLACE VIEW vw_sardine_collection AS
SELECT
    period_label,
    geographic_scope,
    production_tonnes AS tonnes_per_month,
    source_name,
    source_url
FROM fish_production
WHERE geographic_scope = 'Kibuye Fishing Project';


-- 10. Public dataset summary

CREATE OR REPLACE VIEW vw_dataset_summary AS

SELECT 'Historical weather' AS dataset_name,
       COUNT(*) AS total_records
FROM historical_weather

UNION ALL

SELECT 'Methane measurements', COUNT(*)
FROM methane_readings

UNION ALL

SELECT 'Enforcement statistics', COUNT(*)
FROM enforcement_statistics

UNION ALL

SELECT 'Fish production', COUNT(*)
FROM fish_production;

--read-only analytical access
GRANT SELECT ON vw_district_weather TO KIVUGUARD_APP;
GRANT SELECT ON vw_monthly_weather TO KIVUGUARD_APP;
GRANT SELECT ON vw_annual_weather TO KIVUGUARD_APP;
GRANT SELECT ON vw_weather_risk_summary TO KIVUGUARD_APP;
GRANT SELECT ON vw_methane_profile TO KIVUGUARD_APP;
GRANT SELECT ON vw_methane_depth_summary TO KIVUGUARD_APP;
GRANT SELECT ON vw_enforcement_statistics TO KIVUGUARD_APP;
GRANT SELECT ON vw_fish_production TO KIVUGUARD_APP;
GRANT SELECT ON vw_sardine_collection TO KIVUGUARD_APP;
GRANT SELECT ON vw_dataset_summary TO KIVUGUARD_APP;