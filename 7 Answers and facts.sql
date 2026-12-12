-- Q1  Shortest and longest headway (minutes) in the morning and evening peaks, per route
CREATE OR REPLACE VIEW v_q1_peak_headway AS
SELECT r.Route_id, r.Route_name, r.Agency_id, p.Peak,
       ROUND(MIN(f.Headway_secs) / 60, 1) AS shortest_min,
       ROUND(MAX(f.Headway_secs) / 60, 1) AS longest_min,
       COUNT(*)                           AS windows
FROM Frequency f
JOIN Trip  t ON t.Trip_id  = f.Trip_id
JOIN Route r ON r.Route_id = t.Route_id
JOIN (SELECT 'Morning' AS Peak, 21600 AS s, 32400 AS e FROM dual
      UNION ALL
      SELECT 'Evening', 57600, 68400 FROM dual) p
  ON f.Start_secs < p.e AND f.End_secs > p.s
GROUP BY r.Route_id, r.Route_name, r.Agency_id, p.Peak;

-- Q2  Routes, trips and stops per agency
CREATE OR REPLACE VIEW v_q2_agency_summary AS
SELECT a.Agency_id, a.Agency_name,
       (SELECT COUNT(*) FROM Route r WHERE r.Agency_id = a.Agency_id) AS routes,
       (SELECT COUNT(*) FROM Trip t JOIN Route r ON r.Route_id = t.Route_id
         WHERE r.Agency_id = a.Agency_id) AS trips,
       (SELECT COUNT(DISTINCT st.Stop_id) FROM Stop_Time st
          JOIN Trip t  ON t.Trip_id  = st.Trip_id
          JOIN Route r ON r.Route_id = t.Route_id
         WHERE r.Agency_id = a.Agency_id) AS stops
FROM Agency a;

-- Q3a  Average fare per agency
CREATE OR REPLACE VIEW v_q3_avg_fare AS
SELECT a.Agency_id, a.Agency_name,
       COUNT(f.Fare_id)          AS fares,
       ROUND(AVG(f.Price), 0)    AS avg_price_rwf,
       MIN(f.Price)              AS min_price_rwf,
       MAX(f.Price)              AS max_price_rwf
FROM Agency a LEFT JOIN Fare_Attribute f ON f.Agency_id = a.Agency_id
GROUP BY a.Agency_id, a.Agency_name;

-- Q3b  Routes with no fare
CREATE OR REPLACE VIEW v_q3_routes_no_fare AS
SELECT r.Route_id, r.Route_name, r.Agency_id
FROM Route r
WHERE NOT EXISTS (SELECT 1 FROM Fare_rule fr WHERE fr.Route_id = r.Route_id);

-- Q4  Stops served by the most routes
CREATE OR REPLACE VIEW v_q4_busiest_stops AS
SELECT s.Stop_id, s.Stop_name,
       COUNT(DISTINCT t.Route_id) AS routes_serving,
       COUNT(DISTINCT t.Trip_id)  AS trips_serving,
       RANK() OVER (ORDER BY COUNT(DISTINCT t.Route_id) DESC) AS rank_no
FROM Stop s
JOIN Stop_Time st ON st.Stop_id = s.Stop_id
JOIN Trip t       ON t.Trip_id  = st.Trip_id
GROUP BY s.Stop_id, s.Stop_name;

-- Q5  Next bus: every departure from every stop (filter by stop and time)
CREATE OR REPLACE VIEW v_q5_departures AS
SELECT st.Stop_id, s.Stop_name, r.Route_id, r.Route_name, t.Trip_id, st.Departure_secs,
       TO_CHAR(TRUNC(st.Departure_secs / 3600), 'FM00') || ':' ||
       TO_CHAR(TRUNC(MOD(st.Departure_secs, 3600) / 60), 'FM00') AS departure_time
FROM Stop_Time st
JOIN Stop  s ON s.Stop_id  = st.Stop_id
JOIN Trip  t ON t.Trip_id  = st.Trip_id
JOIN Route r ON r.Route_id = t.Route_id;

-- Q6  Routes with data errors: no fare, or trips running under an expired service
CREATE OR REPLACE VIEW v_q6_route_errors AS
SELECT r.Route_id, r.Route_name, r.Agency_id,
       CASE WHEN NOT EXISTS (SELECT 1 FROM Fare_rule fr WHERE fr.Route_id = r.Route_id)
            THEN 'YES' ELSE 'NO' END AS missing_fare,
       (SELECT COUNT(*) FROM Trip t WHERE t.Route_id = r.Route_id) AS trips,
       (SELECT COUNT(*) FROM Trip t JOIN Service_Calender sc ON sc.Service_id = t.Service_id
         WHERE t.Route_id = r.Route_id AND sc.Service_flag = 'EXPIRED') AS trips_on_expired_service
FROM Route r
WHERE NOT EXISTS (SELECT 1 FROM Fare_rule fr WHERE fr.Route_id = r.Route_id)
   OR EXISTS (SELECT 1 FROM Trip t JOIN Service_Calender sc ON sc.Service_id = t.Service_id
               WHERE t.Route_id = r.Route_id AND sc.Service_flag = 'EXPIRED');

--TESTS
SELECT * FROM v_q2_agency_summary;
SELECT * FROM v_q3_avg_fare;
SELECT * FROM v_q4_busiest_stops WHERE rank_no <= 10 ORDER BY rank_no;
SELECT * FROM v_q1_peak_headway ORDER BY Route_id, Peak;
SELECT COUNT(*) FROM v_q3_routes_no_fare;
SELECT COUNT(*) AS routes_with_errors, SUM(trips_on_expired_service) AS trips_expired FROM v_q6_route_errors;