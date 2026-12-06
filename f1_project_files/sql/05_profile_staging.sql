SELECT 1 AS n, 'results: finish_position missing' AS check_name, COUNT(*) AS rows_found
  FROM stg_results WHERE finish_position IS NULL OR finish_position = '\N'
UNION ALL SELECT 2, 'results: fastest_lap_speed missing', COUNT(*)
  FROM stg_results WHERE fastest_lap_speed IS NULL OR fastest_lap_speed = '\N'
UNION ALL SELECT 3, 'results: fastest_lap_speed not numeric', COUNT(*)
  FROM stg_results WHERE fastest_lap_speed IS NOT NULL AND fastest_lap_speed <> '\N'
   AND VALIDATE_CONVERSION(fastest_lap_speed AS NUMBER) = 0
UNION ALL SELECT 4, 'results: laps_completed missing or not numeric', COUNT(*)
  FROM stg_results WHERE VALIDATE_CONVERSION(laps_completed AS NUMBER) = 0
UNION ALL SELECT 5, 'results: points not numeric', COUNT(*)
  FROM stg_results WHERE VALIDATE_CONVERSION(points AS NUMBER) = 0
UNION ALL SELECT 6, 'results: duplicate result_id', COUNT(*) - COUNT(DISTINCT result_id)
  FROM stg_results
UNION ALL SELECT 7, 'results: race not in races', COUNT(*)
  FROM stg_results r WHERE NOT EXISTS (SELECT 1 FROM stg_races x WHERE x.race_id = r.race_id)
UNION ALL SELECT 8, 'results: driver not in drivers', COUNT(*)
  FROM stg_results r WHERE NOT EXISTS (SELECT 1 FROM stg_drivers x WHERE x.driver_id = r.driver_id)
UNION ALL SELECT 9, 'results: constructor not in constructors', COUNT(*)
  FROM stg_results r WHERE NOT EXISTS (SELECT 1 FROM stg_constructors x WHERE x.constructor_id = r.constructor_id)
UNION ALL SELECT 10, 'results: status not in status', COUNT(*)
  FROM stg_results r WHERE NOT EXISTS (SELECT 1 FROM stg_status x WHERE x.status_id = r.status_id)
UNION ALL SELECT 11, 'races: date not valid', COUNT(*)
  FROM stg_races WHERE VALIDATE_CONVERSION(race_date AS DATE, 'YYYY-MM-DD') = 0
UNION ALL SELECT 12, 'races: circuit not in circuits', COUNT(*)
  FROM stg_races r WHERE NOT EXISTS (SELECT 1 FROM stg_circuits x WHERE x.circuit_id = r.circuit_id)
UNION ALL SELECT 13, 'races: season not in seasons', COUNT(*)
  FROM stg_races r WHERE NOT EXISTS (SELECT 1 FROM stg_seasons x WHERE x.season_year = r.season_year)
UNION ALL SELECT 14, 'races: duplicate year and round', COUNT(*) - COUNT(DISTINCT season_year || '-' || round_no)
  FROM stg_races
UNION ALL SELECT 15, 'drivers: dob missing', COUNT(*)
  FROM stg_drivers WHERE dob IS NULL OR dob = '\N'
UNION ALL SELECT 16, 'drivers: dob present but not valid', COUNT(*)
  FROM stg_drivers WHERE dob IS NOT NULL AND dob <> '\N'
   AND VALIDATE_CONVERSION(dob AS DATE, 'YYYY-MM-DD') = 0
UNION ALL SELECT 17, 'drivers: duplicate driver_ref', COUNT(*) - COUNT(DISTINCT driver_ref)
  FROM stg_drivers
UNION ALL SELECT 18, 'constructors: duplicate constructor_ref', COUNT(*) - COUNT(DISTINCT constructor_ref)
  FROM stg_constructors
UNION ALL SELECT 19, 'circuits: altitude missing', COUNT(*)
  FROM stg_circuits WHERE alt IS NULL OR alt = '\N'
UNION ALL SELECT 20, 'circuits: altitude is 0', COUNT(*)
  FROM stg_circuits WHERE alt = '0'
UNION ALL SELECT 21, 'circuits: lat or lng not numeric', COUNT(*)
  FROM stg_circuits WHERE VALIDATE_CONVERSION(lat AS NUMBER) = 0 OR VALIDATE_CONVERSION(lng AS NUMBER) = 0
UNION ALL SELECT 22, 'pit_stops: lap not numeric or below 1', COUNT(*)
  FROM stg_pit_stops WHERE VALIDATE_CONVERSION(lap AS NUMBER) = 0 OR TO_NUMBER(lap DEFAULT 0 ON CONVERSION ERROR) < 1
UNION ALL SELECT 23, 'pit_stops: race or driver not found', COUNT(*)
  FROM stg_pit_stops p WHERE NOT EXISTS (SELECT 1 FROM stg_races x WHERE x.race_id = p.race_id)
   OR NOT EXISTS (SELECT 1 FROM stg_drivers x WHERE x.driver_id = p.driver_id)
UNION ALL SELECT 24, 'pit_stops: no result row for that driver in that race', COUNT(*)
  FROM stg_pit_stops p WHERE NOT EXISTS (SELECT 1 FROM stg_results r WHERE r.race_id = p.race_id AND r.driver_id = p.driver_id)
UNION ALL SELECT 25, 'pit_stops: lap above laps completed', COUNT(*)
  FROM stg_pit_stops p WHERE EXISTS (SELECT 1 FROM stg_results r WHERE r.race_id = p.race_id AND r.driver_id = p.driver_id
   AND TO_NUMBER(r.laps_completed DEFAULT NULL ON CONVERSION ERROR) < TO_NUMBER(p.lap DEFAULT NULL ON CONVERSION ERROR))
UNION ALL SELECT 26, 'pit_stops: duplicate race, driver and stop', COUNT(*) - COUNT(DISTINCT race_id || '-' || driver_id || '-' || stop_no)
  FROM stg_pit_stops
ORDER BY 1;
