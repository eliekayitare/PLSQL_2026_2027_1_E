-- Run after importing the prepared CSV into GED_STAGING.
SELECT country_id, country_name FROM countries ORDER BY country_name;

SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT source_event_id) AS distinct_event_ids
FROM ged_staging;

SELECT SUBSTR(country, 1, 30) AS country, COUNT(*) AS event_count
FROM ged_staging
GROUP BY country
ORDER BY country;
