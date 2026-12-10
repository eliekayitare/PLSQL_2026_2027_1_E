-- =====================================================================
-- AeroState: 03_profiling.sql
-- Run as AEROSTATE (check: SELECT USER FROM dual;)
-- Read-only queries that look for real problems in STG_FLIGHTS.
-- Nothing is changed. Take a screenshot of each result for your report.
-- =====================================================================
SET LINESIZE 200
SET PAGESIZE 100

-- P1. Overall size and date range
SELECT COUNT(*) AS total_rows,
       MIN(flight_date) AS first_date,
       MAX(flight_date) AS last_date
FROM   stg_flights;

-- P2. Blank departure times (expect: cancelled flights)
SELECT COUNT(*) AS blank_dep_time
FROM   stg_flights
WHERE  dep_time IS NULL;

-- P3. Cancelled flights, by cancellation code
SELECT cancelled, cancellation_code, COUNT(*) AS flights
FROM   stg_flights
GROUP  BY cancelled, cancellation_code
ORDER  BY cancelled, cancellation_code;

-- P4. Cancelled flights that STILL have a departure time (inconsistent)
SELECT COUNT(*) AS cancelled_with_dep_time
FROM   stg_flights
WHERE  cancelled = '1.00' AND dep_time IS NOT NULL;

-- P5. Diverted flights with no arrival data
SELECT COUNT(*) AS diverted_flights,
       SUM(CASE WHEN arr_delay IS NULL THEN 1 ELSE 0 END) AS diverted_no_arr_delay
FROM   stg_flights
WHERE  diverted = '1.00';

-- P6. Midnight written as 2400 (not a valid time of day)
SELECT COUNT(*) AS arr_time_2400
FROM   stg_flights
WHERE  arr_time = '2400' OR dep_time = '2400' OR crs_arr_time = '2400';

-- P7. Numbers stored as text with decimals ("-3.00")
SELECT dep_delay, arr_delay, distance FROM stg_flights FETCH FIRST 3 ROWS ONLY;

-- P8. Extreme delays (outliers), over 10 hours
SELECT COUNT(*) AS delays_over_600_min,
       MAX(TO_NUMBER(dep_delay)) AS max_dep_delay
FROM   stg_flights
WHERE  dep_delay IS NOT NULL AND TO_NUMBER(dep_delay) > 600;

-- P9. Delay-cause columns: blank for most flights (normal) vs delayed flights
SELECT SUM(CASE WHEN carrier_delay IS NULL THEN 1 ELSE 0 END) AS cause_blank,
       SUM(CASE WHEN carrier_delay IS NOT NULL THEN 1 ELSE 0 END) AS cause_filled
FROM   stg_flights;

-- P10. Duplicate flights (same airline, flight no., date, origin, scheduled time)
SELECT reporting_airline, flight_number, flight_date, origin, crs_dep_time,
       COUNT(*) AS copies
FROM   stg_flights
GROUP  BY reporting_airline, flight_number, flight_date, origin, crs_dep_time
HAVING COUNT(*) > 1;

-- P11. Impossible values (origin = destination, distance <= 0)
SELECT COUNT(*) AS bad_routes
FROM   stg_flights
WHERE  origin = dest OR TO_NUMBER(distance) <= 0;

-- P12. Reference counts for the lookup tables
SELECT COUNT(DISTINCT reporting_airline) AS carriers,
       COUNT(DISTINCT origin) AS origin_airports,
       COUNT(DISTINCT origin || '-' || dest) AS routes
FROM   stg_flights;
