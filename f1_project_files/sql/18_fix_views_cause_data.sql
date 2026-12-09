CREATE OR REPLACE VIEW v_q1_circuit_collisions AS
WITH per_race AS (
    SELECT r.race_id,
           COUNT(*) AS starters,
           SUM(CASE WHEN s.status_category = 'COLLISION' THEN 1 ELSE 0 END) AS collisions
    FROM race_results r
    JOIN races ra ON ra.race_id = r.race_id
    JOIN status_codes s ON s.status_id = r.status_id
    WHERE r.status_id NOT IN (54, 136)
      AND ra.season_year <= 2022
    GROUP BY r.race_id
)
SELECT c.circuit_id,
       c.name AS circuit_name,
       c.country,
       COUNT(*) AS races_held,
       SUM(p.starters) AS starters,
       SUM(p.collisions) AS collisions,
       ROUND(100 * SUM(p.collisions) / SUM(p.starters), 2) AS collision_rate_pct,
       SUM(CASE WHEN p.collisions >= 2 THEN 1 ELSE 0 END) AS multi_car_races
FROM per_race p
JOIN races ra ON ra.race_id = p.race_id
JOIN circuits c ON c.circuit_id = ra.circuit_id
GROUP BY c.circuit_id, c.name, c.country;

CREATE OR REPLACE VIEW v_q2_constructor_failures AS
SELECT k.constructor_id,
       k.name AS constructor_name,
       ra.season_year,
       COUNT(*) AS entries,
       SUM(CASE WHEN s.status_category = 'ENGINE' THEN 1 ELSE 0 END) AS engine_failures,
       SUM(CASE WHEN s.status_category = 'GEARBOX' THEN 1 ELSE 0 END) AS gearbox_failures,
       SUM(CASE WHEN s.status_category = 'BRAKES' THEN 1 ELSE 0 END) AS brake_failures,
       SUM(CASE WHEN s.status_category = 'SUSPENSION' THEN 1 ELSE 0 END) AS suspension_failures,
       SUM(CASE WHEN s.status_category IN ('ENGINE', 'GEARBOX', 'BRAKES', 'SUSPENSION') THEN 1 ELSE 0 END) AS mechanical_failures,
       ROUND(100 * SUM(CASE WHEN s.status_category IN ('ENGINE', 'GEARBOX', 'BRAKES', 'SUSPENSION') THEN 1 ELSE 0 END) / COUNT(*), 2) AS failure_rate_pct
FROM race_results r
JOIN races ra ON ra.race_id = r.race_id
JOIN constructors k ON k.constructor_id = r.constructor_id
JOIN status_codes s ON s.status_id = r.status_id
WHERE r.status_id NOT IN (54, 136)
  AND ra.season_year <= 2022
GROUP BY k.constructor_id, k.name, ra.season_year;

CREATE OR REPLACE VIEW v_q3b_speed_dnf AS
SELECT c.circuit_id,
       c.name AS circuit_name,
       c.country,
       c.alt AS altitude_m,
       COUNT(*) AS entries,
       ROUND(100 * SUM(CASE WHEN s.status_category NOT IN ('FINISHED', 'LAPPED') THEN 1 ELSE 0 END) / COUNT(*), 2) AS dnf_rate_pct,
       ROUND(AVG(r.fastest_lap_speed), 3) AS avg_fastest_lap_speed,
       COUNT(r.fastest_lap_speed) AS speed_samples
FROM race_results r
JOIN races ra ON ra.race_id = r.race_id
JOIN circuits c ON c.circuit_id = ra.circuit_id
JOIN status_codes s ON s.status_id = r.status_id
WHERE r.status_id NOT IN (54, 136)
  AND ra.season_year BETWEEN 2004 AND 2024
GROUP BY c.circuit_id, c.name, c.country, c.alt;

CREATE OR REPLACE VIEW v_q4_era_dnf AS
SELECT era,
       COUNT(*) AS entries,
       SUM(is_dnf) AS dnfs,
       ROUND(100 * SUM(is_dnf) / COUNT(*), 2) AS dnf_rate_pct,
       ROUND(100 * SUM(is_mech) / SUM(cause_known), 2) AS mechanical_rate_pct,
       ROUND(100 * SUM(is_coll) / SUM(cause_known), 2) AS collision_rate_pct,
       SUM(cause_known) AS entries_with_known_cause
FROM (
    SELECT CASE WHEN ra.season_year <= 1980 THEN '1950-1980'
                WHEN ra.season_year <= 2013 THEN '1981-2013'
                ELSE '2014-2026' END AS era,
           CASE WHEN ra.season_year <= 2022 THEN 1 ELSE 0 END AS cause_known,
           CASE WHEN s.status_category NOT IN ('FINISHED', 'LAPPED') THEN 1 ELSE 0 END AS is_dnf,
           CASE WHEN ra.season_year <= 2022
                 AND s.status_category IN ('ENGINE', 'GEARBOX', 'BRAKES', 'SUSPENSION') THEN 1 ELSE 0 END AS is_mech,
           CASE WHEN ra.season_year <= 2022
                 AND s.status_category = 'COLLISION' THEN 1 ELSE 0 END AS is_coll
    FROM race_results r
    JOIN races ra ON ra.race_id = r.race_id
    JOIN status_codes s ON s.status_id = r.status_id
    WHERE r.status_id NOT IN (54, 136)
)
GROUP BY era;

SELECT * FROM v_q4_era_dnf ORDER BY era;

SELECT circuit_name, races_held, collisions, collision_rate_pct
FROM v_q1_circuit_collisions
WHERE races_held >= 5
ORDER BY collision_rate_pct DESC
FETCH FIRST 5 ROWS ONLY;

SELECT COUNT(*) AS circuits_2004_2024, SUM(entries) AS entries_2004_2024 FROM v_q3b_speed_dnf;
