-- PHDS ANALYTICAL REPORTS
-- Public Health Disease Surveillance System

SET SERVEROUTPUT ON;

-- ==========================================
-- REPORT 1: DATABASE OVERVIEW
-- ==========================================

SELECT 'Countries' AS category, COUNT(*) AS total
FROM countries

UNION ALL

SELECT 'Diseases', COUNT(*)
FROM diseases

UNION ALL

SELECT 'Districts', COUNT(*)
FROM districts

UNION ALL

SELECT 'Health Facilities', COUNT(*)
FROM health_facilities

UNION ALL

SELECT 'Surveillance Records', COUNT(*)
FROM surveillance_records

UNION ALL

SELECT 'Outbreak Alerts', COUNT(*)
FROM outbreak_alerts;


-- ==========================================
-- REPORT 2: TOP 10 DISEASES IN RWANDA
-- IDSR suspected cases
-- ==========================================

SELECT
    disease_name,
    total_records,
    total_cases,
    average_cases,
    highest_reported_cases
FROM vw_country_disease_summary
WHERE country_code = 'RW'
  AND batch_id = 2
ORDER BY total_cases DESC NULLS LAST
FETCH FIRST 10 ROWS ONLY;


-- ==========================================
-- REPORT 3: RWANDA MALARIA YEARLY TRENDS
-- ==========================================

SELECT
    report_year,
    disease_name,
    total_cases,
    average_cases,
    peak_cases
FROM vw_yearly_disease_trends
WHERE country_code = 'RW'
  AND batch_id = 2
  AND UPPER(disease_name) = 'MALARIA'
ORDER BY report_year;


-- ==========================================
-- REPORT 4: MONTHLY MALARIA TRENDS
-- ==========================================

SELECT
    report_year,
    report_month,
    total_cases,
    average_cases,
    peak_cases
FROM vw_monthly_disease_trends
WHERE country_code = 'RW'
  AND batch_id = 2
  AND UPPER(disease_name) = 'MALARIA'
  AND report_year = 2025
ORDER BY report_month;


-- ==========================================
-- REPORT 5: SEASONAL MALARIA ANALYSIS
-- ==========================================

SELECT
    report_year,
    season,
    total_records,
    records_with_cases,
    total_cases,
    average_cases,
    peak_cases
FROM vw_seasonal_disease
WHERE country_code = 'RW'
  AND batch_id = 2
  AND UPPER(disease_name) = 'MALARIA'
ORDER BY report_year, season;


-- ==========================================
-- REPORT 6: HEALTH FACILITY DISTRIBUTION
-- ==========================================

SELECT
    district_name,
    SUM(total_facilities) AS total_facilities,
    SUM(active_facilities) AS active_facilities
FROM vw_facility_distribution
WHERE country_code = 'RW'
GROUP BY district_name
ORDER BY total_facilities DESC;


-- ==========================================
-- REPORT 7: HEALTH FACILITIES BY TYPE
-- ==========================================

SELECT
    facility_type,
    SUM(total_facilities) AS total_facilities
FROM vw_facility_distribution
WHERE country_code = 'RW'
GROUP BY facility_type
ORDER BY total_facilities DESC;


-- ==========================================
-- REPORT 8: OUTBREAK ALERT DISTRIBUTION
-- ==========================================

SELECT
    alert_source,
    alert_level,
    COUNT(*) AS total_alerts
FROM vw_outbreak_analysis
GROUP BY alert_source, alert_level
ORDER BY alert_source, total_alerts DESC;


-- ==========================================
-- REPORT 9: RWANDA HISTORICAL BASELINE ALERTS
-- ==========================================

SELECT
    disease_name,
    COUNT(*) AS total_alerts,
    MAX(observed_cases) AS highest_cases
FROM vw_outbreak_analysis
WHERE country_code = 'RW'
  AND alert_source = 'HISTORICAL BASELINE'
GROUP BY disease_name
ORDER BY total_alerts DESC
FETCH FIRST 10 ROWS ONLY;


-- ==========================================
-- REPORT 10: RWANDA COVID-19 SUMMARY
-- ==========================================

SELECT
    country_name,
    disease_name,
    total_cases,
    total_deaths,
    records_with_cases,
    records_with_deaths,
    case_fatality_rate
FROM vw_country_disease_summary
WHERE country_code = 'RW'
  AND batch_id = 1;


-- ==========================================
-- REPORT 11: WEEKLY REPORTING PERFORMANCE
-- ==========================================

SELECT
    facility_name,
    district_name,
    total_reports,
    verified_reports,
    pending_reports,
    late_reports,
    late_reporting_rate,
    average_reporting_delay
FROM vw_weekly_report_performance
WHERE country_code = 'RW'
ORDER BY average_reporting_delay DESC NULLS LAST;


-- ==========================================
-- REPORT 12: FACILITY CASE FATALITY RANKING
-- ==========================================

SELECT
    facility_name,
    facility_type,
    disease_name,
    confirmed_cases,
    total_deaths,
    case_fatality_rate
FROM vw_facility_health_outcomes
WHERE country_code = 'RW'
  AND confirmed_cases > 0
ORDER BY case_fatality_rate DESC NULLS LAST
FETCH FIRST 10 ROWS ONLY;


-- ==========================================
-- REPORT 13: RECOVERY RATE BY FACILITY TYPE
-- ==========================================

SELECT
    facility_type,
    disease_name,
    SUM(confirmed_cases) AS confirmed_cases,
    SUM(recovered_cases) AS recovered_cases,
    SUM(total_deaths) AS total_deaths,
    ROUND(
        100 * SUM(recovered_cases)
        / NULLIF(SUM(confirmed_cases), 0), 2
    ) AS recovery_rate,
    ROUND(
        100 * SUM(total_deaths)
        / NULLIF(SUM(confirmed_cases), 0), 2
    ) AS case_fatality_rate
FROM vw_facility_health_outcomes
WHERE country_code = 'RW'
GROUP BY facility_type, disease_name
ORDER BY recovery_rate DESC NULLS LAST;


-- ==========================================
-- REPORT 14: DATA COMPLETENESS
-- ==========================================

SELECT
    batch_id,
    case_type,
    COUNT(*) AS total_records,
    COUNT(cases) AS available_case_records,
    COUNT(*) - COUNT(cases) AS missing_case_records,
    COUNT(deaths) AS available_death_records,
    COUNT(*) - COUNT(deaths) AS missing_death_records,
    ROUND(
        100 * COUNT(cases) / COUNT(*), 2
    ) AS case_data_completeness
FROM vw_disease_surveillance
GROUP BY batch_id, case_type
ORDER BY batch_id;