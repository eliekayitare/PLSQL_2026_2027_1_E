-- Raw data profiling queries (run as EQ_APP after extract, before transform).
-- Bind :load_id to the target load_runs.load_id.

ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

-- 1. Volume and duplicates
SELECT COUNT(*)                                   AS total_rows,
       COUNT(DISTINCT TRIM(event_id))             AS distinct_ids,
       COUNT(*) - COUNT(DISTINCT TRIM(event_id))  AS duplicate_rows
FROM   eq_raw WHERE load_id = :load_id;

-- 2. Completeness: how many values are missing in each column
SELECT SUM(CASE WHEN TRIM(event_id)  IS NULL THEN 1 ELSE 0 END) AS no_id,
       SUM(CASE WHEN TRIM(time_str)  IS NULL THEN 1 ELSE 0 END) AS no_time,
       SUM(CASE WHEN TRIM(latitude)  IS NULL THEN 1 ELSE 0 END) AS no_lat,
       SUM(CASE WHEN TRIM(mag)       IS NULL THEN 1 ELSE 0 END) AS no_mag,
       SUM(CASE WHEN TRIM(depth)     IS NULL THEN 1 ELSE 0 END) AS no_depth,
       SUM(CASE WHEN TRIM(mag_type)  IS NULL THEN 1 ELSE 0 END) AS no_mag_type,
       SUM(CASE WHEN TRIM(place)     IS NULL THEN 1 ELSE 0 END) AS no_place,
       SUM(CASE WHEN TRIM(nst)       IS NULL THEN 1 ELSE 0 END) AS no_nst,
       SUM(CASE WHEN TRIM(gap)       IS NULL THEN 1 ELSE 0 END) AS no_gap
FROM   eq_raw WHERE load_id = :load_id;

-- 3. Wrong formats: values that are not valid numbers / dates
SELECT SUM(CASE WHEN TRIM(mag) IS NOT NULL
                 AND VALIDATE_CONVERSION(TRIM(mag) AS NUMBER) = 0 THEN 1 ELSE 0 END) AS bad_mag,
       SUM(CASE WHEN TRIM(depth) IS NOT NULL
                 AND VALIDATE_CONVERSION(TRIM(depth) AS NUMBER) = 0 THEN 1 ELSE 0 END) AS bad_depth,
       SUM(CASE WHEN TRIM(time_str) IS NOT NULL
                 AND VALIDATE_CONVERSION(TRIM(time_str) AS TIMESTAMP,
                     'YYYY-MM-DD"T"HH24:MI:SS.FF"Z"') = 0 THEN 1 ELSE 0 END) AS bad_time
FROM   eq_raw WHERE load_id = :load_id;

-- 4. Ranges and outliers
SELECT MIN(TO_NUMBER(mag   DEFAULT NULL ON CONVERSION ERROR)) AS min_mag,
       MAX(TO_NUMBER(mag   DEFAULT NULL ON CONVERSION ERROR)) AS max_mag,
       MIN(TO_NUMBER(depth DEFAULT NULL ON CONVERSION ERROR)) AS min_depth,
       MAX(TO_NUMBER(depth DEFAULT NULL ON CONVERSION ERROR)) AS max_depth,
       SUM(CASE WHEN TO_NUMBER(depth DEFAULT NULL ON CONVERSION ERROR) < 0
                THEN 1 ELSE 0 END)                             AS negative_depths
FROM   eq_raw WHERE load_id = :load_id;

-- 5. Magnitude scales (including case variants)
SELECT mag_type, COUNT(*) AS cnt
FROM   eq_raw WHERE load_id = :load_id
GROUP  BY mag_type ORDER BY cnt DESC;

-- 6. Not every event is an earthquake
SELECT event_type, COUNT(*) AS cnt
FROM   eq_raw WHERE load_id = :load_id
GROUP  BY event_type ORDER BY cnt DESC;

-- 7. Review status
SELECT status, COUNT(*) AS cnt
FROM   eq_raw WHERE load_id = :load_id
GROUP  BY status ORDER BY cnt DESC;

-- 8. Short region codes after the last comma (e.g. CA, NV, MX)
SELECT region_token, COUNT(*) AS cnt
FROM  (SELECT TRIM(SUBSTR(place, INSTR(place, ',', -1) + 1)) AS region_token
       FROM   eq_raw
       WHERE  load_id = :load_id AND INSTR(place, ',') > 0)
WHERE  LENGTH(region_token) <= 3
GROUP  BY region_token ORDER BY cnt DESC;

-- 9. Most common region names overall (spot spelling variants)
SELECT region_token, COUNT(*) AS cnt
FROM  (SELECT TRIM(SUBSTR(place, INSTR(place, ',', -1) + 1)) AS region_token
       FROM   eq_raw
       WHERE  load_id = :load_id AND INSTR(place, ',') > 0)
GROUP  BY region_token ORDER BY cnt DESC
FETCH FIRST 50 ROWS ONLY;
