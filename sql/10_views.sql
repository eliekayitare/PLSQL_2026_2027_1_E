-- 10_views.sql  (run in the wildlife connection, with F5)
-- One view per proposal question. The notebook draws its charts from these views.

------------------------------------------------------------------
-- Base view: one row per strike, with names instead of codes
------------------------------------------------------------------
CREATE OR REPLACE VIEW v_strike_facts AS
SELECT s.strike_id,
       s.strike_date,
       EXTRACT(YEAR  FROM s.strike_date)  AS strike_year,
       EXTRACT(MONTH FROM s.strike_date)  AS strike_month,
       s.time_of_day,
       s.airport_id,
       a.airport_name,
       a.state,
       s.species_id,
       sp.species_name,
       sp.size_class,
       f.phase_name,
       s.height_ft,
       s.damage_code,
       NVL(d.is_damaging, 'N')            AS is_damaging,
       CASE WHEN d.is_damaging = 'Y' THEN 1 ELSE 0 END AS damaging_flag,
       s.cost_repairs
FROM   strikes s
JOIN   airports      a  ON a.airport_id  = s.airport_id
JOIN   species       sp ON sp.species_id = s.species_id
LEFT   JOIN flight_phases f ON f.phase_id    = s.phase_id
LEFT   JOIN damage_levels d ON d.damage_code = s.damage_code;

------------------------------------------------------------------
-- Q1: Which airports have the most damaging strikes?
------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q1_airport_damage AS
SELECT airport_id,
       airport_name,
       COUNT(*)                                     AS strikes,
       SUM(damaging_flag)                           AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
GROUP  BY airport_id, airport_name;

------------------------------------------------------------------
-- Q2: Which months and times of day are the most dangerous?
------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q2_month AS
SELECT strike_month,
       TO_CHAR(TO_DATE(strike_month, 'MM'), 'Mon') AS month_name,
       COUNT(*)                                     AS strikes,
       SUM(damaging_flag)                           AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
GROUP  BY strike_month;

CREATE OR REPLACE VIEW v_q2_time_of_day AS
SELECT time_of_day,
       COUNT(*)                                     AS strikes,
       SUM(damaging_flag)                           AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
WHERE  time_of_day IS NOT NULL
GROUP  BY time_of_day;

------------------------------------------------------------------
-- Q3: Which species cause the most damage?
--     (only species with at least 500 strikes, so the rate is reliable)
------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q3_species_damage AS
SELECT species_id,
       species_name,
       size_class,
       COUNT(*)                                     AS strikes,
       SUM(damaging_flag)                           AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
GROUP  BY species_id, species_name, size_class
HAVING COUNT(*) >= 500;

CREATE OR REPLACE VIEW v_q3_size_damage AS
SELECT size_class,
       COUNT(*)                                     AS strikes,
       SUM(damaging_flag)                           AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
WHERE  size_class IS NOT NULL
GROUP  BY size_class;

------------------------------------------------------------------
-- Q4: Which flight phase has the most strikes?
------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q4_phase AS
SELECT phase_name,
       COUNT(*)                                     AS strikes,
       SUM(damaging_flag)                           AS damaging_strikes,
       ROUND(100 * SUM(damaging_flag) / COUNT(*), 1) AS damage_rate_pct
FROM   v_strike_facts
WHERE  phase_name IS NOT NULL
GROUP  BY phase_name
HAVING COUNT(*) >= 100;

------------------------------------------------------------------
-- Q5 (prediction input): strikes per month, complete months only.
-- The FAA data is complete up to August 2026; later months are still being reported.
------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q5_monthly_strikes AS
SELECT TRUNC(strike_date, 'MM') AS month_start,
       COUNT(*)                 AS strikes
FROM   v_strike_facts
WHERE  strike_date < DATE '2026-09-01'
GROUP  BY TRUNC(strike_date, 'MM');

------------------------------------------------------------------
-- Quick checks (Ctrl+Enter each)
------------------------------------------------------------------
-- SELECT * FROM v_q1_airport_damage ORDER BY damaging_strikes DESC FETCH FIRST 10 ROWS ONLY;
-- SELECT * FROM v_q2_month ORDER BY strike_month;
-- SELECT * FROM v_q2_time_of_day ORDER BY damage_rate_pct DESC;
-- SELECT * FROM v_q3_species_damage ORDER BY damage_rate_pct DESC FETCH FIRST 10 ROWS ONLY;
-- SELECT * FROM v_q3_size_damage ORDER BY damage_rate_pct DESC;
-- SELECT * FROM v_q4_phase ORDER BY strikes DESC;
-- SELECT * FROM v_q5_monthly_strikes ORDER BY month_start DESC FETCH FIRST 12 ROWS ONLY;
