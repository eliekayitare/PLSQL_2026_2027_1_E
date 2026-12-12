=====================================================================
-- Question: how long (minutes) will a trip take, knowing only its length?
--   Method A: average speed.   minutes = km x (total minutes / total km)
--   Method B: linear regression. minutes = intercept + slope x km  (REGR_* functions)
=====================================================================

-- 1. One row per trip: stops, length, scheduled duration
SET SERVEROUTPU ON;
CREATE OR REPLACE VIEW v_trip_features AS
WITH seg AS (
  SELECT st.Trip_id, st.Stop_sequence, st.Arrival_secs, st.Departure_secs,
         s.Stop_lat AS lat, s.Stop_lon AS lon,
         LAG(s.Stop_lat) OVER (PARTITION BY st.Trip_id ORDER BY st.Stop_sequence) AS plat,
         LAG(s.Stop_lon) OVER (PARTITION BY st.Trip_id ORDER BY st.Stop_sequence) AS plon
  FROM Stop_Time st
  JOIN Stop s ON s.Stop_id = st.Stop_id
)
SELECT t.Trip_id, t.Route_id, r.Agency_id,
       COUNT(*)                                                    AS stops,
       ROUND(SUM(CASE WHEN seg.plat IS NOT NULL THEN
         2 * 6371 * ASIN(SQRT(
           POWER(SIN((seg.lat - seg.plat) * 3.14159265358979 / 360), 2)
           + COS(seg.plat * 3.14159265358979 / 180) * COS(seg.lat * 3.14159265358979 / 180)
             * POWER(SIN((seg.lon - seg.plon) * 3.14159265358979 / 360), 2))) END), 3) AS distance_km,
       ROUND((MAX(seg.Arrival_secs) - MIN(seg.Departure_secs)) / 60, 1) AS duration_min,
       CASE WHEN MOD(ORA_HASH(t.Trip_id), 10) < 7 THEN 'TRAIN' ELSE 'TEST' END AS dataset
FROM seg
JOIN Trip  t ON t.Trip_id  = seg.Trip_id
JOIN Route r ON r.Route_id = t.Route_id
GROUP BY t.Trip_id, t.Route_id, r.Agency_id
HAVING COUNT(*) >= 2
   AND SUM(CASE WHEN seg.plat IS NOT NULL THEN
         2 * 6371 * ASIN(SQRT(
           POWER(SIN((seg.lat - seg.plat) * 3.14159265358979 / 360), 2)
           + COS(seg.plat * 3.14159265358979 / 180) * COS(seg.lat * 3.14159265358979 / 180)
             * POWER(SIN((seg.lon - seg.plon) * 3.14159265358979 / 360), 2))) END) > 0
   AND (MAX(seg.Arrival_secs) - MIN(seg.Departure_secs)) / 60 BETWEEN 1 AND 300;

-- 2. Both models, learned on the training trips only
CREATE OR REPLACE VIEW v_pred_model AS
SELECT COUNT(*)                                          AS n_train,
       SUM(duration_min) / SUM(distance_km)              AS a_min_per_km,
       ROUND(SUM(distance_km) / SUM(duration_min) * 60, 2) AS a_avg_speed_kmh,
       REGR_SLOPE(duration_min, distance_km)             AS b_slope,
       REGR_INTERCEPT(duration_min, distance_km)         AS b_intercept,
       REGR_R2(duration_min, distance_km)                AS b_r2
FROM v_trip_features
WHERE dataset = 'TRAIN';

-- 3. Predictions and errors on the test trips
CREATE OR REPLACE VIEW v_pred_compare AS
SELECT f.Trip_id, f.Route_id, f.Agency_id, f.stops, f.distance_km, f.duration_min AS actual_min,
       ROUND(f.distance_km * m.a_min_per_km, 1)                       AS pred_a_min,
       ROUND(m.b_intercept + m.b_slope * f.distance_km, 1)            AS pred_b_min,
       ROUND(f.distance_km * m.a_min_per_km - f.duration_min, 1)      AS err_a,
       ROUND(m.b_intercept + m.b_slope * f.distance_km - f.duration_min, 1) AS err_b
FROM v_trip_features f CROSS JOIN v_pred_model m
WHERE f.dataset = 'TEST';

-- 4. Scores: the lower the better
CREATE OR REPLACE VIEW v_pred_scores AS
SELECT 'A: average speed' AS method, COUNT(*) AS n_test,
       ROUND(AVG(ABS(err_a)), 2) AS mae_min, ROUND(SQRT(AVG(err_a * err_a)), 2) AS rmse_min,
       ROUND(AVG(ABS(err_a) / actual_min) * 100, 1) AS mape_pct
FROM v_pred_compare
UNION ALL
SELECT 'B: linear regression', COUNT(*),
       ROUND(AVG(ABS(err_b)), 2), ROUND(SQRT(AVG(err_b * err_b)), 2),
       ROUND(AVG(ABS(err_b) / actual_min) * 100, 1)
FROM v_pred_compare;

-- 5. Package: use the better method to estimate a new trip
CREATE OR REPLACE PACKAGE pkg_predict AS
  FUNCTION estimate_minutes(p_km NUMBER, p_method VARCHAR2 DEFAULT 'B') RETURN NUMBER;  -- 'A' or 'B'
  PROCEDURE compare(p_km NUMBER);   -- prints both estimates and the winner
END pkg_predict;
/

CREATE OR REPLACE PACKAGE BODY pkg_predict AS
  FUNCTION estimate_minutes(p_km NUMBER, p_method VARCHAR2 DEFAULT 'B') RETURN NUMBER IS
    m v_pred_model%ROWTYPE;
  BEGIN
    IF p_km IS NULL OR p_km <= 0 THEN
      RAISE_APPLICATION_ERROR(-20013, 'Distance must be a positive number of kilometres.');
    END IF;
    IF UPPER(p_method) NOT IN ('A', 'B') THEN
      RAISE_APPLICATION_ERROR(-20013, 'Method must be A (average speed) or B (linear regression).');
    END IF;
    SELECT * INTO m FROM v_pred_model;
    RETURN ROUND(CASE WHEN UPPER(p_method) = 'A' THEN p_km * m.a_min_per_km
                      ELSE m.b_intercept + m.b_slope * p_km END, 1);
  END;

  PROCEDURE compare(p_km NUMBER) IS
    l_best v_pred_scores.method%TYPE;
  BEGIN
    SELECT method INTO l_best FROM (SELECT method FROM v_pred_scores ORDER BY mae_min) WHERE ROWNUM = 1;
    DBMS_OUTPUT.PUT_LINE('Trip of ' || p_km || ' km');
    DBMS_OUTPUT.PUT_LINE('  Method A (average speed)    : ' || estimate_minutes(p_km, 'A') || ' minutes');
    DBMS_OUTPUT.PUT_LINE('  Method B (linear regression): ' || estimate_minutes(p_km, 'B') || ' minutes');
    DBMS_OUTPUT.PUT_LINE('  More accurate on the test trips: ' || l_best);
  END;
END pkg_predict;
/
SHOW ERRORS

-- TESTS
SELECT * FROM v_pred_model;
SELECT * FROM v_pred_scores;
SELECT dataset, COUNT(*) FROM v_trip_features GROUP BY dataset;
SET SERVEROUTPUT ON
EXEC pkg_predict.compare(8);