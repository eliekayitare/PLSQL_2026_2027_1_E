-- Reference and lookup data (run as EQ_APP)

-- Magnitude classes [min, max)
INSERT INTO magnitude_classes VALUES (1, 'Minor',    -1.00,  4.00);
INSERT INTO magnitude_classes VALUES (2, 'Light',     4.00,  5.00);
INSERT INTO magnitude_classes VALUES (3, 'Moderate',  5.00,  6.00);
INSERT INTO magnitude_classes VALUES (4, 'Strong',    6.00,  7.00);
INSERT INTO magnitude_classes VALUES (5, 'Major',     7.00,  8.00);
INSERT INTO magnitude_classes VALUES (6, 'Great',     8.00, 10.01);

-- Depth classes [min, max)
INSERT INTO depth_classes VALUES (1, 'Shallow',      -10.00,  70.00);
INSERT INTO depth_classes VALUES (2, 'Intermediate',  70.00, 300.00);
INSERT INTO depth_classes VALUES (3, 'Deep',         300.00, 800.01);

-- Common magnitude types; unknown types are added automatically during load.
INSERT INTO magnitude_types VALUES ('mw',  'Moment magnitude',                 'Y');
INSERT INTO magnitude_types VALUES ('mww', 'Moment magnitude (W-phase)',       'Y');
INSERT INTO magnitude_types VALUES ('mwc', 'Moment magnitude (centroid)',      'Y');
INSERT INTO magnitude_types VALUES ('mwb', 'Moment magnitude (body wave)',     'Y');
INSERT INTO magnitude_types VALUES ('mwr', 'Moment magnitude (regional)',      'Y');
INSERT INTO magnitude_types VALUES ('mb',  'Body-wave magnitude',              'N');
INSERT INTO magnitude_types VALUES ('ms',  'Surface-wave magnitude',           'N');
INSERT INTO magnitude_types VALUES ('ml',  'Local (Richter) magnitude',        'N');
INSERT INTO magnitude_types VALUES ('md',  'Duration magnitude',               'N');

-- Roles
INSERT INTO roles (role_name, description) VALUES ('ADMIN',   'Manages users, thresholds and data loads');
INSERT INTO roles (role_name, description) VALUES ('ANALYST', 'Reviews events, handles alerts, runs forecasts');
INSERT INTO roles (role_name, description) VALUES ('OFFICER', 'Disaster-management officer: views alerts and reports');

-- Region aliases for common USGS abbreviations
INSERT INTO regions (region_name) VALUES ('California');
INSERT INTO regions (region_name) VALUES ('Nevada');
INSERT INTO regions (region_name) VALUES ('Alaska');
INSERT INTO regions (region_name) VALUES ('Hawaii');
INSERT INTO regions (region_name) VALUES ('Mexico');

INSERT INTO region_aliases SELECT 'CA', region_id FROM regions WHERE region_name = 'California';
INSERT INTO region_aliases SELECT 'NV', region_id FROM regions WHERE region_name = 'Nevada';
INSERT INTO region_aliases SELECT 'AK', region_id FROM regions WHERE region_name = 'Alaska';
INSERT INTO region_aliases SELECT 'HI', region_id FROM regions WHERE region_name = 'Hawaii';
INSERT INTO region_aliases SELECT 'MX', region_id FROM regions WHERE region_name = 'Mexico';

INSERT INTO regions (region_name) VALUES ('Oregon');
INSERT INTO regions (region_name) VALUES ('Montana');
INSERT INTO regions (region_name) VALUES ('New Mexico');
INSERT INTO regions (region_name) VALUES ('Washington');
INSERT INTO regions (region_name) VALUES ('Idaho');

INSERT INTO region_aliases SELECT 'OR', region_id FROM regions WHERE region_name = 'Oregon';
INSERT INTO region_aliases SELECT 'MT', region_id FROM regions WHERE region_name = 'Montana';
INSERT INTO region_aliases SELECT 'NM', region_id FROM regions WHERE region_name = 'New Mexico';
INSERT INTO region_aliases SELECT 'WA', region_id FROM regions WHERE region_name = 'Washington';
INSERT INTO region_aliases SELECT 'ID', region_id FROM regions WHERE region_name = 'Idaho';


COMMIT;
