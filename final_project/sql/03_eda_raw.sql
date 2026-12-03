-- =============================================================
-- BikeFlow - 03_eda_raw.sql : find the real problems in the raw data
-- =============================================================
SET TIMING ON

-- 1. Main problem report: one row per check, with the rows affected
WITH s AS (
  SELECT st.*,
         TO_TIMESTAMP(started_at DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD HH24:MI:SS.FF') AS ts_start,
         TO_TIMESTAMP(ended_at   DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD HH24:MI:SS.FF') AS ts_end
  FROM stg_trips st
), d AS (
  SELECT s.*, (CAST(ts_end AS DATE) - CAST(ts_start AS DATE)) * 1440 AS dur_min
  FROM s
)
SELECT check_name, rows_affected
FROM (
  SELECT
    COUNT(*) AS total_rows,
    SUM(CASE WHEN ride_id IS NULL THEN 1 ELSE 0 END) AS missing_ride_id,
    SUM(CASE WHEN ts_start IS NULL OR ts_end IS NULL THEN 1 ELSE 0 END) AS bad_timestamp,
    SUM(CASE WHEN LENGTH(started_at) <> 23 OR LENGTH(ended_at) <> 23 THEN 1 ELSE 0 END) AS ts_without_ms,
    SUM(CASE WHEN ts_start < DATE '2026-09-01' OR ts_start >= DATE '2026-10-01' THEN 1 ELSE 0 END) AS start_outside_sept,
    SUM(CASE WHEN ts_end <= ts_start THEN 1 ELSE 0 END) AS end_not_after_start,
    SUM(CASE WHEN dur_min > 0 AND dur_min < 1 THEN 1 ELSE 0 END) AS under_1_minute,
    SUM(CASE WHEN dur_min > 1440 THEN 1 ELSE 0 END) AS over_24_hours,
    SUM(CASE WHEN start_station_id IS NULL THEN 1 ELSE 0 END) AS missing_start_station,
    SUM(CASE WHEN end_station_id IS NULL THEN 1 ELSE 0 END) AS missing_end_station,
    SUM(CASE WHEN start_station_name <> TRIM(start_station_name)
              OR end_station_name   <> TRIM(end_station_name) THEN 1 ELSE 0 END) AS station_name_spaces,
    SUM(CASE WHEN start_lat IS NULL OR start_lng IS NULL THEN 1 ELSE 0 END) AS missing_start_coords,
    SUM(CASE WHEN end_lat IS NULL OR end_lng IS NULL THEN 1 ELSE 0 END) AS missing_end_coords,
    SUM(CASE WHEN rideable_type IS NULL
              OR rideable_type NOT IN ('classic_bike','electric_bike') THEN 1 ELSE 0 END) AS unknown_bike_type,
    SUM(CASE WHEN member_casual IS NULL
              OR member_casual NOT IN ('member','casual') THEN 1 ELSE 0 END) AS unknown_rider_type
  FROM d
)
UNPIVOT (rows_affected FOR check_name IN (
  total_rows, missing_ride_id, bad_timestamp, ts_without_ms, start_outside_sept,
  end_not_after_start, under_1_minute, over_24_hours, missing_start_station,
  missing_end_station, station_name_spaces, missing_start_coords,
  missing_end_coords, unknown_bike_type, unknown_rider_type));

-- 2. Duplicate ride IDs
SELECT COUNT(*) AS duplicated_ids, NVL(SUM(cnt), 0) AS rows_involved
FROM (SELECT ride_id, COUNT(*) AS cnt FROM stg_trips
      GROUP BY ride_id HAVING COUNT(*) > 1);

-- 3. Categories: what values really exist?
SELECT rideable_type, member_casual, COUNT(*) AS trips
FROM stg_trips
GROUP BY rideable_type, member_casual
ORDER BY rideable_type, member_casual;

-- 4. Missing end station by bike type (classic bikes must dock; e-bikes need not)
SELECT rideable_type,
       SUM(CASE WHEN end_station_id IS NULL THEN 1 ELSE 0 END) AS no_end_station,
       SUM(CASE WHEN end_station_id IS NULL AND end_lat IS NULL THEN 1 ELSE 0 END) AS no_end_at_all
FROM stg_trips
GROUP BY rideable_type;

-- 5. Stations: how many, and does one ID have several names?
SELECT COUNT(DISTINCT start_station_id) AS distinct_start_stations,
       COUNT(DISTINCT end_station_id)   AS distinct_end_stations
FROM stg_trips;

SELECT COUNT(*) AS ids_with_several_names
FROM (SELECT start_station_id FROM stg_trips
      WHERE start_station_id IS NOT NULL
      GROUP BY start_station_id
      HAVING COUNT(DISTINCT TRIM(start_station_name)) > 1);

-- 6. Outliers: duration and coordinate ranges
SELECT ROUND(MIN(dur_min), 2) AS min_minutes,
       ROUND(AVG(dur_min), 2) AS avg_minutes,
       ROUND(MAX(dur_min), 2) AS max_minutes,
       MIN(lat) AS min_lat, MAX(lat) AS max_lat,
       MIN(lng) AS min_lng, MAX(lng) AS max_lng
FROM (
  SELECT (CAST(TO_TIMESTAMP(ended_at   DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD HH24:MI:SS.FF') AS DATE)
        - CAST(TO_TIMESTAMP(started_at DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD HH24:MI:SS.FF') AS DATE)) * 1440 AS dur_min,
         TO_NUMBER(end_lat DEFAULT NULL ON CONVERSION ERROR) AS lat,
         TO_NUMBER(end_lng DEFAULT NULL ON CONVERSION ERROR) AS lng
  FROM stg_trips);