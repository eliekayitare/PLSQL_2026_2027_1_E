SET DEFINE OFF

INSERT INTO roles (role_code, role_name, description)
VALUES ('ADMIN', 'System administrator', 'Manages users, sites, the data load and the prediction model');
INSERT INTO roles (role_code, role_name, description)
VALUES ('INSPECTOR', 'Food-safety inspector', 'Approves risky sales, quarantines, releases and disposes beef, closes alerts');
INSERT INTO roles (role_code, role_name, description)
VALUES ('BUTCHER', 'Butcher / market vendor', 'Registers and monitors beef at their own site and records sales');
INSERT INTO roles (role_code, role_name, description)
VALUES ('TECHNICIAN', 'Sensor technician', 'Registers and calibrates e-nose devices and submits sensor readings');

INSERT INTO role_permissions (role_id, action_code)
SELECT r.role_id, p.action_code
FROM   roles r
JOIN  (SELECT 'ADMIN' AS role_code, 'MANAGE_USERS' AS action_code FROM dual UNION ALL
       SELECT 'ADMIN',      'MANAGE_SITES'      FROM dual UNION ALL
       SELECT 'ADMIN',      'RUN_LOAD'          FROM dual UNION ALL
       SELECT 'ADMIN',      'TRAIN_MODEL'       FROM dual UNION ALL
       SELECT 'ADMIN',      'MANAGE_DEVICES'    FROM dual UNION ALL
       SELECT 'ADMIN',      'VIEW_ALL_SITES'    FROM dual UNION ALL
       SELECT 'ADMIN',      'VIEW_REPORTS'      FROM dual UNION ALL
       SELECT 'ADMIN',      'ASK_AI'            FROM dual UNION ALL
       SELECT 'INSPECTOR',  'END_MONITORING'    FROM dual UNION ALL
       SELECT 'INSPECTOR',  'ACK_ALERT'         FROM dual UNION ALL
       SELECT 'INSPECTOR',  'APPROVE_SALE'      FROM dual UNION ALL
       SELECT 'INSPECTOR',  'QUARANTINE_BATCH'  FROM dual UNION ALL
       SELECT 'INSPECTOR',  'RELEASE_BATCH'     FROM dual UNION ALL
       SELECT 'INSPECTOR',  'DISPOSE_BATCH'     FROM dual UNION ALL
       SELECT 'INSPECTOR',  'CLOSE_ALERT'       FROM dual UNION ALL
       SELECT 'INSPECTOR',  'VIEW_ALL_SITES'    FROM dual UNION ALL
       SELECT 'INSPECTOR',  'VIEW_REPORTS'      FROM dual UNION ALL
       SELECT 'INSPECTOR',  'ASK_AI'            FROM dual UNION ALL
       SELECT 'BUTCHER',    'REGISTER_BATCH'    FROM dual UNION ALL
       SELECT 'BUTCHER',    'START_MONITORING'  FROM dual UNION ALL
       SELECT 'BUTCHER',    'END_MONITORING'    FROM dual UNION ALL
       SELECT 'BUTCHER',    'SELL_BATCH'        FROM dual UNION ALL
       SELECT 'BUTCHER',    'ACK_ALERT'         FROM dual UNION ALL
       SELECT 'BUTCHER',    'VIEW_REPORTS'      FROM dual UNION ALL
       SELECT 'BUTCHER',    'ASK_AI'            FROM dual UNION ALL
       SELECT 'TECHNICIAN', 'MANAGE_DEVICES'    FROM dual UNION ALL
       SELECT 'TECHNICIAN', 'CALIBRATE_DEVICE'  FROM dual UNION ALL
       SELECT 'TECHNICIAN', 'SUBMIT_READING'    FROM dual UNION ALL
       SELECT 'TECHNICIAN', 'START_MONITORING'  FROM dual UNION ALL
       SELECT 'TECHNICIAN', 'END_MONITORING'    FROM dual UNION ALL
       SELECT 'TECHNICIAN', 'VIEW_REPORTS'      FROM dual UNION ALL
       SELECT 'TECHNICIAN', 'ASK_AI'            FROM dual) p
ON     p.role_code = r.role_code;

INSERT INTO freshness_classes VALUES (1, 'EXCELLENT',  0, 3,  'ALLOWED',        'Fresh. Sell normally.');
INSERT INTO freshness_classes VALUES (2, 'GOOD',       3, 4,  'ALLOWED',        'Still good. Sell soon, keep cool.');
INSERT INTO freshness_classes VALUES (3, 'ACCEPTABLE', 4, 5,  'NEEDS_APPROVAL', 'Close to spoiling. Sell only after an inspector approves.');
INSERT INTO freshness_classes VALUES (4, 'SPOILED',    5, 99, 'FORBIDDEN',      'Spoiled. Never sell. Dispose under inspection.');

INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ2',   'Combustible gases / smoke',            'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ3',   'Alcohol / ethanol',                    'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ4',   'Methane',                              'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ5',   'LPG / natural gas',                    'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ135', 'Air quality: ammonia, NOx, benzene',   'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ136', 'Hydrogen sulphide (H2S)',              'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ137', 'Ammonia (NH3)',                        'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('MQ138', 'VOCs: toluene, acetone, formaldehyde', 'raw ADC', 0, 4095);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('TEMP',  'Chamber temperature (DHT11)',          'deg C',   -10, 60);
INSERT INTO sensor_types (sensor_code, target_gases, unit, min_valid, max_valid) VALUES ('HUM',   'Relative humidity (DHT11)',            '%',       0, 100);

INSERT INTO sites (site_code, site_name, site_type, district) VALUES ('LAB-REF', 'Reference lab (Mendeley e-nose run)', 'LAB',          'Reference');
INSERT INTO sites (site_code, site_name, site_type, district) VALUES ('KIM-01',  'Kimironko Market Butchery',           'BUTCHERY',     'Gasabo');
INSERT INTO sites (site_code, site_name, site_type, district) VALUES ('NYA-01',  'Nyabugogo Market Stall 14',           'MARKET_STALL', 'Nyarugenge');
INSERT INTO sites (site_code, site_name, site_type, district) VALUES ('COLD-01', 'Kicukiro Cold Room',                  'COLD_ROOM',    'Kicukiro');

INSERT INTO app_users (username, full_name, email, password_salt, password_hash, role_id, site_id)
VALUES ('salim_admin', 'Salim Admin', 'salim_admin@coldwatch.test', 'a1f09c3e5b7d2e41',
        LOWER(RAWTOHEX(STANDARD_HASH('a1f09c3e5b7d2e41' || 'Demo#2026', 'SHA256'))),
        (SELECT role_id FROM roles WHERE role_code = 'ADMIN'), NULL);

INSERT INTO app_users (username, full_name, email, password_salt, password_hash, role_id, site_id)
VALUES ('salim_inspector', 'Salim Inspector', 'salim_inspector@coldwatch.test', 'b2e18d4f6c8e3f52',
        LOWER(RAWTOHEX(STANDARD_HASH('b2e18d4f6c8e3f52' || 'Demo#2026', 'SHA256'))),
        (SELECT role_id FROM roles WHERE role_code = 'INSPECTOR'), NULL);

INSERT INTO app_users (username, full_name, email, password_salt, password_hash, role_id, site_id)
VALUES ('salim_inspector2', 'Salim Inspector 2', 'salim_inspector2@coldwatch.test', 'c3d27e5a7d9f4a63',
        LOWER(RAWTOHEX(STANDARD_HASH('c3d27e5a7d9f4a63' || 'Demo#2026', 'SHA256'))),
        (SELECT role_id FROM roles WHERE role_code = 'INSPECTOR'), NULL);

INSERT INTO app_users (username, full_name, email, password_salt, password_hash, role_id, site_id)
VALUES ('salim_butcher', 'Salim Butcher', 'salim_butcher@coldwatch.test', 'd4c36f6b8ea05b74',
        LOWER(RAWTOHEX(STANDARD_HASH('d4c36f6b8ea05b74' || 'Demo#2026', 'SHA256'))),
        (SELECT role_id FROM roles WHERE role_code = 'BUTCHER'),
        (SELECT site_id FROM sites WHERE site_code = 'KIM-01'));

INSERT INTO app_users (username, full_name, email, password_salt, password_hash, role_id, site_id)
VALUES ('salim_butcher2', 'Salim Butcher 2', 'salim_butcher2@coldwatch.test', 'e5b45a7c9fb16c85',
        LOWER(RAWTOHEX(STANDARD_HASH('e5b45a7c9fb16c85' || 'Demo#2026', 'SHA256'))),
        (SELECT role_id FROM roles WHERE role_code = 'BUTCHER'),
        (SELECT site_id FROM sites WHERE site_code = 'NYA-01'));

INSERT INTO app_users (username, full_name, email, password_salt, password_hash, role_id, site_id)
VALUES ('salim_technician', 'Salim Technician', 'salim_technician@coldwatch.test', 'f6a54b8daac27d96',
        LOWER(RAWTOHEX(STANDARD_HASH('f6a54b8daac27d96' || 'Demo#2026', 'SHA256'))),
        (SELECT role_id FROM roles WHERE role_code = 'TECHNICIAN'), NULL);

INSERT INTO sensor_devices (serial_no, site_id, last_calibrated_at, calibrated_by)
VALUES ('ENOSE-REF-01', (SELECT site_id FROM sites WHERE site_code = 'LAB-REF'), SYSDATE - 7, 6);
INSERT INTO sensor_devices (serial_no, site_id, last_calibrated_at, calibrated_by)
VALUES ('ENOSE-01', (SELECT site_id FROM sites WHERE site_code = 'KIM-01'), SYSDATE - 7, 6);
INSERT INTO sensor_devices (serial_no, site_id, last_calibrated_at, calibrated_by)
VALUES ('ENOSE-02', (SELECT site_id FROM sites WHERE site_code = 'KIM-01'), SYSDATE - 7, 6);
INSERT INTO sensor_devices (serial_no, site_id, last_calibrated_at, calibrated_by)
VALUES ('ENOSE-03', (SELECT site_id FROM sites WHERE site_code = 'KIM-01'), SYSDATE - 7, 6);
INSERT INTO sensor_devices (serial_no, site_id, last_calibrated_at, calibrated_by)
VALUES ('ENOSE-04', (SELECT site_id FROM sites WHERE site_code = 'NYA-01'), SYSDATE - 7, 6);
INSERT INTO sensor_devices (serial_no, site_id, last_calibrated_at, calibrated_by)
VALUES ('ENOSE-05', (SELECT site_id FROM sites WHERE site_code = 'COLD-01'), SYSDATE - 7, 6);
INSERT INTO sensor_devices (serial_no, site_id, last_calibrated_at, calibrated_by)
VALUES ('ENOSE-06', (SELECT site_id FROM sites WHERE site_code = 'KIM-01'), SYSDATE - 7, 6);

INSERT INTO beef_batches (batch_code, site_id, supplier_name, cut_type, weight_kg, is_reference, created_by)
VALUES ('REF-0001', (SELECT site_id FROM sites WHERE site_code = 'LAB-REF'),
        'Mendeley e-nose dataset (Surjith S, Alex Raj S M, 2025)', 'Beef sample', 1, 'Y', 1);

COMMIT;
SET DEFINE ON

PROMPT Seed data loaded: 4 roles, 32 permissions, 4 classes, 10 sensor types, 4 sites, 6 users, 7 devices, 1 reference batch.
