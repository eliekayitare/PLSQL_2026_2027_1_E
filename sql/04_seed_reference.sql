-- 04_seed_reference.sql  (run in the wildlife connection)
-- Small fixed lists that do not come from the FAA file.

-- The 4 roles from the proposal
INSERT INTO roles (role_id, role_name) VALUES (1, 'REPORTER');
INSERT INTO roles (role_id, role_name) VALUES (2, 'WILDLIFE_OFFICER');
INSERT INTO roles (role_id, role_name) VALUES (3, 'SAFETY_ANALYST');
INSERT INTO roles (role_id, role_name) VALUES (4, 'ADMIN');

-- FAA damage codes (is_damaging = Y means rule 4 applies)
INSERT INTO damage_levels VALUES ('N',  'None',                       'N');
INSERT INTO damage_levels VALUES ('M',  'Minor',                      'Y');
INSERT INTO damage_levels VALUES ('M?', 'Uncertain level of damage',  'Y');
INSERT INTO damage_levels VALUES ('S',  'Substantial',                'Y');
INSERT INTO damage_levels VALUES ('D',  'Destroyed',                  'Y');

-- The 14 aircraft parts the FAA records (STR_ / DAM_ / ING_ columns)
INSERT INTO aircraft_parts VALUES ('RAD',      'Radome');
INSERT INTO aircraft_parts VALUES ('WINDSHLD', 'Windshield');
INSERT INTO aircraft_parts VALUES ('NOSE',     'Nose');
INSERT INTO aircraft_parts VALUES ('ENG1',     'Engine 1');
INSERT INTO aircraft_parts VALUES ('ENG2',     'Engine 2');
INSERT INTO aircraft_parts VALUES ('ENG3',     'Engine 3');
INSERT INTO aircraft_parts VALUES ('ENG4',     'Engine 4');
INSERT INTO aircraft_parts VALUES ('PROP',     'Propeller');
INSERT INTO aircraft_parts VALUES ('WING_ROT', 'Wing or rotor');
INSERT INTO aircraft_parts VALUES ('FUSE',     'Fuselage');
INSERT INTO aircraft_parts VALUES ('LG',       'Landing gear');
INSERT INTO aircraft_parts VALUES ('TAIL',     'Tail');
INSERT INTO aircraft_parts VALUES ('LGHTS',    'Lights');
INSERT INTO aircraft_parts VALUES ('OTHER',    'Other part');

COMMIT;
