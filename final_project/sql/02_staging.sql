-- =============================================================
-- BikeFlow - 02_staging.sql : raw file -> external table -> staging
-- Everything is kept as TEXT so no raw value is changed or lost.
-- =============================================================
SET SERVEROUTPUT ON

BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('EXT_TRIPS','STG_TRIPS')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

-- 1. External table: Oracle reads the CSV directly from C:\bikeflow\data
CREATE TABLE ext_trips (
  ride_id            VARCHAR2(100),
  rideable_type      VARCHAR2(100),
  started_at         VARCHAR2(100),
  ended_at           VARCHAR2(100),
  start_station_name VARCHAR2(200),
  start_station_id   VARCHAR2(100),
  end_station_name   VARCHAR2(200),
  end_station_id     VARCHAR2(100),
  start_lat          VARCHAR2(50),
  start_lng          VARCHAR2(50),
  end_lat            VARCHAR2(50),
  end_lng            VARCHAR2(50),
  member_casual      VARCHAR2(50)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY bikeflow_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY '\n'
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE bikeflow_dir:'ext_trips.bad'
    LOGFILE bikeflow_dir:'ext_trips.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    NOTRIM
    MISSING FIELD VALUES ARE NULL
    ( ride_id            CHAR(100),
      rideable_type      CHAR(100),
      started_at         CHAR(100),
      ended_at           CHAR(100),
      start_station_name CHAR(200),
      start_station_id   CHAR(100),
      end_station_name   CHAR(200),
      end_station_id     CHAR(100),
      start_lat          CHAR(50),
      start_lng          CHAR(50),
      end_lat            CHAR(50),
      end_lng            CHAR(50),
      member_casual      CHAR(50) )
  )
  LOCATION ('202609-capitalbikeshare-tripdata.csv')
)
REJECT LIMIT UNLIMITED;

-- 2. Staging table: a raw copy inside the database, with a row number
CREATE TABLE stg_trips AS
SELECT ROWNUM AS stg_row_id, e.*
FROM   ext_trips e;

ALTER TABLE stg_trips ADD CONSTRAINT pk_stg_trips PRIMARY KEY (stg_row_id);

-- 3. Checks
SELECT COUNT(*) AS rows_in_staging FROM stg_trips;

-- Brackets make hidden spaces visible
SELECT stg_row_id, ride_id, started_at,
       '[' || start_station_name || ']' AS start_station_name
FROM   stg_trips
WHERE  stg_row_id <= 3;