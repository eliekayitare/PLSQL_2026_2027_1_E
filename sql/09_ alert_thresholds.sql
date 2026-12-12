INSERT INTO alert_thresholds (species_id, period_type, min_sightings, set_by)
SELECT sp.species_id, 'YEAR', v.n,
       (SELECT user_id FROM app_users WHERE username = 'admin1')
FROM   species sp
JOIN  (SELECT 'Balearica regulorum'     AS nm, 100 AS n FROM dual UNION ALL
       SELECT 'Terathopius ecaudatus',   40 FROM dual UNION ALL
       SELECT 'Necrosyrtes monachus',    38 FROM dual UNION ALL
       SELECT 'Polemaetus bellicosus',    6 FROM dual UNION ALL
       SELECT 'Gorilla beringei',         6 FROM dual UNION ALL
       SELECT 'Loxodonta africana',       5 FROM dual UNION ALL
       SELECT 'Bradypterus graueri',      8 FROM dual UNION ALL
       SELECT 'Gyps africanus',           2 FROM dual UNION ALL
       SELECT 'Trigonoceps occipitalis',  2 FROM dual UNION ALL
       SELECT 'Pan troglodytes',          1 FROM dual) v
  ON  v.nm = sp.species_name;

COMMIT;

SELECT sp.species_name, t.period_type, t.min_sightings
FROM alert_thresholds t JOIN species sp ON sp.species_id = t.species_id
ORDER BY t.min_sightings DESC;
