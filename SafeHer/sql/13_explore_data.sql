-- ======================================================================================================================
-- SafeHer | 13_explore_data.sql
-- PURPOSE: Look at the loaded World Bank data to choose the best series for the charts, findings and prediction.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================

-- 1. Which series have the most values? 
SELECT i.series_code, SUBSTR(i.series_name, 1, 70) AS series_name,
       COUNT(*) AS how_many_values,
       COUNT(DISTINCT v.country_code) AS countries,
       MIN(v.year_no) AS first_year, MAX(v.year_no) AS last_year
FROM indicator_values v
JOIN indicators i ON i.series_code = v.series_code
WHERE v.value_num IS NOT NULL
GROUP BY i.series_code, i.series_name
ORDER BY how_many_values DESC
FETCH FIRST 15 ROWS ONLY;

-- 2. How many values per topic?
SELECT i.topic, COUNT(*) AS how_many_values
FROM indicator_values v
JOIN indicators i ON i.series_code = v.series_code
WHERE v.value_num IS NOT NULL
GROUP BY i.topic
ORDER BY how_many_values DESC;

-- 3. What do we have for Rwanda?
SELECT i.series_code, SUBSTR(i.series_name, 1, 70) AS series_name,
       v.year_no, v.value_num
FROM indicator_values v
JOIN indicators i ON i.series_code = v.series_code
JOIN countries c ON c.country_code = v.country_code
WHERE c.country_name = 'Rwanda' AND v.value_num IS NOT NULL
ORDER BY i.series_code, v.year_no;