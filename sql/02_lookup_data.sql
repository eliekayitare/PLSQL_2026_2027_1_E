-- 02_lookup_data.sql
-- Fills the location and area lookup tables.
-- Run after 01_tables.sql. Run it only once, or you get ORA-00001 (duplicate).

-- Area types (codes from EICV7: 1 = Urban, 2 = Rural)
INSERT INTO area_type (area_type_id, area_name) VALUES (1, 'Urban');
INSERT INTO area_type (area_type_id, area_name) VALUES (2, 'Rural');

-- Provinces
INSERT INTO province (province_id, province_name) VALUES (1, 'Kigali City');
INSERT INTO province (province_id, province_name) VALUES (2, 'Southern');
INSERT INTO province (province_id, province_name) VALUES (3, 'Western');
INSERT INTO province (province_id, province_name) VALUES (4, 'Northern');
INSERT INTO province (province_id, province_name) VALUES (5, 'Eastern');

-- Districts (first digit of the code = province)
INSERT INTO district (district_id, province_id, district_name) VALUES (11, 1, 'Nyarugenge');
INSERT INTO district (district_id, province_id, district_name) VALUES (12, 1, 'Gasabo');
INSERT INTO district (district_id, province_id, district_name) VALUES (13, 1, 'Kicukiro');
INSERT INTO district (district_id, province_id, district_name) VALUES (21, 2, 'Nyanza');
INSERT INTO district (district_id, province_id, district_name) VALUES (22, 2, 'Gisagara');
INSERT INTO district (district_id, province_id, district_name) VALUES (23, 2, 'Nyaruguru');
INSERT INTO district (district_id, province_id, district_name) VALUES (24, 2, 'Huye');
INSERT INTO district (district_id, province_id, district_name) VALUES (25, 2, 'Nyamagabe');
INSERT INTO district (district_id, province_id, district_name) VALUES (26, 2, 'Ruhango');
INSERT INTO district (district_id, province_id, district_name) VALUES (27, 2, 'Muhanga');
INSERT INTO district (district_id, province_id, district_name) VALUES (28, 2, 'Kamonyi');
INSERT INTO district (district_id, province_id, district_name) VALUES (31, 3, 'Karongi');
INSERT INTO district (district_id, province_id, district_name) VALUES (32, 3, 'Rutsiro');
INSERT INTO district (district_id, province_id, district_name) VALUES (33, 3, 'Rubavu');
INSERT INTO district (district_id, province_id, district_name) VALUES (34, 3, 'Nyabihu');
INSERT INTO district (district_id, province_id, district_name) VALUES (35, 3, 'Ngororero');
INSERT INTO district (district_id, province_id, district_name) VALUES (36, 3, 'Rusizi');
INSERT INTO district (district_id, province_id, district_name) VALUES (37, 3, 'Nyamasheke');
INSERT INTO district (district_id, province_id, district_name) VALUES (41, 4, 'Rulindo');
INSERT INTO district (district_id, province_id, district_name) VALUES (42, 4, 'Gakenke');
INSERT INTO district (district_id, province_id, district_name) VALUES (43, 4, 'Musanze');
INSERT INTO district (district_id, province_id, district_name) VALUES (44, 4, 'Burera');
INSERT INTO district (district_id, province_id, district_name) VALUES (45, 4, 'Gicumbi');
INSERT INTO district (district_id, province_id, district_name) VALUES (51, 5, 'Rwamagana');
INSERT INTO district (district_id, province_id, district_name) VALUES (52, 5, 'Nyagatare');
INSERT INTO district (district_id, province_id, district_name) VALUES (53, 5, 'Gatsibo');
INSERT INTO district (district_id, province_id, district_name) VALUES (54, 5, 'Kayonza');
INSERT INTO district (district_id, province_id, district_name) VALUES (55, 5, 'Kirehe');
INSERT INTO district (district_id, province_id, district_name) VALUES (56, 5, 'Ngoma');
INSERT INTO district (district_id, province_id, district_name) VALUES (57, 5, 'Bugesera');

-- Education levels (codes from s4aq2; 0 = never attended school)
INSERT INTO education_level (education_level_id, education_name) VALUES (0, 'No schooling');
INSERT INTO education_level (education_level_id, education_name) VALUES (1, 'ECD');
INSERT INTO education_level (education_level_id, education_name) VALUES (2, 'Nursery');
INSERT INTO education_level (education_level_id, education_name) VALUES (3, 'Primary');
INSERT INTO education_level (education_level_id, education_name) VALUES (4, 'Ingoboka / Vocational training');
INSERT INTO education_level (education_level_id, education_name) VALUES (5, 'Lower secondary');
INSERT INTO education_level (education_level_id, education_name) VALUES (6, 'Upper secondary');
INSERT INTO education_level (education_level_id, education_name) VALUES (7, 'Tertiary');
COMMIT;

--
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (1,  'Piped into dwelling', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (2,  'Piped into compound/yard', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (3,  'Piped to neighbour household', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (4,  'Public tap/standpipe', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (5,  'Tube well/borehole', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (6,  'Protected spring', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (7,  'Unprotected spring', 0);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (8,  'Protected well', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (9,  'Unprotected well', 0);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (10, 'Rain water', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (11, 'Tanker truck', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (12, 'River/stream/irrigation channel', 0);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (13, 'Lake/pond/surface water', 0);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (14, 'Bottled water', 1);
INSERT INTO water_source (water_source_id, source_name, is_clean) VALUES (99, 'Other', 0);
COMMIT;

COMMIT;