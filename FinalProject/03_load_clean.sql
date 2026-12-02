-- =====================================================================
-- JetTurn: Single-Airline Aircraft Turnaround & Gate Readiness System
-- Author : Murerwa Hornella (ID 28229, Group E)
-- Course : INSY 8311 Database Development with PL/SQL
-- File   : 03_load_clean.sql
-- =====================================================================

-- Clear previous load so the script can be re-run.
TRUNCATE TABLE load_rejections;
TRUNCATE TABLE stg_flights_raw;
DELETE FROM flight_delays;
DELETE FROM alerts;
DELETE FROM audit_log;
DELETE FROM boarding_status;
DELETE FROM flight_tasks;
DELETE FROM gate_assignments;
DELETE FROM flights;
DELETE FROM aircraft;
DELETE FROM airports;
COMMIT;

-- Drop old external table if present.
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE ext_flights';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Directory object points Oracle at the data folder on disk.
CREATE OR REPLACE DIRECTORY jetturn_data AS 'C:\JetTurnData';

-- External table lets us SELECT directly from the CSV file.
CREATE TABLE ext_flights (
  flight       VARCHAR2(50),
  time_val     VARCHAR2(50),
  length_val   VARCHAR2(50),
  airline      VARCHAR2(10),
  airport_from VARCHAR2(10),
  airport_to   VARCHAR2(10),
  day_of_week  VARCHAR2(10),
  class_val    VARCHAR2(10)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY jetturn_data
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    SKIP 1
    BADFILE  jetturn_data:'ext_flights.bad'
    LOGFILE  jetturn_data:'ext_flights.log'
    FIELDS TERMINATED BY ',' LRTRIM
    MISSING FIELD VALUES ARE NULL
    (
      flight       CHAR,
      time_val     CHAR,
      length_val   CHAR,
      airline      CHAR,
      airport_from CHAR,
      airport_to   CHAR,
      day_of_week  CHAR,
      class_val    CHAR
    )
  )
  LOCATION ('airlines_delay.csv')
)
REJECT LIMIT UNLIMITED;

-- Copy only the single-airline rows (WN) into staging with a batch id.
DECLARE
  v_batch NUMBER := seq_load_batch.NEXTVAL;
BEGIN
  INSERT INTO stg_flights_raw (
    flight, time_val, length_val, airline, airport_from,
    airport_to, day_of_week, class_val, load_batch_id
  )
  SELECT flight, time_val, length_val, airline, airport_from,
         airport_to, day_of_week, class_val, v_batch
  FROM   ext_flights
  WHERE  airline = 'WN';
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Staging loaded. Batch '||v_batch||' row count: '||SQL%ROWCOUNT);
END;
/

-- Populate AIRPORTS with every distinct code found in staging.
INSERT INTO airports (airport_code, airport_name, country)
SELECT ap, ap, 'USA'
FROM (
  SELECT airport_from AS ap FROM stg_flights_raw WHERE airport_from IS NOT NULL
  UNION
  SELECT airport_to       FROM stg_flights_raw WHERE airport_to   IS NOT NULL
);
COMMIT;

-- Generate a 30-aircraft fleet with tail numbers mapped to haul types.
BEGIN
  FOR i IN 1..30 LOOP
    INSERT INTO aircraft (tail_number, airline_code, aircraft_type, seat_capacity, active_flag)
    VALUES (
      'N'||LPAD(i,3,'0')||'WN',
      'WN',
      CASE MOD(i,3) WHEN 0 THEN 'LONG_HAUL' WHEN 1 THEN 'SHORT_HAUL' ELSE 'MEDIUM_HAUL' END,
      CASE MOD(i,3) WHEN 0 THEN 240         WHEN 1 THEN 150          ELSE 180           END,
      'Y'
    );
  END LOOP;
  COMMIT;
END;
/

-- Cleaning procedure: validates, parses, derives fields, bulk-loads FLIGHTS.
CREATE OR REPLACE PROCEDURE clean_and_load_flights(p_batch_id IN NUMBER) AS
  CURSOR c_stg IS
    SELECT * FROM stg_flights_raw WHERE load_batch_id = p_batch_id;

  TYPE t_raw    IS TABLE OF stg_flights_raw%ROWTYPE;
  TYPE t_flight IS TABLE OF flights%ROWTYPE;
  TYPE t_reject IS TABLE OF load_rejections%ROWTYPE;

  v_raw  t_raw;
  v_good t_flight := t_flight();
  v_bad  t_reject := t_reject();

  v_fnum VARCHAR2(10);
  v_time NUMBER;
  v_len  NUMBER;
  v_dow  NUMBER;
  v_cls  NUMBER;
  v_tail VARCHAR2(10);
  v_type VARCHAR2(20);
  v_intl CHAR(1);

  v_row_str  VARCHAR2(500);
  v_loaded   NUMBER := 0;
  v_rejected NUMBER := 0;
BEGIN
  OPEN c_stg;
  LOOP
    FETCH c_stg BULK COLLECT INTO v_raw LIMIT 5000;
    EXIT WHEN v_raw.COUNT = 0;

    v_good := t_flight();
    v_bad  := t_reject();

    FOR i IN 1..v_raw.COUNT LOOP
      v_row_str := SUBSTR(
        NVL(v_raw(i).flight,'')       ||','||NVL(v_raw(i).time_val,'')    ||','||
        NVL(v_raw(i).length_val,'')   ||','||NVL(v_raw(i).airline,'')     ||','||
        NVL(v_raw(i).airport_from,'') ||','||NVL(v_raw(i).airport_to,'')  ||','||
        NVL(v_raw(i).day_of_week,'')  ||','||NVL(v_raw(i).class_val,''),
        1, 500);

      BEGIN
        IF v_raw(i).flight       IS NULL OR v_raw(i).airline     IS NULL OR
           v_raw(i).airport_from IS NULL OR v_raw(i).airport_to  IS NULL OR
           v_raw(i).time_val     IS NULL OR v_raw(i).length_val  IS NULL OR
           v_raw(i).day_of_week  IS NULL THEN
          RAISE_APPLICATION_ERROR(-20001, 'Required field is NULL');
        END IF;

        v_fnum := TO_CHAR(TRUNC(TO_NUMBER(v_raw(i).flight)));
        v_time := TRUNC(TO_NUMBER(v_raw(i).time_val));
        v_len  := TRUNC(TO_NUMBER(v_raw(i).length_val));
        v_dow  := TO_NUMBER(v_raw(i).day_of_week);
        v_cls  := TO_NUMBER(NVL(v_raw(i).class_val,'0'));

        IF v_len <= 0 THEN
          RAISE_APPLICATION_ERROR(-20002, 'Flight length zero or negative');
        END IF;
        IF v_time < 0 OR v_time > 1439 THEN
          RAISE_APPLICATION_ERROR(-20003, 'Scheduled time out of range');
        END IF;
        IF v_dow < 1 OR v_dow > 7 THEN
          RAISE_APPLICATION_ERROR(-20004, 'Day of week out of range');
        END IF;
        IF v_raw(i).airport_from = v_raw(i).airport_to THEN
          RAISE_APPLICATION_ERROR(-20005, 'Origin equals destination');
        END IF;
        IF v_cls NOT IN (0,1) THEN
          RAISE_APPLICATION_ERROR(-20006, 'Delay flag not 0 or 1');
        END IF;

        v_type := CASE
                    WHEN v_len < 180 THEN 'SHORT_HAUL'
                    WHEN v_len < 360 THEN 'MEDIUM_HAUL'
                    ELSE                  'LONG_HAUL'
                  END;
        v_tail := 'N'||LPAD(MOD(TO_NUMBER(v_fnum),30)+1,3,'0')||'WN';
        v_intl := CASE WHEN v_len > 300 THEN 'Y' ELSE 'N' END;

        v_good.EXTEND;
        v_good(v_good.LAST).flight_id             := seq_flights.NEXTVAL;
        v_good(v_good.LAST).flight_number         := v_fnum;
        v_good(v_good.LAST).airline_code          := v_raw(i).airline;
        v_good(v_good.LAST).tail_number           := v_tail;
        v_good(v_good.LAST).origin_airport        := v_raw(i).airport_from;
        v_good(v_good.LAST).dest_airport          := v_raw(i).airport_to;
        v_good(v_good.LAST).day_of_week           := v_dow;
        v_good(v_good.LAST).sched_dep_minutes     := v_time;
        v_good(v_good.LAST).flight_length_min     := v_len;
        v_good(v_good.LAST).turnaround_target_min := 60;
        v_good(v_good.LAST).delay_flag            := v_cls;
        v_good(v_good.LAST).flight_status         := 'SCHEDULED';
        v_good(v_good.LAST).international_flag    := v_intl;
        v_good(v_good.LAST).created_at            := SYSDATE;
        v_loaded := v_loaded + 1;

      EXCEPTION
        WHEN OTHERS THEN
          v_bad.EXTEND;
          v_bad(v_bad.LAST).reject_id     := seq_load_rejections.NEXTVAL;
          v_bad(v_bad.LAST).batch_id      := p_batch_id;
          v_bad(v_bad.LAST).source_row    := v_row_str;
          v_bad(v_bad.LAST).reject_reason := SUBSTR(SQLERRM, 1, 300);
          v_bad(v_bad.LAST).rejected_at   := SYSDATE;
          v_rejected := v_rejected + 1;
      END;
    END LOOP;

    IF v_good.COUNT > 0 THEN
      FORALL j IN 1..v_good.COUNT
        INSERT INTO flights VALUES v_good(j);
    END IF;

    IF v_bad.COUNT > 0 THEN
      FORALL k IN 1..v_bad.COUNT
        INSERT INTO load_rejections VALUES v_bad(k);
    END IF;
  END LOOP;
  CLOSE c_stg;
  COMMIT;

  DBMS_OUTPUT.PUT_LINE('=============== Load summary ===============');
  DBMS_OUTPUT.PUT_LINE('Batch       : '||p_batch_id);
  DBMS_OUTPUT.PUT_LINE('Flights OK  : '||v_loaded);
  DBMS_OUTPUT.PUT_LINE('Rejected    : '||v_rejected);
  DBMS_OUTPUT.PUT_LINE('============================================');
END;
/

-- Run the cleaner on the latest staging batch.
DECLARE
  v_batch NUMBER;
BEGIN
  SELECT MAX(load_batch_id) INTO v_batch FROM stg_flights_raw;
  clean_and_load_flights(v_batch);
END;
/

-- Final load report.
SELECT 'FLIGHTS loaded'      AS label, COUNT(*) AS n FROM flights
UNION ALL
SELECT 'REJECTIONS logged'         , COUNT(*)      FROM load_rejections
UNION ALL
SELECT 'AIRPORTS populated'        , COUNT(*)      FROM airports
UNION ALL
SELECT 'AIRCRAFT populated'        , COUNT(*)      FROM aircraft;

SELECT reject_reason, COUNT(*) AS cnt
FROM   load_rejections
GROUP  BY reject_reason
ORDER  BY cnt DESC;
