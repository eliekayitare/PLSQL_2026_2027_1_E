-- Answers to the proposal questions using the loaded UCDP subset.
-- Run after 11_reporting_views.sql and 14_regional_reporting.sql.
-- Fatalities are recorded estimates, not verified individual counts.
SET PAGESIZE 100
SET LINESIZE 200
COLUMN country_name FORMAT A20
COLUMN region FORMAT A35

PROMPT 1. Incident counts by country and year
SELECT country_name, event_year, event_count FROM v_country_year
ORDER BY country_name, event_year;

PROMPT 2. Regions with highest recorded civilian fatality estimates
SELECT country_name, region, event_count, civilian_deaths FROM v_location_harm
ORDER BY civilian_deaths DESC, country_name, region FETCH FIRST 20 ROWS ONLY;

PROMPT 3. Civilian fatality estimates by year across selected countries
SELECT event_year, SUM(civilian_deaths) AS civilian_deaths
FROM v_country_year GROUP BY event_year ORDER BY event_year;

PROMPT 4. Incident counts by recorded violence category
SELECT violence_type, SUM(event_count) AS event_count
FROM v_violence_summary GROUP BY violence_type ORDER BY violence_type;

PROMPT 5. Created country-month alerts
SELECT country_name, alert_month, event_count, threshold_value, status
FROM v_alert_summary ORDER BY alert_month, country_name;

PROMPT 5 continued. Regions crossing their configured alert threshold
SELECT country_name, region_name, alert_month, event_count, baseline_average,
       minimum_events, baseline_multiplier, status
FROM v_regional_alert_summary ORDER BY alert_month, country_name, region_name;
