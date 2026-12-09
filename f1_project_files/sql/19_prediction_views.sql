CREATE OR REPLACE VIEW v_pred_entries AS
SELECT ra.season_year,
       ra.round_no,
       ra.circuit_id,
       r.constructor_id,
       CASE WHEN s.status_category IN ('ENGINE', 'GEARBOX', 'BRAKES', 'SUSPENSION') THEN 1 ELSE 0 END AS is_mech
FROM race_results r
JOIN races ra ON ra.race_id = r.race_id
JOIN status_codes s ON s.status_id = r.status_id
WHERE r.status_id NOT IN (54, 136)
  AND ra.season_year <= 2022;

CREATE OR REPLACE VIEW v_pred_next_season AS
SELECT DISTINCT ra.season_year,
       ra.round_no,
       ra.race_id,
       ra.circuit_id,
       c.name AS circuit_name,
       r.constructor_id,
       k.name AS constructor_name
FROM race_results r
JOIN races ra ON ra.race_id = r.race_id
JOIN circuits c ON c.circuit_id = ra.circuit_id
JOIN constructors k ON k.constructor_id = r.constructor_id
WHERE ra.season_year = 2023;

SELECT COUNT(*) AS training_rows, SUM(is_mech) AS mechanical_failures FROM v_pred_entries;

SELECT COUNT(*) AS next_season_rows,
       COUNT(DISTINCT constructor_id) AS constructors,
       COUNT(DISTINCT round_no) AS rounds
FROM v_pred_next_season;
