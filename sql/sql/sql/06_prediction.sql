-- One row per household: the facts we predict from, and the real answer
CREATE OR REPLACE VIEW v_poverty_features AS
SELECT h.household_id,
       h.hh_size,
       h.area_type_id,
       w.is_clean AS clean_water,
       CASE WHEN hs.electricity_type_id IN (1, 2) THEN 1 ELSE 0 END AS grid_electricity,
       head.education_level_id AS head_education,
       CASE WHEN hp.poverty_status IN ('POOR','EXTREME_POOR') THEN 1 ELSE 0 END AS is_poor,
       -- Fixed 80/20 split: the same household always lands in the same group
       CASE WHEN MOD(ORA_HASH(h.household_id), 5) = 0 THEN 'TEST' ELSE 'TRAIN' END AS data_set
FROM household_clean h
JOIN household_poverty_clean hp ON hp.household_id = h.household_id
JOIN household_service hs ON hs.household_id = h.household_id
JOIN water_source w ON w.water_source_id = hs.water_source_id
JOIN (SELECT pc.household_id, pc.education_level_id
      FROM person_clean pc
      JOIN eicv7_person ep ON pc.person_id = TO_CHAR(ep.hhid) || '-' || TO_CHAR(ep.pid)
      WHERE ep.s1q2 = 1) head ON head.household_id = h.household_id;