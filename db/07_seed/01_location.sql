-- Provinces and districts with the official EICV7 codes (read from the EICV7 value labels).
INSERT INTO location (location_code, name, location_type) VALUES (1, 'Kigali City',       'PROVINCE');
INSERT INTO location (location_code, name, location_type) VALUES (2, 'Southern Province', 'PROVINCE');
INSERT INTO location (location_code, name, location_type) VALUES (3, 'Western Province',  'PROVINCE');
INSERT INTO location (location_code, name, location_type) VALUES (4, 'Northern Province', 'PROVINCE');
INSERT INTO location (location_code, name, location_type) VALUES (5, 'Eastern Province',  'PROVINCE');

-- A district's province is the first digit of its code (district 24 -> province 2),
-- so one INSERT ... SELECT finds every parent.
INSERT INTO location (location_code, name, location_type, parent_id)
SELECT d.code, d.name, 'DISTRICT', p.location_id
FROM (
  SELECT 11 code, 'Nyarugenge' name FROM dual UNION ALL SELECT 12, 'Gasabo'     FROM dual UNION ALL
  SELECT 13, 'Kicukiro'   FROM dual UNION ALL SELECT 21, 'Nyanza'     FROM dual UNION ALL
  SELECT 22, 'Gisagara'   FROM dual UNION ALL SELECT 23, 'Nyaruguru'  FROM dual UNION ALL
  SELECT 24, 'Huye'       FROM dual UNION ALL SELECT 25, 'Nyamagabe'  FROM dual UNION ALL
  SELECT 26, 'Ruhango'    FROM dual UNION ALL SELECT 27, 'Muhanga'    FROM dual UNION ALL
  SELECT 28, 'Kamonyi'    FROM dual UNION ALL SELECT 31, 'Karongi'    FROM dual UNION ALL
  SELECT 32, 'Rutsiro'    FROM dual UNION ALL SELECT 33, 'Rubavu'     FROM dual UNION ALL
  SELECT 34, 'Nyabihu'    FROM dual UNION ALL SELECT 35, 'Ngororero'  FROM dual UNION ALL
  SELECT 36, 'Rusizi'     FROM dual UNION ALL SELECT 37, 'Nyamasheke' FROM dual UNION ALL
  SELECT 41, 'Rulindo'    FROM dual UNION ALL SELECT 42, 'Gakenke'    FROM dual UNION ALL
  SELECT 43, 'Musanze'    FROM dual UNION ALL SELECT 44, 'Burera'     FROM dual UNION ALL
  SELECT 45, 'Gicumbi'    FROM dual UNION ALL SELECT 51, 'Rwamagana'  FROM dual UNION ALL
  SELECT 52, 'Nyagatare'  FROM dual UNION ALL SELECT 53, 'Gatsibo'    FROM dual UNION ALL
  SELECT 54, 'Kayonza'    FROM dual UNION ALL SELECT 55, 'Kirehe'     FROM dual UNION ALL
  SELECT 56, 'Ngoma'      FROM dual UNION ALL SELECT 57, 'Bugesera'   FROM dual
) d
JOIN location p ON p.location_type = 'PROVINCE' AND p.location_code = TRUNC(d.code / 10);
COMMIT;
