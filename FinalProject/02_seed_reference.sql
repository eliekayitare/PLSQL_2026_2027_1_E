-- =====================================================================
-- JetTurn: Single-Airline Aircraft Turnaround & Gate Readiness System
-- Author : Murerwa Hornella (ID 28229, Group E)
-- Course : INSY 8311 Database Development with PL/SQL
-- File   : 02_seed_reference.sql
-- =====================================================================

-- Clear existing seed data so the script can be re-run.
DELETE FROM flight_delays;
DELETE FROM alerts;
DELETE FROM audit_log;
DELETE FROM boarding_status;
DELETE FROM flight_tasks;
DELETE FROM gate_assignments;
DELETE FROM flights;
DELETE FROM aircraft;
DELETE FROM airports;
DELETE FROM delay_codes;
DELETE FROM ground_task_types;
DELETE FROM gates;
DELETE FROM staff;
DELETE FROM roles;
DELETE FROM airlines;
COMMIT;

-- Roles
INSERT INTO roles (role_id, role_name, description) VALUES
  (1, 'GROUND_COORDINATOR', 'Logs start and completion of ground servicing tasks');
INSERT INTO roles (role_id, role_name, description) VALUES
  (2, 'GATE_DISPATCHER', 'Assigns gates and approves boarding clearance');
INSERT INTO roles (role_id, role_name, description) VALUES
  (3, 'ADMIN', 'Manages staff, configures rules, audits overrides');

-- Airline
INSERT INTO airlines (airline_code, airline_name, hub_airport) VALUES
  ('WN', 'Southwest Airlines', 'ATL');

-- Gates: 15 gates across three terminals; B-gates handle international.
INSERT INTO gates VALUES ('A1',  'A', 'N');
INSERT INTO gates VALUES ('A2',  'A', 'N');
INSERT INTO gates VALUES ('A3',  'A', 'N');
INSERT INTO gates VALUES ('A4',  'A', 'N');
INSERT INTO gates VALUES ('A5',  'A', 'N');
INSERT INTO gates VALUES ('B1',  'B', 'Y');
INSERT INTO gates VALUES ('B2',  'B', 'Y');
INSERT INTO gates VALUES ('B3',  'B', 'Y');
INSERT INTO gates VALUES ('B4',  'B', 'Y');
INSERT INTO gates VALUES ('B5',  'B', 'Y');
INSERT INTO gates VALUES ('C1',  'C', 'N');
INSERT INTO gates VALUES ('C2',  'C', 'N');
INSERT INTO gates VALUES ('C3',  'C', 'N');
INSERT INTO gates VALUES ('C4',  'C', 'N');
INSERT INTO gates VALUES ('C5',  'C', 'Y');

-- Ground task types
INSERT INTO ground_task_types VALUES
  ('REFUEL', 'Aircraft refueling',       20, 'Y');
INSERT INTO ground_task_types VALUES
  ('CLEAN',  'Cabin sanitation',         15, 'N');
INSERT INTO ground_task_types VALUES
  ('CATER',  'Catering loading',         15, 'N');

-- Delay codes
INSERT INTO delay_codes VALUES ('WX01', 'Weather hold',             'HIGH');
INSERT INTO delay_codes VALUES ('MC01', 'Mechanical issue',         'HIGH');
INSERT INTO delay_codes VALUES ('CR01', 'Crew unavailable',         'MEDIUM');
INSERT INTO delay_codes VALUES ('RF01', 'Refuel over target time',  'MEDIUM');
INSERT INTO delay_codes VALUES ('CT01', 'Catering over target time','MEDIUM');
INSERT INTO delay_codes VALUES ('SC01', 'Security hold',            'MEDIUM');
INSERT INTO delay_codes VALUES ('GT01', 'Gate conflict',            'MEDIUM');
INSERT INTO delay_codes VALUES ('OT01', 'Other',                    'LOW');

-- Staff: 2 admins, 5 dispatchers, 13 coordinators.
-- Mix of shifts; 2 inactive and 1 suspended for testing the access rule.
INSERT INTO staff VALUES (1,  'hornella_admin', 'Hornella Murerwa',    3, 'ACTIVE',    'MORNING',   SYSDATE);
INSERT INTO staff VALUES (2,  'kayitare_admin', 'Elie Kayitare',       3, 'ACTIVE',    'AFTERNOON', SYSDATE);

INSERT INTO staff VALUES (3,  'dispatch_01',    'Alice Uwimana',       2, 'ACTIVE',    'MORNING',   SYSDATE);
INSERT INTO staff VALUES (4,  'dispatch_02',    'Bruno Habimana',      2, 'ACTIVE',    'AFTERNOON', SYSDATE);
INSERT INTO staff VALUES (5,  'dispatch_03',    'Claudine Iradukunda', 2, 'ACTIVE',    'NIGHT',     SYSDATE);
INSERT INTO staff VALUES (6,  'dispatch_04',    'Didier Niyonsenga',   2, 'ACTIVE',    'MORNING',   SYSDATE);
INSERT INTO staff VALUES (7,  'dispatch_05',    'Esther Mukamana',     2, 'INACTIVE',  'AFTERNOON', SYSDATE);

INSERT INTO staff VALUES (8,  'coord_01',       'Fabrice Rwema',       1, 'ACTIVE',    'MORNING',   SYSDATE);
INSERT INTO staff VALUES (9,  'coord_02',       'Gloria Nyirahabimana',1, 'ACTIVE',    'MORNING',   SYSDATE);
INSERT INTO staff VALUES (10, 'coord_03',       'Hamza Nkurunziza',    1, 'ACTIVE',    'AFTERNOON', SYSDATE);
INSERT INTO staff VALUES (11, 'coord_04',       'Isabelle Mutesi',     1, 'ACTIVE',    'AFTERNOON', SYSDATE);
INSERT INTO staff VALUES (12, 'coord_05',       'Jean Hakizimana',     1, 'ACTIVE',    'NIGHT',     SYSDATE);
INSERT INTO staff VALUES (13, 'coord_06',       'Kaliza Ingabire',     1, 'ACTIVE',    'NIGHT',     SYSDATE);
INSERT INTO staff VALUES (14, 'coord_07',       'Louis Munyaneza',     1, 'ACTIVE',    'MORNING',   SYSDATE);
INSERT INTO staff VALUES (15, 'coord_08',       'Marie Uwase',         1, 'ACTIVE',    'AFTERNOON', SYSDATE);
INSERT INTO staff VALUES (16, 'coord_09',       'Noella Kayitesi',     1, 'ACTIVE',    'NIGHT',     SYSDATE);
INSERT INTO staff VALUES (17, 'coord_10',       'Olivier Nshimiyimana',1, 'SUSPENDED', 'MORNING',   SYSDATE);
INSERT INTO staff VALUES (18, 'coord_11',       'Patrick Dusabe',      1, 'ACTIVE',    'AFTERNOON', SYSDATE);
INSERT INTO staff VALUES (19, 'coord_12',       'Queen Irakoze',       1, 'ACTIVE',    'NIGHT',     SYSDATE);
INSERT INTO staff VALUES (20, 'coord_13',       'Rene Tuyishime',      1, 'INACTIVE',  'MORNING',   SYSDATE);

-- Keep the sequence in step with the manually inserted staff IDs.
BEGIN
  WHILE seq_staff.NEXTVAL < 21 LOOP NULL; END LOOP;
END;
/

COMMIT;
