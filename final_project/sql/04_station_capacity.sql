-- ===========================================
-- SCRIPT  : 04_station_capacity.sql
-- Phase   : 3 - load and clean (station capacity)
-- Source  : Capital Bikeshare GBFS station_information (878 stations)
--           made into CSV by python/get_station_capacity.py
-- Rules   : R4 (a station cannot go over capacity)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON
SET TIMING ON

BEGIN
    FOR t IN (SELECT table_name FROM user_tables
              WHERE  table_name = 'EXT_STATION_CAPACITY') LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
    END LOOP;
END;
/

-- external table on the GBFS station file, every column kept as text
CREATE TABLE ext_station_capacity (
    short_name    VARCHAR2(100),
    station_name  VARCHAR2(200),
    lat           VARCHAR2(50),
    lon           VARCHAR2(50),
    capacity      VARCHAR2(50)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY bikeflow_dir
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY '\n'
        CHARACTERSET AL32UTF8
        SKIP 1
        BADFILE bikeflow_dir:'ext_station_capacity.bad'
        LOGFILE bikeflow_dir:'ext_station_capacity.log'
        FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        ( short_name   CHAR(100),
          station_name CHAR(200),
          lat          CHAR(50),
          lon          CHAR(50),
          capacity     CHAR(50) )
    )
    LOCATION ('station_capacity.csv')
)
REJECT LIMIT UNLIMITED;

-- Check 1: rows read and capacity range
SELECT COUNT(*)                                       AS feed_stations,
       SUM(CASE WHEN short_name IS NULL THEN 1 ELSE 0 END) AS no_short_name,
       MIN(TO_NUMBER(capacity DEFAULT NULL ON CONVERSION ERROR)) AS min_capacity,
       ROUND(AVG(TO_NUMBER(capacity DEFAULT NULL ON CONVERSION ERROR)), 1) AS avg_capacity,
       MAX(TO_NUMBER(capacity DEFAULT NULL ON CONVERSION ERROR)) AS max_capacity
FROM   ext_station_capacity;

-- Check 2: how many stations used in the trips are found in the feed
WITH trip_stations AS (
    SELECT start_station_id AS station_id FROM stg_trips WHERE start_station_id IS NOT NULL
    UNION
    SELECT end_station_id                 FROM stg_trips WHERE end_station_id   IS NOT NULL
)
SELECT COUNT(*)                                                AS trip_stations,
       SUM(CASE WHEN c.short_name IS NOT NULL THEN 1 ELSE 0 END) AS found_in_feed,
       SUM(CASE WHEN c.short_name IS NULL     THEN 1 ELSE 0 END) AS not_in_feed
FROM   trip_stations t
LEFT JOIN ext_station_capacity c ON c.short_name = t.station_id;

-- Check 3: the stations not in the feed, and how many trips they have
SELECT s.start_station_id                 AS station_id,
       MAX(TRIM(s.start_station_name))    AS station_name,
       COUNT(*)                           AS trips_started
FROM   stg_trips s
WHERE  s.start_station_id IS NOT NULL
AND    NOT EXISTS (SELECT 1 FROM ext_station_capacity c
                   WHERE  c.short_name = s.start_station_id)
GROUP  BY s.start_station_id
ORDER  BY trips_started DESC;