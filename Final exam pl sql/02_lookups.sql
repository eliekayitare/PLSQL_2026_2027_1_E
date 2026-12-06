-- =============================================================
-- Clean Water Access Tracker
-- File   : 02_lookups.sql
-- Purpose: Reference data - provinces, 30 districts, DHS water
--          source codes (hv201), toilet codes (hv205), roles,
--          role permissions, starter users
-- =============================================================

INSERT INTO provinces VALUES (1, 'Kigali City');
INSERT INTO provinces VALUES (2, 'South');
INSERT INTO provinces VALUES (3, 'West');
INSERT INTO provinces VALUES (4, 'North');
INSERT INTO provinces VALUES (5, 'East');

INSERT INTO districts (district_id, province_id, district_name) VALUES (11, 1, 'Nyarugenge');
INSERT INTO districts (district_id, province_id, district_name) VALUES (12, 1, 'Gasabo');
INSERT INTO districts (district_id, province_id, district_name) VALUES (13, 1, 'Kicukiro');
INSERT INTO districts (district_id, province_id, district_name) VALUES (21, 2, 'Nyanza');
INSERT INTO districts (district_id, province_id, district_name) VALUES (22, 2, 'Gisagara');
INSERT INTO districts (district_id, province_id, district_name) VALUES (23, 2, 'Nyaruguru');
INSERT INTO districts (district_id, province_id, district_name) VALUES (24, 2, 'Huye');
INSERT INTO districts (district_id, province_id, district_name) VALUES (25, 2, 'Nyamagabe');
INSERT INTO districts (district_id, province_id, district_name) VALUES (26, 2, 'Ruhango');
INSERT INTO districts (district_id, province_id, district_name) VALUES (27, 2, 'Muhanga');
INSERT INTO districts (district_id, province_id, district_name) VALUES (28, 2, 'Kamonyi');
INSERT INTO districts (district_id, province_id, district_name) VALUES (31, 3, 'Karongi');
INSERT INTO districts (district_id, province_id, district_name) VALUES (32, 3, 'Rutsiro');
INSERT INTO districts (district_id, province_id, district_name) VALUES (33, 3, 'Rubavu');
INSERT INTO districts (district_id, province_id, district_name) VALUES (34, 3, 'Nyabihu');
INSERT INTO districts (district_id, province_id, district_name) VALUES (35, 3, 'Ngororero');
INSERT INTO districts (district_id, province_id, district_name) VALUES (36, 3, 'Rusizi');
INSERT INTO districts (district_id, province_id, district_name) VALUES (37, 3, 'Nyamasheke');
INSERT INTO districts (district_id, province_id, district_name) VALUES (41, 4, 'Rulindo');
INSERT INTO districts (district_id, province_id, district_name) VALUES (42, 4, 'Gakenke');
INSERT INTO districts (district_id, province_id, district_name) VALUES (43, 4, 'Musanze');
INSERT INTO districts (district_id, province_id, district_name) VALUES (44, 4, 'Burera');
INSERT INTO districts (district_id, province_id, district_name) VALUES (45, 4, 'Gicumbi');
INSERT INTO districts (district_id, province_id, district_name) VALUES (51, 5, 'Rwamagana');
INSERT INTO districts (district_id, province_id, district_name) VALUES (52, 5, 'Nyagatare');
INSERT INTO districts (district_id, province_id, district_name) VALUES (53, 5, 'Gatsibo');
INSERT INTO districts (district_id, province_id, district_name) VALUES (54, 5, 'Kayonza');
INSERT INTO districts (district_id, province_id, district_name) VALUES (55, 5, 'Kirehe');
INSERT INTO districts (district_id, province_id, district_name) VALUES (56, 5, 'Ngoma');
INSERT INTO districts (district_id, province_id, district_name) VALUES (57, 5, 'Bugesera');

INSERT INTO water_sources VALUES (11, 'Piped into dwelling',            'SAFE');
INSERT INTO water_sources VALUES (12, 'Piped to yard/plot',             'SAFE');
INSERT INTO water_sources VALUES (13, 'Piped to neighbour',             'SAFE');
INSERT INTO water_sources VALUES (14, 'Public tap/standpipe',           'SAFE');
INSERT INTO water_sources VALUES (21, 'Tube well or borehole',          'SAFE');
INSERT INTO water_sources VALUES (31, 'Protected well',                 'SAFE');
INSERT INTO water_sources VALUES (32, 'Unprotected well',               'UNSAFE');
INSERT INTO water_sources VALUES (41, 'Protected spring',               'SAFE');
INSERT INTO water_sources VALUES (42, 'Unprotected spring',             'UNSAFE');
INSERT INTO water_sources VALUES (43, 'River/dam/lake/pond/stream',     'UNSAFE');
INSERT INTO water_sources VALUES (51, 'Rainwater',                      'SAFE');
INSERT INTO water_sources VALUES (61, 'Tanker truck',                   'SAFE');
INSERT INTO water_sources VALUES (62, 'Cart with small tank',           'SAFE');
INSERT INTO water_sources VALUES (71, 'Bottled water',                  'SAFE');
INSERT INTO water_sources VALUES (96, 'Other',                          'UNSAFE');

INSERT INTO toilet_types VALUES (11, 'Flush to piped sewer',           'Y');
INSERT INTO toilet_types VALUES (12, 'Flush to septic tank',           'Y');
INSERT INTO toilet_types VALUES (13, 'Flush to pit latrine',           'Y');
INSERT INTO toilet_types VALUES (14, 'Flush to somewhere else',        'N');
INSERT INTO toilet_types VALUES (15, 'Flush, don''t know where',       'N');
INSERT INTO toilet_types VALUES (21, 'Ventilated improved pit latrine','Y');
INSERT INTO toilet_types VALUES (22, 'Pit latrine with slab',          'Y');
INSERT INTO toilet_types VALUES (23, 'Pit latrine without slab',       'N');
INSERT INTO toilet_types VALUES (31, 'No facility/bush/field',         'N');
INSERT INTO toilet_types VALUES (41, 'Composting toilet',              'Y');
INSERT INTO toilet_types VALUES (42, 'Bucket toilet',                  'N');
INSERT INTO toilet_types VALUES (43, 'Hanging toilet',                 'N');
INSERT INTO toilet_types VALUES (96, 'Other',                          'N');

INSERT INTO roles VALUES (1, 'CITIZEN',        'Views water situation in own district');
INSERT INTO roles VALUES (2, 'WATER_OFFICER',  'Creates, updates and closes water projects');
INSERT INTO roles VALUES (3, 'HEALTH_ANALYST', 'Runs reports and predictions');
INSERT INTO roles VALUES (4, 'ADMIN',          'Manages users and data loading');

INSERT INTO role_permissions VALUES (1, 'VIEW_DISTRICT');
INSERT INTO role_permissions VALUES (1, 'ASK_AI');
INSERT INTO role_permissions VALUES (2, 'VIEW_DISTRICT');
INSERT INTO role_permissions VALUES (2, 'CREATE_PROJECT');
INSERT INTO role_permissions VALUES (2, 'UPDATE_PROJECT');
INSERT INTO role_permissions VALUES (2, 'CLOSE_PROJECT');
INSERT INTO role_permissions VALUES (2, 'ASK_AI');
INSERT INTO role_permissions VALUES (3, 'VIEW_DISTRICT');
INSERT INTO role_permissions VALUES (3, 'RUN_REPORT');
INSERT INTO role_permissions VALUES (3, 'RUN_PREDICTION');
INSERT INTO role_permissions VALUES (3, 'ASK_AI');
INSERT INTO role_permissions VALUES (4, 'VIEW_DISTRICT');
INSERT INTO role_permissions VALUES (4, 'MANAGE_USERS');
INSERT INTO role_permissions VALUES (4, 'LOAD_DATA');
INSERT INTO role_permissions VALUES (4, 'RUN_REPORT');

INSERT INTO app_users (username, full_name, role_id, district_id) VALUES ('admin',    'System Admin',   4, NULL);
INSERT INTO app_users (username, full_name, role_id, district_id) VALUES ('officer1', 'Jean Habimana',  2, NULL);
INSERT INTO app_users (username, full_name, role_id, district_id) VALUES ('analyst1', 'Alice Mukamana', 3, NULL);
INSERT INTO app_users (username, full_name, role_id, district_id) VALUES ('citizen1', 'Eric Niyonzima', 1, 25);
INSERT INTO app_users (username, full_name, role_id, district_id, is_active) VALUES ('officer2', 'Grace Uwase (left)', 2, NULL, 'N');

COMMIT;