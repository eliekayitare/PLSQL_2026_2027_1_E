-- =====================================================================
-- JetTurn: Single-Airline Aircraft Turnaround & Gate Readiness System
-- Author : Murerwa Hornella (ID 28229, Group E)
-- Course : INSY 8311 Database Development with PL/SQL
-- File   : 01_schema.sql
-- =====================================================================

-- Drop existing objects so the script can be re-run cleanly.
BEGIN
  FOR r IN (SELECT table_name FROM user_tables WHERE table_name IN (
      'LOAD_REJECTIONS','STG_FLIGHTS_RAW','AUDIT_LOG','ALERTS',
      'FLIGHT_DELAYS','DELAY_CODES','BOARDING_STATUS','FLIGHT_TASKS',
      'GATE_ASSIGNMENTS','FLIGHTS','GROUND_TASK_TYPES','GATES',
      'AIRCRAFT','AIRPORTS','AIRLINES','STAFF','ROLES'))
  LOOP
    EXECUTE IMMEDIATE 'DROP TABLE '||r.table_name||' CASCADE CONSTRAINTS PURGE';
  END LOOP;
  FOR s IN (SELECT sequence_name FROM user_sequences WHERE sequence_name LIKE 'SEQ\_%' ESCAPE '\')
  LOOP
    EXECUTE IMMEDIATE 'DROP SEQUENCE '||s.sequence_name;
  END LOOP;
END;
/

-- Roles used for access control.
CREATE TABLE roles (
  role_id     NUMBER(3)    CONSTRAINT pk_roles PRIMARY KEY,
  role_name   VARCHAR2(30) CONSTRAINT nn_roles_role_name NOT NULL UNIQUE,
  description VARCHAR2(200)
);

-- Ground staff. Status controls whether they can act on flights.
CREATE TABLE staff (
  staff_id   NUMBER(6)     CONSTRAINT pk_staff PRIMARY KEY,
  username   VARCHAR2(30)  CONSTRAINT nn_staff_username NOT NULL UNIQUE,
  full_name  VARCHAR2(100) CONSTRAINT nn_staff_full_name NOT NULL,
  role_id    NUMBER(3)     CONSTRAINT nn_staff_role_id NOT NULL
                           CONSTRAINT fk_staff_role_id REFERENCES roles(role_id),
  status     VARCHAR2(10)  DEFAULT 'ACTIVE'
                           CONSTRAINT nn_staff_status NOT NULL
                           CONSTRAINT ck_staff_status CHECK (status IN ('ACTIVE','INACTIVE','SUSPENDED')),
  shift_code VARCHAR2(10)  CONSTRAINT ck_staff_shift_code CHECK (shift_code IN ('MORNING','AFTERNOON','NIGHT')),
  hired_date DATE          DEFAULT SYSDATE
);

CREATE TABLE airlines (
  airline_code VARCHAR2(5)  CONSTRAINT pk_airlines PRIMARY KEY,
  airline_name VARCHAR2(80) CONSTRAINT nn_airlines_airline_name NOT NULL,
  hub_airport  VARCHAR2(5)
);

CREATE TABLE airports (
  airport_code VARCHAR2(5)   CONSTRAINT pk_airports PRIMARY KEY,
  airport_name VARCHAR2(100),
  country      VARCHAR2(50)
);

-- Aircraft fleet. Type is bucketed by flight length.
CREATE TABLE aircraft (
  tail_number   VARCHAR2(10) CONSTRAINT pk_aircraft PRIMARY KEY,
  airline_code  VARCHAR2(5)  CONSTRAINT nn_aircraft_airline_code NOT NULL
                             CONSTRAINT fk_aircraft_airline_code REFERENCES airlines(airline_code),
  aircraft_type VARCHAR2(20) CONSTRAINT nn_aircraft_aircraft_type NOT NULL
                             CONSTRAINT ck_aircraft_aircraft_type CHECK (aircraft_type IN ('SHORT_HAUL','MEDIUM_HAUL','LONG_HAUL')),
  seat_capacity NUMBER(4),
  active_flag   CHAR(1)      DEFAULT 'Y'
                             CONSTRAINT ck_aircraft_active_flag CHECK (active_flag IN ('Y','N'))
);

CREATE TABLE gates (
  gate_code          VARCHAR2(5)  CONSTRAINT pk_gates PRIMARY KEY,
  terminal           VARCHAR2(10) CONSTRAINT nn_gates_terminal NOT NULL,
  international_flag CHAR(1)      DEFAULT 'N'
                                  CONSTRAINT ck_gates_international_flag CHECK (international_flag IN ('Y','N'))
);

-- Catalog of ground tasks. target_minutes drives delay escalation.
CREATE TABLE ground_task_types (
  task_type_code   VARCHAR2(15) CONSTRAINT pk_ground_task_types PRIMARY KEY,
  task_description VARCHAR2(100),
  target_minutes   NUMBER(3)    CONSTRAINT nn_ground_task_types_target_mi NOT NULL,
  safety_critical  CHAR(1)      DEFAULT 'N'
                                CONSTRAINT ck_ground_task_types_safety_cr CHECK (safety_critical IN ('Y','N'))
);

-- Core flight record.
CREATE TABLE flights (
  flight_id             NUMBER(10)   CONSTRAINT pk_flights PRIMARY KEY,
  flight_number         VARCHAR2(10) CONSTRAINT nn_flights_flight_number NOT NULL,
  airline_code          VARCHAR2(5)  CONSTRAINT nn_flights_airline_code NOT NULL
                                     CONSTRAINT fk_flights_airline_code REFERENCES airlines(airline_code),
  tail_number           VARCHAR2(10) CONSTRAINT fk_flights_tail_number REFERENCES aircraft(tail_number),
  origin_airport        VARCHAR2(5)  CONSTRAINT nn_flights_origin_airport NOT NULL
                                     CONSTRAINT fk_flights_origin_airport REFERENCES airports(airport_code),
  dest_airport          VARCHAR2(5)  CONSTRAINT nn_flights_dest_airport NOT NULL
                                     CONSTRAINT fk_flights_dest_airport REFERENCES airports(airport_code),
  day_of_week           NUMBER(1)    CONSTRAINT nn_flights_day_of_week NOT NULL
                                     CONSTRAINT ck_flights_day_of_week CHECK (day_of_week BETWEEN 1 AND 7),
  sched_dep_minutes     NUMBER(4)    CONSTRAINT nn_flights_sched_dep_minutes NOT NULL
                                     CONSTRAINT ck_flights_sched_dep_minutes CHECK (sched_dep_minutes BETWEEN 0 AND 1439),
  flight_length_min     NUMBER(4)    CONSTRAINT nn_flights_flight_length_min NOT NULL
                                     CONSTRAINT ck_flights_flight_length_min CHECK (flight_length_min > 0),
  turnaround_target_min NUMBER(3)    DEFAULT 60
                                     CONSTRAINT nn_flights_turnaround_target_m NOT NULL,
  delay_flag            NUMBER(1)    DEFAULT 0
                                     CONSTRAINT ck_flights_delay_flag CHECK (delay_flag IN (0,1)),
  flight_status         VARCHAR2(15) DEFAULT 'SCHEDULED'
                                     CONSTRAINT nn_flights_flight_status NOT NULL
                                     CONSTRAINT ck_flights_flight_status CHECK (flight_status IN ('SCHEDULED','BOARDING','DEPARTED','CANCELLED')),
  international_flag    CHAR(1)      DEFAULT 'N'
                                     CONSTRAINT ck_flights_international_flag CHECK (international_flag IN ('Y','N')),
  created_at            DATE         DEFAULT SYSDATE,
  CONSTRAINT chk_orig_dest_diff CHECK (origin_airport <> dest_airport)
);

-- Each row is one flight's window at one gate.
CREATE TABLE gate_assignments (
  assignment_id    NUMBER(10)  CONSTRAINT pk_gate_assignments PRIMARY KEY,
  flight_id        NUMBER(10)  CONSTRAINT nn_gate_assignments_flight_id NOT NULL
                               CONSTRAINT fk_gate_assignments_flight_id REFERENCES flights(flight_id),
  gate_code        VARCHAR2(5) CONSTRAINT nn_gate_assignments_gate_code NOT NULL
                               CONSTRAINT fk_gate_assignments_gate_code REFERENCES gates(gate_code),
  window_start_min NUMBER(4)   CONSTRAINT nn_gate_assignments_window_sta NOT NULL
                               CONSTRAINT ck_gate_assignments_window_sta CHECK (window_start_min BETWEEN 0 AND 1439),
  window_end_min   NUMBER(4)   CONSTRAINT nn_gate_assignments_window_end NOT NULL
                               CONSTRAINT ck_gate_assignments_window_end CHECK (window_end_min   BETWEEN 0 AND 1439),
  assigned_by      NUMBER(6)   CONSTRAINT fk_gate_assignments_assigned_b REFERENCES staff(staff_id),
  assigned_at      DATE        DEFAULT SYSDATE,
  CONSTRAINT chk_gate_window CHECK (window_end_min > window_start_min)
);

-- One row per task per flight (REFUEL, CLEAN, CATER).
CREATE TABLE flight_tasks (
  task_id        NUMBER(10)   CONSTRAINT pk_flight_tasks PRIMARY KEY,
  flight_id      NUMBER(10)   CONSTRAINT nn_flight_tasks_flight_id NOT NULL
                              CONSTRAINT fk_flight_tasks_flight_id REFERENCES flights(flight_id),
  task_type_code VARCHAR2(15) CONSTRAINT nn_flight_tasks_task_type_code NOT NULL
                              CONSTRAINT fk_flight_tasks_task_type_code REFERENCES ground_task_types(task_type_code),
  assigned_staff NUMBER(6)    CONSTRAINT fk_flight_tasks_assigned_staff REFERENCES staff(staff_id),
  started_at     DATE,
  completed_at   DATE,
  status         VARCHAR2(15) DEFAULT 'PENDING'
                              CONSTRAINT nn_flight_tasks_status NOT NULL
                              CONSTRAINT ck_flight_tasks_status CHECK (status IN ('PENDING','IN_PROGRESS','COMPLETED','FAILED')),
  CONSTRAINT uq_flight_task UNIQUE (flight_id, task_type_code),
  CONSTRAINT chk_task_times CHECK (completed_at IS NULL OR started_at IS NULL OR completed_at >= started_at)
);

-- Boarding state of each flight.
CREATE TABLE boarding_status (
  flight_id NUMBER(10)   CONSTRAINT pk_boarding_status PRIMARY KEY
                         CONSTRAINT fk_boarding_status_flight_id REFERENCES flights(flight_id),
  status    VARCHAR2(10) DEFAULT 'LOCKED'
                         CONSTRAINT nn_boarding_status_status NOT NULL
                         CONSTRAINT ck_boarding_status_status CHECK (status IN ('LOCKED','OPEN','CLOSED')),
  opened_at DATE,
  opened_by NUMBER(6)    CONSTRAINT fk_boarding_status_opened_by REFERENCES staff(staff_id),
  closed_at DATE
);

CREATE TABLE delay_codes (
  delay_code  VARCHAR2(5)   CONSTRAINT pk_delay_codes PRIMARY KEY,
  description VARCHAR2(100) CONSTRAINT nn_delay_codes_description NOT NULL,
  severity    VARCHAR2(10)  CONSTRAINT ck_delay_codes_severity CHECK (severity IN ('LOW','MEDIUM','HIGH'))
);

CREATE TABLE flight_delays (
  delay_id     NUMBER(10)  CONSTRAINT pk_flight_delays PRIMARY KEY,
  flight_id    NUMBER(10)  CONSTRAINT nn_flight_delays_flight_id NOT NULL
                           CONSTRAINT fk_flight_delays_flight_id REFERENCES flights(flight_id),
  delay_code   VARCHAR2(5) CONSTRAINT nn_flight_delays_delay_code NOT NULL
                           CONSTRAINT fk_flight_delays_delay_code REFERENCES delay_codes(delay_code),
  minutes_over NUMBER(4),
  logged_at    DATE DEFAULT SYSDATE,
  logged_by    VARCHAR2(30)
);

CREATE TABLE alerts (
  alert_id     NUMBER(10)   CONSTRAINT pk_alerts PRIMARY KEY,
  alert_type   VARCHAR2(30) CONSTRAINT nn_alerts_alert_type NOT NULL,
  flight_id    NUMBER(10)   CONSTRAINT fk_alerts_flight_id REFERENCES flights(flight_id),
  priority     VARCHAR2(10) CONSTRAINT ck_alerts_priority CHECK (priority IN ('LOW','MEDIUM','HIGH')),
  message      VARCHAR2(300),
  created_at   DATE         DEFAULT SYSDATE,
  acknowledged CHAR(1)      DEFAULT 'N'
                            CONSTRAINT ck_alerts_acknowledged CHECK (acknowledged IN ('Y','N'))
);

-- Audit record for every significant action.
CREATE TABLE audit_log (
  audit_id     NUMBER(10)   CONSTRAINT pk_audit_log PRIMARY KEY,
  action_type  VARCHAR2(50) CONSTRAINT nn_audit_log_action_type NOT NULL,
  table_name   VARCHAR2(30),
  record_id    VARCHAR2(50),
  old_value    VARCHAR2(500),
  new_value    VARCHAR2(500),
  performed_by NUMBER(6)    CONSTRAINT fk_audit_log_performed_by REFERENCES staff(staff_id),
  performed_at DATE         DEFAULT SYSDATE,
  notes        VARCHAR2(300)
);

-- Staging table. Raw CSV columns loaded here first, then cleaned.
CREATE TABLE stg_flights_raw (
  flight        VARCHAR2(50),
  time_val      VARCHAR2(50),
  length_val    VARCHAR2(50),
  airline       VARCHAR2(10),
  airport_from  VARCHAR2(10),
  airport_to    VARCHAR2(10),
  day_of_week   VARCHAR2(10),
  class_val     VARCHAR2(10),
  load_batch_id NUMBER(6),
  loaded_at     DATE DEFAULT SYSDATE
);

-- Bad rows from the cleaning step, kept with the reason they were rejected.
CREATE TABLE load_rejections (
  reject_id     NUMBER(10)   CONSTRAINT pk_load_rejections PRIMARY KEY,
  batch_id      NUMBER(6),
  source_row    VARCHAR2(500),
  reject_reason VARCHAR2(300),
  rejected_at   DATE DEFAULT SYSDATE
);

CREATE SEQUENCE seq_roles             START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_staff             START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_flights           START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_gate_assignments  START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_flight_tasks      START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_flight_delays     START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_alerts            START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_audit_log         START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_load_rejections   START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_load_batch        START WITH 1 INCREMENT BY 1 NOCACHE;

COMMIT;
