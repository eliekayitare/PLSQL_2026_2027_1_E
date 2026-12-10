-- =====================================================================
-- AeroState: 02_staging.sql
-- Run as AEROSTATE.  Needs C:\aerostate_data\flight_delays_2025_01.csv
-- 1) EXT_FLIGHTS : external table that reads the raw CSV in place
-- 2) STG_FLIGHTS : staging table (copy of the raw rows, all text)
-- Every column is VARCHAR2 on purpose: nothing can fail on load, and
-- cleaning/validation happens later in PL/SQL.
-- =====================================================================

-- ---------- 1. External table (the CSV file itself) ----------
CREATE TABLE ext_flights (
  flight_year            VARCHAR2(60),
  quarter_no             VARCHAR2(60),
  month_no               VARCHAR2(60),
  day_of_month           VARCHAR2(60),
  day_of_week            VARCHAR2(60),
  flight_date            VARCHAR2(60),
  reporting_airline      VARCHAR2(60),
  flight_number          VARCHAR2(60),
  origin                 VARCHAR2(60),
  origin_city            VARCHAR2(60),
  origin_state           VARCHAR2(60),
  dest                   VARCHAR2(60),
  dest_city              VARCHAR2(60),
  dest_state             VARCHAR2(60),
  crs_dep_time           VARCHAR2(60),
  dep_time               VARCHAR2(60),
  dep_delay              VARCHAR2(60),
  dep_delay_minutes      VARCHAR2(60),
  dep_del15              VARCHAR2(60),
  taxi_out               VARCHAR2(60),
  wheels_off             VARCHAR2(60),
  wheels_on              VARCHAR2(60),
  taxi_in                VARCHAR2(60),
  crs_arr_time           VARCHAR2(60),
  arr_time               VARCHAR2(60),
  arr_delay              VARCHAR2(60),
  arr_delay_minutes      VARCHAR2(60),
  arr_del15              VARCHAR2(60),
  cancelled              VARCHAR2(60),
  cancellation_code      VARCHAR2(60),
  diverted               VARCHAR2(60),
  crs_elapsed_time       VARCHAR2(60),
  actual_elapsed_time    VARCHAR2(60),
  air_time               VARCHAR2(60),
  distance               VARCHAR2(60),
  carrier_delay          VARCHAR2(60),
  weather_delay          VARCHAR2(60),
  nas_delay              VARCHAR2(60),
  security_delay         VARCHAR2(60),
  late_aircraft_delay    VARCHAR2(60)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY aerostate_data
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    SKIP 1
    BADFILE  aerostate_data:'ext_flights.bad'
    LOGFILE  aerostate_data:'ext_flights.log'
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('flight_delays_2025_01.csv')
)
REJECT LIMIT UNLIMITED;

-- Check 1: should return 539747
SELECT COUNT(*) AS rows_in_csv FROM ext_flights;

-- ---------- 2. Staging table ----------
CREATE TABLE stg_flights (
  stg_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  loaded_at  DATE DEFAULT SYSDATE NOT NULL,
  flight_year            VARCHAR2(60),
  quarter_no             VARCHAR2(60),
  month_no               VARCHAR2(60),
  day_of_month           VARCHAR2(60),
  day_of_week            VARCHAR2(60),
  flight_date            VARCHAR2(60),
  reporting_airline      VARCHAR2(60),
  flight_number          VARCHAR2(60),
  origin                 VARCHAR2(60),
  origin_city            VARCHAR2(60),
  origin_state           VARCHAR2(60),
  dest                   VARCHAR2(60),
  dest_city              VARCHAR2(60),
  dest_state             VARCHAR2(60),
  crs_dep_time           VARCHAR2(60),
  dep_time               VARCHAR2(60),
  dep_delay              VARCHAR2(60),
  dep_delay_minutes      VARCHAR2(60),
  dep_del15              VARCHAR2(60),
  taxi_out               VARCHAR2(60),
  wheels_off             VARCHAR2(60),
  wheels_on              VARCHAR2(60),
  taxi_in                VARCHAR2(60),
  crs_arr_time           VARCHAR2(60),
  arr_time               VARCHAR2(60),
  arr_delay              VARCHAR2(60),
  arr_delay_minutes      VARCHAR2(60),
  arr_del15              VARCHAR2(60),
  cancelled              VARCHAR2(60),
  cancellation_code      VARCHAR2(60),
  diverted               VARCHAR2(60),
  crs_elapsed_time       VARCHAR2(60),
  actual_elapsed_time    VARCHAR2(60),
  air_time               VARCHAR2(60),
  distance               VARCHAR2(60),
  carrier_delay          VARCHAR2(60),
  weather_delay          VARCHAR2(60),
  nas_delay              VARCHAR2(60),
  security_delay         VARCHAR2(60),
  late_aircraft_delay    VARCHAR2(60),
  CONSTRAINT pk_stg_flights PRIMARY KEY (stg_id)
);

INSERT /*+ APPEND */ INTO stg_flights (
  flight_year, quarter_no, month_no, day_of_month, day_of_week, flight_date, reporting_airline, flight_number, origin, origin_city, origin_state, dest, dest_city, dest_state, crs_dep_time, dep_time, dep_delay, dep_delay_minutes, dep_del15, taxi_out, wheels_off, wheels_on, taxi_in, crs_arr_time, arr_time, arr_delay, arr_delay_minutes, arr_del15, cancelled, cancellation_code, diverted, crs_elapsed_time, actual_elapsed_time, air_time, distance, carrier_delay, weather_delay, nas_delay, security_delay, late_aircraft_delay
)
SELECT flight_year, quarter_no, month_no, day_of_month, day_of_week, flight_date, reporting_airline, flight_number, origin, origin_city, origin_state, dest, dest_city, dest_state, crs_dep_time, dep_time, dep_delay, dep_delay_minutes, dep_del15, taxi_out, wheels_off, wheels_on, taxi_in, crs_arr_time, arr_time, arr_delay, arr_delay_minutes, arr_del15, cancelled, cancellation_code, diverted, crs_elapsed_time, actual_elapsed_time, air_time, distance, carrier_delay, weather_delay, nas_delay, security_delay, late_aircraft_delay
FROM   ext_flights;

COMMIT;

-- Check 2: should also return 539747
SELECT COUNT(*) AS rows_in_staging FROM stg_flights;

-- Check 3: look at a few raw rows
SELECT stg_id, flight_date, reporting_airline, flight_number, origin, dest,
       dep_delay, arr_delay, cancelled
FROM   stg_flights
FETCH FIRST 5 ROWS ONLY;
