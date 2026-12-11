-- PHDS ANALYTICAL VIEWS

-- 1. Main disease surveillance view

CREATE OR REPLACE VIEW vw_disease_surveillance AS
SELECT
    s.record_id,
    c.country_id,
    c.country_code,
    c.country_name,
    c.region_name,
    d.disease_id,
    d.disease_name,
    s.batch_id,
    s.report_date,
    s.period_start_date,
    s.period_end_date,
    EXTRACT(YEAR FROM s.report_date) AS report_year,
    EXTRACT(MONTH FROM s.report_date) AS report_month,
    TO_CHAR(s.report_date, 'IW') AS epi_week,
    s.period_type,
    s.case_type,
    s.cases,
    s.deaths,
    CASE
        WHEN s.cases > 0
             AND s.deaths IS NOT NULL
        THEN ROUND((s.deaths / s.cases) * 100, 2)
        ELSE NULL
    END AS case_fatality_rate
FROM surveillance_records s
JOIN countries c
    ON s.country_id = c.country_id
JOIN diseases d
    ON s.disease_id = d.disease_id;

    -- 2. COUNTRY AND DISEASE SUMMARY

CREATE OR REPLACE VIEW vw_country_disease_summary AS
SELECT
    country_id,
    country_code,
    country_name,
    region_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type,
    COUNT(*) AS total_records,
    COUNT(cases) AS records_with_cases,
    COUNT(deaths) AS records_with_deaths,
    SUM(cases) AS total_cases,
    SUM(deaths) AS total_deaths,
    MIN(report_date) AS first_report_date,
    MAX(report_date) AS last_report_date,
    ROUND(AVG(cases), 2) AS average_cases,
    MAX(cases) AS highest_reported_cases,
    ROUND(
        100 * SUM(
            CASE WHEN cases IS NOT NULL
                 AND deaths IS NOT NULL
                 THEN deaths END
        ) / NULLIF(SUM(
            CASE WHEN cases IS NOT NULL
                 AND deaths IS NOT NULL
                 THEN cases END
        ), 0), 2
    ) AS case_fatality_rate
FROM vw_disease_surveillance
GROUP BY
    country_id,
    country_code,
    country_name,
    region_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type;


-- 3. MONTHLY DISEASE TRENDS

CREATE OR REPLACE VIEW vw_monthly_disease_trends AS
SELECT
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type,
    TRUNC(report_date, 'MM') AS month_start,
    report_year,
    report_month,
    COUNT(*) AS total_records,
    COUNT(cases) AS records_with_cases,
    SUM(cases) AS total_cases,
    SUM(deaths) AS total_deaths,
    ROUND(AVG(cases), 2) AS average_cases,
    MAX(cases) AS peak_cases
FROM vw_disease_surveillance
WHERE period_type IN ('DAILY', 'WEEKLY')
GROUP BY
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type,
    TRUNC(report_date, 'MM'),
    report_year,
    report_month;


-- 4. YEARLY DISEASE TRENDS

CREATE OR REPLACE VIEW vw_yearly_disease_trends AS
SELECT
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type,
    report_year,
    COUNT(*) AS total_records,
    COUNT(cases) AS records_with_cases,
    SUM(cases) AS total_cases,
    SUM(deaths) AS total_deaths,
    ROUND(AVG(cases), 2) AS average_cases,
    MAX(cases) AS peak_cases
FROM vw_disease_surveillance
WHERE period_type IN ('DAILY', 'WEEKLY')
GROUP BY
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type,
    report_year;


-- 5. SEASONAL DISEASE ANALYSIS
-- Approximate Rwanda wet and dry seasons

CREATE OR REPLACE VIEW vw_seasonal_disease AS
SELECT
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type,
    report_year,
    CASE
        WHEN report_month IN (3, 4, 5, 9, 10, 11)
        THEN 'WET'
        ELSE 'DRY'
    END AS season,
    COUNT(*) AS total_records,
    COUNT(cases) AS records_with_cases,
    SUM(cases) AS total_cases,
    SUM(deaths) AS total_deaths,
    ROUND(AVG(cases), 2) AS average_cases,
    MAX(cases) AS peak_cases
FROM vw_disease_surveillance
WHERE country_code = 'RW'
  AND period_type IN ('DAILY', 'WEEKLY')
GROUP BY
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    batch_id,
    period_type,
    case_type,
    report_year,
    CASE
        WHEN report_month IN (3, 4, 5, 9, 10, 11)
        THEN 'WET'
        ELSE 'DRY'
    END;


-- 6. HEALTH FACILITY DISTRIBUTION

CREATE OR REPLACE VIEW vw_facility_distribution AS
SELECT
    c.country_id,
    c.country_code,
    c.country_name,
    c.region_name,
    d.district_id,
    NVL(d.district_name, 'UNKNOWN') AS district_name,
    ft.type_name AS facility_type,
    NVL(f.ownership, 'UNKNOWN') AS ownership,
    COUNT(*) AS total_facilities,
    SUM(
        CASE WHEN f.status = 'ACTIVE'
        THEN 1 ELSE 0 END
    ) AS active_facilities,
    SUM(
        CASE WHEN f.status = 'INACTIVE'
        THEN 1 ELSE 0 END
    ) AS inactive_facilities
FROM health_facilities f
JOIN countries c
    ON f.country_id = c.country_id
LEFT JOIN districts d
    ON f.district_id = d.district_id
JOIN facility_types ft
    ON f.facility_type_id = ft.facility_type_id
GROUP BY
    c.country_id,
    c.country_code,
    c.country_name,
    c.region_name,
    d.district_id,
    NVL(d.district_name, 'UNKNOWN'),
    ft.type_name,
    NVL(f.ownership, 'UNKNOWN');


-- 7. OUTBREAK ALERT ANALYSIS

CREATE OR REPLACE VIEW vw_outbreak_analysis AS
SELECT
    a.alert_id,
    c.country_id,
    c.country_code,
    c.country_name,
    c.region_name,
    d.disease_id,
    d.disease_name,
    a.facility_id,
    f.facility_name,
    a.report_id,
    a.alert_date,
    a.alert_level,
    a.observed_cases,
    a.threshold_cases,
    a.description,
    a.status,
    a.resolved_at,
    CASE
        WHEN a.report_id IS NOT NULL
        THEN 'FACILITY INVESTIGATION'
        WHEN a.description LIKE
             'Historical IDSR baseline alert%'
        THEN 'HISTORICAL BASELINE'
        WHEN a.description LIKE
             'Historical demonstration alert%'
        THEN 'HISTORICAL DEMONSTRATION'
        ELSE 'OTHER'
    END AS alert_source,
    ROUND(
        100 * (a.observed_cases - a.threshold_cases)
        / NULLIF(a.threshold_cases, 0), 2
    ) AS percentage_above_threshold
FROM outbreak_alerts a
JOIN countries c
    ON a.country_id = c.country_id
JOIN diseases d
    ON a.disease_id = d.disease_id
LEFT JOIN health_facilities f
    ON a.facility_id = f.facility_id;


-- 8. WEEKLY REPORTING PERFORMANCE

CREATE OR REPLACE VIEW vw_weekly_report_performance AS
SELECT
    c.country_code,
    c.country_name,
    d.district_name,
    f.facility_id,
    f.facility_name,
    COUNT(*) AS total_reports,
    SUM(
        CASE WHEN w.status = 'VERIFIED'
        THEN 1 ELSE 0 END
    ) AS verified_reports,
    SUM(
        CASE WHEN w.status = 'PENDING'
        THEN 1 ELSE 0 END
    ) AS pending_reports,
    SUM(
        CASE WHEN w.status = 'REJECTED'
        THEN 1 ELSE 0 END
    ) AS rejected_reports,
    SUM(
        CASE WHEN w.late_submission = 'YES'
        THEN 1 ELSE 0 END
    ) AS late_reports,
    ROUND(
        100 * SUM(
            CASE WHEN w.late_submission = 'YES'
            THEN 1 ELSE 0 END
        ) / NULLIF(COUNT(*), 0), 2
    ) AS late_reporting_rate,
    ROUND(
        AVG(
            GREATEST(
                CAST(w.submitted_at AS DATE)
                - (w.week_start + 7), 0
            )
        ), 2
    ) AS average_reporting_delay
FROM weekly_reports w
JOIN health_facilities f
    ON w.facility_id = f.facility_id
JOIN countries c
    ON f.country_id = c.country_id
LEFT JOIN districts d
    ON f.district_id = d.district_id
GROUP BY
    c.country_code,
    c.country_name,
    d.district_name,
    f.facility_id,
    f.facility_name;


-- 9. FACILITY RECOVERY AND FATALITY ANALYSIS

CREATE OR REPLACE VIEW vw_facility_health_outcomes AS
SELECT
    c.country_code,
    c.country_name,
    dt.district_name,
    f.facility_id,
    f.facility_name,
    ft.type_name AS facility_type,
    d.disease_id,
    d.disease_name,
    COUNT(*) AS verified_reports,
    SUM(w.suspected_cases) AS suspected_cases,
    SUM(w.confirmed_cases) AS confirmed_cases,
    SUM(w.recovered_cases) AS recovered_cases,
    SUM(w.deaths) AS total_deaths,
    ROUND(
        100 * SUM(w.recovered_cases)
        / NULLIF(SUM(w.confirmed_cases), 0), 2
    ) AS recovery_rate,
    ROUND(
        100 * SUM(w.deaths)
        / NULLIF(SUM(w.confirmed_cases), 0), 2
    ) AS case_fatality_rate
FROM weekly_reports w
JOIN health_facilities f
    ON w.facility_id = f.facility_id
JOIN countries c
    ON f.country_id = c.country_id
JOIN diseases d
    ON w.disease_id = d.disease_id
JOIN facility_types ft
    ON f.facility_type_id = ft.facility_type_id
LEFT JOIN districts dt
    ON f.district_id = dt.district_id
WHERE w.status = 'VERIFIED'
GROUP BY
    c.country_code,
    c.country_name,
    dt.district_name,
    f.facility_id,
    f.facility_name,
    ft.type_name,
    d.disease_id,
    d.disease_name;

    -- ==========================================
-- AI READ-ONLY DATA VIEWS
-- ==========================================

-- 1. System statistics

CREATE OR REPLACE VIEW vw_ai_system_stats AS
SELECT 'Countries' AS category,
       COUNT(*) AS total
FROM countries

UNION ALL

SELECT 'Diseases', COUNT(*)
FROM diseases

UNION ALL

SELECT 'Health Facilities', COUNT(*)
FROM health_facilities

UNION ALL

SELECT 'Surveillance Records', COUNT(*)
FROM surveillance_records

UNION ALL

SELECT 'Outbreak Alerts', COUNT(*)
FROM outbreak_alerts

UNION ALL

SELECT 'Disease Forecasts', COUNT(*)
FROM disease_forecasts

WITH READ ONLY;


-- 2. Country directory

CREATE OR REPLACE VIEW vw_ai_countries AS
SELECT country_id,
       country_code,
       country_name
FROM countries
WITH READ ONLY;


-- 3. Disease directory

CREATE OR REPLACE VIEW vw_ai_diseases AS
SELECT disease_id,
       disease_name
FROM diseases
WITH READ ONLY;


-- 4. Disease statistics

CREATE OR REPLACE VIEW vw_ai_disease_stats AS
SELECT
    country_name,
    disease_name,
    batch_id,
    case_type,
    SUM(cases) AS total_cases,
    SUM(deaths) AS total_deaths,
    MIN(report_date) AS first_report,
    MAX(report_date) AS last_report
FROM vw_disease_surveillance
GROUP BY
    country_name,
    disease_name,
    batch_id,
    case_type
WITH READ ONLY;


-- 5. Health facility statistics

CREATE OR REPLACE VIEW vw_ai_facility_stats AS
SELECT
    c.country_name,
    t.type_name AS facility_type,
    h.status AS facility_status,
    COUNT(*) AS total_facilities
FROM health_facilities h
JOIN countries c
    ON h.country_id = c.country_id
JOIN facility_types t
    ON h.facility_type_id = t.facility_type_id
GROUP BY
    c.country_name,
    t.type_name,
    h.status
WITH READ ONLY;


-- 6. Country statistics

CREATE OR REPLACE VIEW vw_ai_country_stats AS
SELECT
    c.country_name,
    COUNT(s.record_id) AS surveillance_records,
    COUNT(DISTINCT s.disease_id) AS diseases
FROM countries c
LEFT JOIN surveillance_records s
    ON c.country_id = s.country_id
GROUP BY c.country_name
WITH READ ONLY;


-- 7. Forecasting information

CREATE OR REPLACE VIEW vw_ai_forecast_stats AS
SELECT
    country_name,
    disease_name,
    forecast_date,
    predicted_cases,
    model_name,
    forecast_status
FROM vw_disease_forecasts
WITH READ ONLY;


-- 8. Historical outbreak statistics

CREATE OR REPLACE VIEW vw_ai_outbreak_stats AS
SELECT
    c.country_name,
    d.disease_name,
    a.alert_level,
    a.status,
    COUNT(*) AS total_alerts
FROM outbreak_alerts a
JOIN countries c
    ON a.country_id = c.country_id
JOIN diseases d
    ON a.disease_id = d.disease_id
GROUP BY
    c.country_name,
    d.disease_name,
    a.alert_level,
    a.status
WITH READ ONLY;


-- Verify AI views

SELECT view_name, read_only
FROM user_views
WHERE view_name LIKE 'VW_AI_%'
ORDER BY view_name;


SELECT *
FROM vw_ai_system_stats;

COMMIT;