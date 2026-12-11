SELECT COUNT(*) AS missing_records
FROM staging_tourism_data
WHERE country_name IS NULL
   OR country_code IS NULL
   OR indicator_code IS NULL
   OR report_year IS NULL
   OR observation_value IS NULL
   OR region IS NULL;
   
   SELECT country_code,
       indicator_code,
       report_year,
       COUNT(*) AS duplicate_count
FROM staging_tourism_data
GROUP BY country_code,
         indicator_code,
         report_year
HAVING COUNT(*) > 1;


SELECT COUNT(*) AS negative_records
FROM staging_tourism_data
WHERE observation_value < 0;

SELECT DISTINCT s.indicator_code
FROM staging_tourism_data s
WHERE NOT EXISTS (
    SELECT 1
    FROM tourism_indicators i
    WHERE i.indicator_code = s.indicator_code
);

SELECT DISTINCT s.indicator_code
FROM staging_tourism_data s
WHERE NOT EXISTS (
    SELECT 1
    FROM tourism_indicators i
    WHERE i.indicator_code = s.indicator_code
);


SELECT country_code,
       COUNT(DISTINCT country_name) AS names,
       COUNT(DISTINCT region) AS regions
FROM staging_tourism_data
GROUP BY country_code
HAVING COUNT(DISTINCT country_name) > 1
    OR COUNT(DISTINCT region) > 1;
    
SELECT indicator_code,
       COUNT(*) AS total_records,
       MIN(report_year) AS first_year,
       MAX(report_year) AS last_year
FROM staging_tourism_data
GROUP BY indicator_code
ORDER BY indicator_code;   


SELECT 'Missing values' AS validation_check,
       COUNT(*) AS issues
FROM staging_tourism_data
WHERE country_code IS NULL
   OR country_name IS NULL
   OR indicator_code IS NULL
   OR report_year IS NULL
   OR observation_value IS NULL
   OR region IS NULL

UNION ALL

SELECT 'Negative values', COUNT(*)
FROM staging_tourism_data
WHERE observation_value < 0

UNION ALL

SELECT 'Duplicate groups', COUNT(*)
FROM (
    SELECT country_code, indicator_code, report_year
    FROM staging_tourism_data
    GROUP BY country_code, indicator_code, report_year
    HAVING COUNT(*) > 1
)

UNION ALL

SELECT 'Invalid years', COUNT(*)
FROM staging_tourism_data
WHERE report_year NOT BETWEEN 1900 AND 2100

UNION ALL

SELECT 'Invalid indicators', COUNT(*)
FROM staging_tourism_data s
WHERE NOT EXISTS (
    SELECT 1
    FROM tourism_indicators i
    WHERE i.indicator_code = s.indicator_code
);
    
    SELECT region,
       COUNT(DISTINCT country_code) AS total_countries
FROM staging_tourism_data
GROUP BY region
ORDER BY region;