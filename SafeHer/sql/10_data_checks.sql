-- ====================================================================================
-- SafeHer | 10_data_checks.sql
-- PURPOSE: Looks at the clean data to see which indicators have the most real values.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ====================================================================================

-- CHECK 1: which indicators have the most real values?
SELECT i.topic,
       v.series_code,
       COUNT(*)                       AS real_values,
       COUNT(DISTINCT v.country_code) AS countries
FROM   indicator_values v
JOIN   indicators i ON i.series_code = v.series_code
GROUP  BY i.topic, v.series_code
ORDER  BY real_values DESC
FETCH FIRST 10 ROWS ONLY;

-- CHECK 2: which country and indicator pairs have at least 4 years of data?
SELECT country_code, series_code, COUNT(*) AS years_with_data
FROM   indicator_values
GROUP  BY country_code, series_code
HAVING COUNT(*) >= 4
ORDER  BY years_with_data DESC
FETCH FIRST 10 ROWS ONLY;

-- CHECK 3: how many country and indicator pairs have at least 3 years?
SELECT COUNT(*) AS pairs_with_3_or_more_years
FROM  (SELECT country_code, series_code
       FROM   indicator_values
       GROUP  BY country_code, series_code
       HAVING COUNT(*) >= 3);