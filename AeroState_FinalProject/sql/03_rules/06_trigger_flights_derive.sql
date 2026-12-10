-- =====================================================================
-- AeroState: 06_trigger_flights_derive.sql   (run as AEROSTATE)
-- Trigger T3: fills values that are calculated from other columns.
-- The limits (15, 60, 600 minutes) now come from AEROSTATE_RULES (file 10).
--   crs_dep_hour  : hour of the scheduled departure (0-23)
--   delay_category: CANCELLED / DIVERTED / SEVERE / DELAYED / ON_TIME
--   is_outlier    : 'Y' when a delay is over 600 minutes
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_flights_derive
-- BEFORE ... FOR EACH ROW: runs once per flight, just before it is saved, so
-- the values are stored together with the row. It also re-runs on an UPDATE
-- of any column it depends on, so these fields can never go out of date.
BEFORE INSERT OR UPDATE OF crs_dep_time, dep_delay, arr_delay, cancelled, diverted
ON flights
FOR EACH ROW
BEGIN
  -- First two digits of the HHMM time = hour of the day (used by question Q2)
  :NEW.crs_dep_hour := TO_NUMBER(SUBSTR(:NEW.crs_dep_time, 1, 2));

  -- Order matters: a cancelled or diverted flight has no real arrival delay,
  -- so those two cases are tested before the delay minutes.
  IF :NEW.cancelled = 'Y' THEN
    :NEW.delay_category := 'CANCELLED';
  ELSIF :NEW.diverted = 'Y' THEN
    :NEW.delay_category := 'DIVERTED';
  ELSIF :NEW.arr_delay IS NULL THEN
    -- no delay information: leave the category empty rather than guess
    :NEW.delay_category := NULL;
  ELSIF :NEW.arr_delay >= aerostate_rules.c_severe_minutes THEN
    :NEW.delay_category := 'SEVERE';
  ELSIF :NEW.arr_delay >= aerostate_rules.c_delayed_minutes THEN
    :NEW.delay_category := 'DELAYED';
  ELSE
    :NEW.delay_category := 'ON_TIME';
  END IF;

  -- Outlier flag: very long delays are kept (they really happened) but marked,
  -- so averages can exclude them if needed. NVL treats a missing delay as 0.
  IF NVL(:NEW.dep_delay, 0) > aerostate_rules.c_outlier_minutes
     OR NVL(:NEW.arr_delay, 0) > aerostate_rules.c_outlier_minutes THEN
    :NEW.is_outlier := 'Y';
  ELSE
    :NEW.is_outlier := 'N';
  END IF;
END trg_flights_derive;
/
SHOW ERRORS
