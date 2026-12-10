-- =====================================================================
-- AeroState: 09_test_bad_rows.sql
-- PURPOSE: the real January file is clean, so it produces 0 rejects.
-- This script adds 12 DELIBERATELY BAD rows to STG_FLIGHTS, runs the
-- loader again, and shows each bad row in REJECTED_ROWS with its reason.
-- we ran it once because running it twice adds 12 more bad rows
-- The bad rows are copies of staging row 1 (AA flight 1, JFK-LAX) with
-- ONE field spoiled each time.
-- =====================================================================
SET SERVEROUTPUT ON

DECLARE
  r stg_flights%ROWTYPE;
  l_base stg_flights%ROWTYPE;

  PROCEDURE ins (r IN stg_flights%ROWTYPE) IS
  BEGIN
    INSERT INTO stg_flights (
         flight_year,
         quarter_no,
         month_no,
         day_of_month,
         day_of_week,
         flight_date,
         reporting_airline,
         flight_number,
         origin,
         origin_city,
         origin_state,
         dest,
         dest_city,
         dest_state,
         crs_dep_time,
         dep_time,
         dep_delay,
         dep_delay_minutes,
         dep_del15,
         taxi_out,
         wheels_off,
         wheels_on,
         taxi_in,
         crs_arr_time,
         arr_time,
         arr_delay,
         arr_delay_minutes,
         arr_del15,
         cancelled,
         cancellation_code,
         diverted,
         crs_elapsed_time,
         actual_elapsed_time,
         air_time,
         distance,
         carrier_delay,
         weather_delay,
         nas_delay,
         security_delay,
         late_aircraft_delay
    ) VALUES (
         r.flight_year,
         r.quarter_no,
         r.month_no,
         r.day_of_month,
         r.day_of_week,
         r.flight_date,
         r.reporting_airline,
         r.flight_number,
         r.origin,
         r.origin_city,
         r.origin_state,
         r.dest,
         r.dest_city,
         r.dest_state,
         r.crs_dep_time,
         r.dep_time,
         r.dep_delay,
         r.dep_delay_minutes,
         r.dep_del15,
         r.taxi_out,
         r.wheels_off,
         r.wheels_on,
         r.taxi_in,
         r.crs_arr_time,
         r.arr_time,
         r.arr_delay,
         r.arr_delay_minutes,
         r.arr_del15,
         r.cancelled,
         r.cancellation_code,
         r.diverted,
         r.crs_elapsed_time,
         r.actual_elapsed_time,
         r.air_time,
         r.distance,
         r.carrier_delay,
         r.weather_delay,
         r.nas_delay,
         r.security_delay,
         r.late_aircraft_delay
    );
  END ins;
BEGIN
  SELECT * INTO l_base FROM stg_flights WHERE stg_id = 1;

  -- 1. Unknown carrier code (4 letters)
  r := l_base;  r.reporting_airline := 'ZZZZ';  ins(r);

  -- 2. Origin equal to destination
  r := l_base;  r.dest := r.origin;  ins(r);

  -- 3. Destination airport that does not exist (no city, so no airport row)
  r := l_base;  r.dest := 'XXX';  r.dest_city := NULL;  ins(r);

  -- 4. Impossible date
  r := l_base;  r.flight_date := '2025-13-45';  ins(r);

  -- 5. Missing date
  r := l_base;  r.flight_date := NULL;  ins(r);

  -- 6. Flight number is not a number
  r := l_base;  r.flight_number := 'ABC';  ins(r);

  -- 7. Scheduled time not in HHMM format
  r := l_base;  r.crs_dep_time := '9999';  ins(r);

  -- 8. Delay is not numeric
  r := l_base;  r.dep_delay := 'N/A';  ins(r);

  -- 9. Cancelled flag is not 0.00 or 1.00
  r := l_base;  r.cancelled := '2.00';  ins(r);

  -- 10. Cancelled flight without a cancellation code
  r := l_base;  r.cancelled := '1.00';  r.cancellation_code := NULL;  ins(r);

  -- 11. Negative delay-cause minutes
  r := l_base;  r.carrier_delay := '-5.00';  ins(r);

  -- 12. Exact duplicate of a flight that is already loaded
  r := l_base;  ins(r);

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('12 bad rows added to STG_FLIGHTS.');
END;
/

-- Run the loader again: it should read 12, load 0, reject 12
EXEC aerostate_loader.run_load('admin1')

-- Latest load report
SELECT load_id, rows_read, rows_loaded, rows_rejected
FROM   load_report
WHERE  load_id = (SELECT MAX(load_id) FROM load_report);

-- Rejects by reason
SELECT reason_code, COUNT(*) AS rows_rejected
FROM   rejected_rows
GROUP  BY reason_code
ORDER  BY reason_code;

-- Each rejected row with its explanation
SELECT stg_id, reason_code, reason_text
FROM   rejected_rows
ORDER  BY reject_id;

-- Nothing was lost: flights must still be 539747
SELECT COUNT(*) AS flights FROM flights;
