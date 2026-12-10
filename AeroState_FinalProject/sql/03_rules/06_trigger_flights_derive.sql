-- =====================================================================
-- AeroState: 06_trigger_flights_derive.sql   (run as AEROSTATE)
-- Trigger T3: fills values that are calculated from other columns.
--   crs_dep_hour  : hour of the scheduled departure (0-23)
--   delay_category: CANCELLED / DIVERTED / SEVERE / DELAYED / ON_TIME
--   is_outlier    : 'Y' when a delay is over 600 minutes
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_flights_derive
BEFORE INSERT OR UPDATE OF crs_dep_time, dep_delay, arr_delay, cancelled, diverted
ON flights
FOR EACH ROW
BEGIN
  :NEW.crs_dep_hour := TO_NUMBER(SUBSTR(:NEW.crs_dep_time, 1, 2));

  IF :NEW.cancelled = 'Y' THEN
    :NEW.delay_category := 'CANCELLED';
  ELSIF :NEW.diverted = 'Y' THEN
    :NEW.delay_category := 'DIVERTED';
  ELSIF :NEW.arr_delay IS NULL THEN
    :NEW.delay_category := NULL;
  ELSIF :NEW.arr_delay >= 60 THEN
    :NEW.delay_category := 'SEVERE';
  ELSIF :NEW.arr_delay >= 15 THEN
    :NEW.delay_category := 'DELAYED';
  ELSE
    :NEW.delay_category := 'ON_TIME';
  END IF;

  IF NVL(:NEW.dep_delay, 0) > 600 OR NVL(:NEW.arr_delay, 0) > 600 THEN
    :NEW.is_outlier := 'Y';
  ELSE
    :NEW.is_outlier := 'N';
  END IF;
END trg_flights_derive;
/
SHOW ERRORS
