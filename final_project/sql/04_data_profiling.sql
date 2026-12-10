-- =============================================================
-- Final Project | Phase 4 : data_profiling
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : find the real data-quality problems in stg_earthquakes
--           (read-only, nothing is changed)
-- =============================================================

SET SERVEROUTPUT ON

-- 1. Total rows
SELECT 'total_rows' AS check_name, COUNT(*) AS problem_rows
FROM stg_earthquakes;

-- 2. Missing values per column
SELECT 'missing_usgs_id' AS check_name, COUNT(*) AS problem_rows FROM stg_earthquakes WHERE usgs_id IS NULL
UNION ALL SELECT 'missing_date',       COUNT(*) FROM stg_earthquakes WHERE eq_date IS NULL
UNION ALL SELECT 'missing_lat',        COUNT(*) FROM stg_earthquakes WHERE lat IS NULL
UNION ALL SELECT 'missing_lon',        COUNT(*) FROM stg_earthquakes WHERE lon IS NULL
UNION ALL SELECT 'missing_depth',      COUNT(*) FROM stg_earthquakes WHERE depth_km IS NULL
UNION ALL SELECT 'missing_magnitude',  COUNT(*) FROM stg_earthquakes WHERE magnitude IS NULL
UNION ALL SELECT 'missing_mag_type',   COUNT(*) FROM stg_earthquakes WHERE mag_type IS NULL
UNION ALL SELECT 'missing_location',   COUNT(*) FROM stg_earthquakes WHERE location_desc IS NULL
UNION ALL SELECT 'missing_n_stations', COUNT(*) FROM stg_earthquakes WHERE n_stations IS NULL
UNION ALL SELECT 'missing_rms',        COUNT(*) FROM stg_earthquakes WHERE rms IS NULL;

-- 3. Duplicate usgs_id values
SELECT 'duplicate_ids' AS check_name, COUNT(*) AS problem_rows
FROM (SELECT usgs_id FROM stg_earthquakes
      WHERE usgs_id IS NOT NULL
      GROUP BY usgs_id HAVING COUNT(*) > 1);

-- 4. Invalid or out-of-range values
SELECT 'bad_date_format' AS check_name, COUNT(*) AS problem_rows
FROM stg_earthquakes
WHERE eq_date IS NOT NULL AND VALIDATE_CONVERSION(eq_date AS DATE, 'YYYY-MM-DD') = 0
UNION ALL
SELECT 'non_numeric_magnitude', COUNT(*) FROM stg_earthquakes
WHERE magnitude IS NOT NULL AND VALIDATE_CONVERSION(magnitude AS NUMBER) = 0
UNION ALL
SELECT 'magnitude_out_of_range_0_10', COUNT(*) FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(magnitude AS NUMBER) = 1
  AND (TO_NUMBER(magnitude) < 0 OR TO_NUMBER(magnitude) > 10)
UNION ALL
SELECT 'non_numeric_lat_or_lon', COUNT(*) FROM stg_earthquakes
WHERE (lat IS NOT NULL AND VALIDATE_CONVERSION(lat AS NUMBER) = 0)
   OR (lon IS NOT NULL AND VALIDATE_CONVERSION(lon AS NUMBER) = 0)
UNION ALL
SELECT 'lat_out_of_range', COUNT(*) FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(lat AS NUMBER) = 1
  AND (TO_NUMBER(lat) < -90 OR TO_NUMBER(lat) > 90)
UNION ALL
SELECT 'lon_out_of_range', COUNT(*) FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(lon AS NUMBER) = 1
  AND (TO_NUMBER(lon) < -180 OR TO_NUMBER(lon) > 180)
UNION ALL
SELECT 'non_numeric_depth', COUNT(*) FROM stg_earthquakes
WHERE depth_km IS NOT NULL AND VALIDATE_CONVERSION(depth_km AS NUMBER) = 0
UNION ALL
SELECT 'negative_depth', COUNT(*) FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(depth_km AS NUMBER) = 1 AND TO_NUMBER(depth_km) < 0
UNION ALL
SELECT 'very_deep_over_700km', COUNT(*) FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(depth_km AS NUMBER) = 1 AND TO_NUMBER(depth_km) > 700;

-- 5. Year/month columns that disagree with the date
SELECT 'year_month_mismatch' AS check_name, COUNT(*) AS problem_rows
FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(eq_date AS DATE, 'YYYY-MM-DD') = 1
  AND (TO_CHAR(TO_DATE(eq_date, 'YYYY-MM-DD'), 'YYYY') <> TRIM(eq_year)
    OR TO_NUMBER(TO_CHAR(TO_DATE(eq_date, 'YYYY-MM-DD'), 'MM')) <> TO_NUMBER(eq_month));

-- 6. Magnitude types in use
SELECT mag_type, COUNT(*) AS events
FROM stg_earthquakes GROUP BY mag_type ORDER BY events DESC;

-- 7. Review status values
SELECT review_status, COUNT(*) AS events
FROM stg_earthquakes GROUP BY review_status ORDER BY events DESC;

-- 8. Magnitude class values
SELECT magnitude_class, COUNT(*) AS events
FROM stg_earthquakes GROUP BY magnitude_class ORDER BY events DESC;

-- 9. Distinct locations
SELECT COUNT(DISTINCT location_desc) AS distinct_locations FROM stg_earthquakes;

-- 10. Most common locations
SELECT location_desc, COUNT(*) AS events
FROM stg_earthquakes GROUP BY location_desc
ORDER BY events DESC FETCH FIRST 15 ROWS ONLY;

-- 11. Date range
SELECT MIN(eq_date) AS first_date, MAX(eq_date) AS last_date
FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(eq_date AS DATE, 'YYYY-MM-DD') = 1;

-- 12. Missing depth by decade
SELECT TRUNC(TO_NUMBER(eq_year), -1) AS decade,
       COUNT(*) AS total_events,
       SUM(CASE WHEN depth_km IS NULL THEN 1 ELSE 0 END) AS missing_depth
FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(eq_year AS NUMBER) = 1
GROUP BY TRUNC(TO_NUMBER(eq_year), -1)
ORDER BY decade;

-- 13. The blank mag_type and the very deep event
SELECT stg_id, usgs_id, eq_date, magnitude, mag_type, depth_km
FROM stg_earthquakes
WHERE mag_type IS NULL OR TO_NUMBER(depth_km) > 700;

-- 14. Sample of the negative depths
SELECT usgs_id, eq_date, magnitude, depth_km
FROM stg_earthquakes
WHERE VALIDATE_CONVERSION(depth_km AS NUMBER) = 1 AND TO_NUMBER(depth_km) < 0
FETCH FIRST 10 ROWS ONLY;