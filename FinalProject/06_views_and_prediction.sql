-- =====================================================================
-- JetTurn: Single-Airline Aircraft Turnaround & Gate Readiness System
-- Author : Murerwa Hornella (ID 28229, Group E)
-- Course : INSY 8311 Database Development with PL/SQL
-- File   : 06_views_and_prediction.sql
-- =====================================================================

-- ------------------- ANALYTICAL VIEWS (5 questions) ------------------

-- Q1: Which part of the operational day has the most bottlenecks?
CREATE OR REPLACE VIEW v_delay_by_hour AS
SELECT TRUNC(sched_dep_minutes/60) AS hour_of_day,
       COUNT(*)                    AS total_flights,
       SUM(delay_flag)             AS delayed_flights,
       ROUND(SUM(delay_flag)*100/COUNT(*), 2) AS delay_pct
FROM   flights
GROUP  BY TRUNC(sched_dep_minutes/60);

-- Q2: Delay variance across aircraft types.
CREATE OR REPLACE VIEW v_delay_by_aircraft_type AS
SELECT a.aircraft_type,
       COUNT(f.flight_id)                        AS total_flights,
       SUM(f.delay_flag)                         AS delayed_flights,
       ROUND(SUM(f.delay_flag)*100/COUNT(*), 2)  AS delay_pct,
       ROUND(AVG(f.flight_length_min), 1)        AS avg_length_min
FROM   flights f
JOIN   aircraft a ON f.tail_number = a.tail_number
GROUP  BY a.aircraft_type;

-- Q3: On-time rate by operational shift.
CREATE OR REPLACE VIEW v_ontime_by_shift AS
SELECT CASE
         WHEN sched_dep_minutes BETWEEN 300  AND 719  THEN 'MORNING'
         WHEN sched_dep_minutes BETWEEN 720  AND 1079 THEN 'AFTERNOON'
         ELSE 'NIGHT'
       END AS shift_code,
       COUNT(*)                                            AS total_flights,
       SUM(CASE WHEN delay_flag=0 THEN 1 ELSE 0 END)       AS ontime_flights,
       ROUND(SUM(CASE WHEN delay_flag=0 THEN 1 ELSE 0 END)*100/COUNT(*), 2) AS ontime_pct
FROM   flights
GROUP  BY CASE
            WHEN sched_dep_minutes BETWEEN 300  AND 719  THEN 'MORNING'
            WHEN sched_dep_minutes BETWEEN 720  AND 1079 THEN 'AFTERNOON'
            ELSE 'NIGHT'
          END;

-- Q4: Delay rate by day of week.
CREATE OR REPLACE VIEW v_delay_by_dow AS
SELECT day_of_week,
       CASE day_of_week
         WHEN 1 THEN 'Monday'   WHEN 2 THEN 'Tuesday' WHEN 3 THEN 'Wednesday'
         WHEN 4 THEN 'Thursday' WHEN 5 THEN 'Friday'  WHEN 6 THEN 'Saturday'
         WHEN 7 THEN 'Sunday'
       END AS day_name,
       COUNT(*)                                 AS total_flights,
       SUM(delay_flag)                          AS delayed_flights,
       ROUND(SUM(delay_flag)*100/COUNT(*), 2)   AS delay_pct
FROM   flights
GROUP  BY day_of_week;

-- Q5: Top 10 routes with highest delay rates (minimum 100 flights).
CREATE OR REPLACE VIEW v_delay_by_route AS
SELECT * FROM (
  SELECT origin_airport, dest_airport,
         COUNT(*)                                 AS total_flights,
         SUM(delay_flag)                          AS delayed_flights,
         ROUND(SUM(delay_flag)*100/COUNT(*), 2)   AS delay_pct
  FROM   flights
  GROUP  BY origin_airport, dest_airport
  HAVING COUNT(*) >= 100
  ORDER  BY delay_pct DESC
) WHERE ROWNUM <= 10;

-- ------------------- PREDICTION (2 methods compared) -----------------

-- Lookup table to hold the stored prediction rates for both methods.
BEGIN EXECUTE IMMEDIATE 'DROP TABLE prediction_lookup_m1 PURGE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP TABLE prediction_lookup_m2 PURGE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE TABLE prediction_lookup_m1 (
  hour_of_day NUMBER(2) PRIMARY KEY,
  pred_prob   NUMBER(5,4)
);

CREATE TABLE prediction_lookup_m2 (
  hour_of_day NUMBER(2),
  day_of_week NUMBER(1),
  pred_prob   NUMBER(5,4),
  PRIMARY KEY (hour_of_day, day_of_week)
);

-- Build Method 1: hour-of-day only.
INSERT INTO prediction_lookup_m1 (hour_of_day, pred_prob)
SELECT TRUNC(sched_dep_minutes/60),
       ROUND(SUM(delay_flag)/COUNT(*), 4)
FROM   flights
GROUP  BY TRUNC(sched_dep_minutes/60);

-- Build Method 2: hour-of-day + day-of-week combined.
INSERT INTO prediction_lookup_m2 (hour_of_day, day_of_week, pred_prob)
SELECT TRUNC(sched_dep_minutes/60), day_of_week,
       ROUND(SUM(delay_flag)/COUNT(*), 4)
FROM   flights
GROUP  BY TRUNC(sched_dep_minutes/60), day_of_week;
COMMIT;

-- View that compares the two methods' accuracy on all flights.
CREATE OR REPLACE VIEW v_prediction_accuracy AS
SELECT 'Method 1 (hour only)' AS method,
       ROUND(AVG(CASE WHEN (m1.pred_prob >= 0.5 AND f.delay_flag = 1)
                      OR   (m1.pred_prob <  0.5 AND f.delay_flag = 0)
                      THEN 1 ELSE 0 END)*100, 2) AS accuracy_pct
FROM   flights f
JOIN   prediction_lookup_m1 m1 ON TRUNC(f.sched_dep_minutes/60) = m1.hour_of_day
UNION ALL
SELECT 'Method 2 (hour + DOW)',
       ROUND(AVG(CASE WHEN (m2.pred_prob >= 0.5 AND f.delay_flag = 1)
                      OR   (m2.pred_prob <  0.5 AND f.delay_flag = 0)
                      THEN 1 ELSE 0 END)*100, 2)
FROM   flights f
JOIN   prediction_lookup_m2 m2 ON TRUNC(f.sched_dep_minutes/60) = m2.hour_of_day
                              AND f.day_of_week = m2.day_of_week;

-- Procedure that uses the prediction to warn the user about a specific flight.
CREATE OR REPLACE PROCEDURE check_delay_risk(p_flight_id IN NUMBER) AS
  v_hour NUMBER;
  v_dow  NUMBER;
  v_risk NUMBER;
BEGIN
  jetturn_session.require_login;

  SELECT TRUNC(sched_dep_minutes/60), day_of_week
  INTO   v_hour, v_dow FROM flights WHERE flight_id = p_flight_id;

  SELECT pred_prob INTO v_risk FROM prediction_lookup_m2
  WHERE  hour_of_day = v_hour AND day_of_week = v_dow;

  DBMS_OUTPUT.PUT_LINE('Flight '||p_flight_id||
                       ' at hour '||v_hour||' on day '||v_dow||
                       ' - delay risk: '||ROUND(v_risk*100,1)||'%');

  IF v_risk >= 0.5 THEN
    DBMS_OUTPUT.PUT_LINE('*** HIGH DELAY RISK - prepare mitigation. ***');
    INSERT INTO alerts (alert_id, alert_type, flight_id, priority, message)
    VALUES (seq_alerts.NEXTVAL, 'HIGH_DELAY_RISK', p_flight_id, 'HIGH',
            'Predicted delay risk '||ROUND(v_risk*100,1)||'% exceeds 50% threshold.');
    COMMIT;
  ELSIF v_risk >= 0.35 THEN
    DBMS_OUTPUT.PUT_LINE('-- Moderate risk. Monitor.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('-- Low risk. Normal operations.');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Flight '||p_flight_id||' not found or no prediction available.');
END;
/

-- Verify objects compiled.
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN (
  'V_DELAY_BY_HOUR','V_DELAY_BY_AIRCRAFT_TYPE','V_ONTIME_BY_SHIFT',
  'V_DELAY_BY_DOW','V_DELAY_BY_ROUTE','V_PREDICTION_ACCURACY',
  'CHECK_DELAY_RISK','PREDICTION_LOOKUP_M1','PREDICTION_LOOKUP_M2'
)
ORDER BY object_name;
