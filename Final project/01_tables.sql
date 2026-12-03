-- STEP 1: Create the ROLES table
CREATE TABLE roles (
    role_id NUMBER PRIMARY KEY,
    role_name VARCHAR2(50) NOT NULL UNIQUE,
    description VARCHAR2(200)
);

-- STEP 2: Insert predefined roles
INSERT INTO roles VALUES (
    1, 'Administrator',
    'Manages system accounts, departments and access permissions'
);

INSERT INTO roles VALUES (
    2, 'Receptionist',
    'Registers patients, books appointments and generates queue numbers'
);

INSERT INTO roles VALUES (
    3, 'Doctor',
    'Views appointments, calls patients and updates queue status'
);

INSERT INTO roles VALUES (
    4, 'Department Manager',
    'Monitors department queues, waiting times and performance reports'
);
COMMIT;


-- STEP 4: Create the SYSTEM_USERS table

CREATE TABLE system_users (
    user_id NUMBER PRIMARY KEY,
    staff_id NUMBER,
    role_id NUMBER NOT NULL,
    username VARCHAR2(50) NOT NULL UNIQUE,
    password_hash VARCHAR2(255) NOT NULL,
    account_status VARCHAR2(20) DEFAULT 'Active',

    CONSTRAINT fk_user_role
        FOREIGN KEY (role_id)
        REFERENCES roles(role_id),

    CONSTRAINT chk_account_status
        CHECK (account_status IN ('Active', 'Disabled'))
);


-- STEP 5: Insert example system users

INSERT INTO system_users
(user_id, staff_id, role_id, username, password_hash)
VALUES
(1, 101, 1, 'admin01', 'HASH_PLACEHOLDER_1');

INSERT INTO system_users
(user_id, staff_id, role_id, username, password_hash)
VALUES
(2, 102, 2, 'reception01', 'HASH_PLACEHOLDER_2');

INSERT INTO system_users
(user_id, staff_id, role_id, username, password_hash)
VALUES
(3, 103, 3, 'doctor01', 'HASH_PLACEHOLDER_3');

INSERT INTO system_users
(user_id, staff_id, role_id, username, password_hash)
VALUES
(4, 104, 4, 'manager01', 'HASH_PLACEHOLDER_4');

COMMIT;

--SELECT
--    u.user_id,
--    u.username,
--    r.role_name,
--    u.account_status
--FROM system_users u
--JOIN roles r
--    ON u.role_id = r.role_id
--ORDER BY u.user_id;

-- Patients table
CREATE TABLE patients (
    patient_id NUMBER PRIMARY KEY,
    first_name VARCHAR2(50) NOT NULL,
    last_name VARCHAR2(50) NOT NULL,
    gender VARCHAR2(10) NOT NULL,
    date_of_birth DATE,
    phone_number VARCHAR2(20),
    registration_date DATE DEFAULT SYSDATE,

    CONSTRAINT chk_patient_gender
        CHECK (gender IN ('Male', 'Female', 'Other'))
);

--Patients data

INSERT INTO patients
(patient_id, first_name, last_name, gender, date_of_birth, phone_number)
VALUES
(1, 'John', 'Mugisha', 'Male', DATE '1995-04-12', '0788123456');

INSERT INTO patients
(patient_id, first_name, last_name, gender, date_of_birth, phone_number)
VALUES
(2, 'Alice', 'Uwase', 'Female', DATE '2000-08-20', '0788234567');

INSERT INTO patients
(patient_id, first_name, last_name, gender, date_of_birth, phone_number)
VALUES
(3, 'David', 'Niyonsenga', 'Male', DATE '1988-02-15', '0788345678');

INSERT INTO patients
(patient_id, first_name, last_name, gender, date_of_birth, phone_number)
VALUES
(4, 'Grace', 'Mukamana', 'Female', DATE '1997-11-05', '0788456789');

COMMIT;

--Departments table
CREATE TABLE departments (
    department_id NUMBER PRIMARY KEY,
    department_name VARCHAR2(100) NOT NULL UNIQUE,
    location VARCHAR2(100),
    max_queue_size NUMBER DEFAULT 20 NOT NULL,
    department_status VARCHAR2(20) DEFAULT 'Active' NOT NULL,

    CONSTRAINT chk_max_queue_size
        CHECK (max_queue_size > 0),

    CONSTRAINT chk_department_status
        CHECK (department_status IN ('Active', 'Inactive'))
);

--Departments data 

INSERT INTO departments
(department_id, department_name, location, max_queue_size)
VALUES
(1, 'General Medicine', 'Block A', 30);

INSERT INTO departments
(department_id, department_name, location, max_queue_size)
VALUES
(2, 'Pediatrics', 'Block B', 20);

INSERT INTO departments
(department_id, department_name, location, max_queue_size)
VALUES
(3, 'Cardiology', 'Block C', 15);

INSERT INTO departments
(department_id, department_name, location, max_queue_size)
VALUES
(4, 'Dentistry', 'Block D', 15);

INSERT INTO departments
(department_id, department_name, location, max_queue_size)
VALUES
(5, 'Dermatology', 'Block E', 10);

COMMIT;

--Staffs table

CREATE TABLE staff (
    staff_id NUMBER PRIMARY KEY,
    department_id NUMBER NOT NULL,
    first_name VARCHAR2(50) NOT NULL,
    last_name VARCHAR2(50) NOT NULL,
    job_title VARCHAR2(50) NOT NULL,
    phone_number VARCHAR2(20),
    employment_status VARCHAR2(20) DEFAULT 'Active' NOT NULL,

    CONSTRAINT fk_staff_department
        FOREIGN KEY (department_id)
        REFERENCES departments(department_id),

    CONSTRAINT chk_staff_status
        CHECK (employment_status IN ('Active', 'Inactive'))
);

--Staff data

INSERT INTO staff
(staff_id, department_id, first_name, last_name, job_title, phone_number)
VALUES
(101, 1, 'Peter', 'Nkurunziza', 'Doctor', '0788111111');

INSERT INTO staff
(staff_id, department_id, first_name, last_name, job_title, phone_number)
VALUES
(102, 2, 'Mary', 'Uwimana', 'Doctor', '0788222222');

INSERT INTO staff
(staff_id, department_id, first_name, last_name, job_title, phone_number)
VALUES
(103, 3, 'James', 'Habimana', 'Doctor', '0788333333');

INSERT INTO staff
(staff_id, department_id, first_name, last_name, job_title, phone_number)
VALUES
(104, 4, 'Sarah', 'Mukeshimana', 'Doctor', '0788444444');

INSERT INTO staff
(staff_id, department_id, first_name, last_name, job_title, phone_number)
VALUES
(105, 5, 'Eric', 'Munyaneza', 'Doctor', '0788555555');

INSERT INTO staff
(staff_id, department_id, first_name, last_name, job_title, phone_number)
VALUES
(106, 1, 'Alice', 'Uwera', 'Receptionist', '0788666666');

INSERT INTO staff
(staff_id, department_id, first_name, last_name, job_title, phone_number)
VALUES
(107, 1, 'David', 'Mugabo', 'Department Manager', '0788777777');

COMMIT;

--Appointments table


CREATE TABLE appointments (
    appointment_id NUMBER PRIMARY KEY,
    patient_id NUMBER NOT NULL,
    staff_id NUMBER NOT NULL,
    department_id NUMBER NOT NULL,
    appointment_date TIMESTAMP NOT NULL,
    booking_date TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    appointment_status VARCHAR2(20) DEFAULT 'Scheduled' NOT NULL,

    CONSTRAINT fk_appointment_patient
        FOREIGN KEY (patient_id)
        REFERENCES patients(patient_id),

    CONSTRAINT fk_appointment_staff
        FOREIGN KEY (staff_id)
        REFERENCES staff(staff_id),

    CONSTRAINT fk_appointment_department
        FOREIGN KEY (department_id)
        REFERENCES departments(department_id),

    CONSTRAINT chk_appointment_status
        CHECK (
            appointment_status IN (
                'Scheduled',
                'Confirmed',
                'Cancelled',
                'Completed',
                'No-Show'
            )
            )
);

--Appointment data

INSERT INTO appointments
(appointment_id, patient_id, staff_id, department_id,
 appointment_date, appointment_status)
VALUES
(1001, 1, 101, 1,
 TIMESTAMP '2026-11-27 09:00:00', 'Confirmed');

INSERT INTO appointments
(appointment_id, patient_id, staff_id, department_id,
 appointment_date, appointment_status)
VALUES
(1002, 2, 102, 2,
 TIMESTAMP '2026-11-27 09:30:00', 'Confirmed');

INSERT INTO appointments
(appointment_id, patient_id, staff_id, department_id,
 appointment_date, appointment_status)
VALUES
(1003, 3, 103, 3,
 TIMESTAMP '2026-11-27 10:00:00', 'Scheduled');

INSERT INTO appointments
(appointment_id, patient_id, staff_id, department_id,
 appointment_date, appointment_status)
VALUES
(1004, 4, 104, 4,
 TIMESTAMP '2026-11-27 10:30:00', 'Confirmed');

INSERT INTO appointments
(appointment_id, patient_id, staff_id, department_id,
 appointment_date, appointment_status)
VALUES
(1005, 1, 101, 1,
 TIMESTAMP '2026-11-27 11:00:00', 'Scheduled');

INSERT INTO appointments
(appointment_id, patient_id, staff_id, department_id,
 appointment_date, appointment_status)
VALUES
(1006, 2, 105, 5,
 TIMESTAMP '2026-11-27 11:30:00', 'Cancelled');

INSERT INTO appointments
(appointment_id, patient_id, staff_id, department_id,
 appointment_date, appointment_status)
VALUES
(1007, 3, 103, 3,
 TIMESTAMP '2026-11-27 12:00:00', 'Scheduled');

COMMIT;
--
--
--SELECT
--    a.appointment_id,
--    p.first_name || ' ' || p.last_name AS patient_name,
--    s.first_name || ' ' || s.last_name AS doctor_name,
--    d.department_name,
--    a.appointment_date,
--    a.appointment_status
--FROM appointments a
--JOIN patients p
--    ON a.patient_id = p.patient_id
--JOIN staff s
--    ON a.staff_id = s.staff_id
--JOIN departments d
--    ON a.department_id = d.department_id
--ORDER BY a.appointment_date;

--Queue_tickets table

CREATE TABLE queue_tickets (
    queue_id NUMBER PRIMARY KEY,
    appointment_id NUMBER NOT NULL UNIQUE,
    queue_number VARCHAR2(20) NOT NULL,
    queue_date DATE DEFAULT TRUNC(SYSDATE) NOT NULL,
    check_in_time TIMESTAMP NOT NULL,
    called_time TIMESTAMP,
    queue_status VARCHAR2(20) DEFAULT 'Waiting' NOT NULL,

    CONSTRAINT fk_queue_appointment
        FOREIGN KEY (appointment_id)
        REFERENCES appointments(appointment_id),

    CONSTRAINT chk_queue_status
        CHECK (
            queue_status IN (
                'Waiting',
                'Called',
                'In Service',
                'Completed',
                'Skipped'
            )
        ),

    CONSTRAINT uq_queue_number_date
        UNIQUE (queue_date, queue_number)
);

--Queue_ticket data

INSERT INTO queue_tickets
(queue_id, appointment_id, queue_number,
 queue_date, check_in_time, queue_status)
VALUES
(1, 1001, 'A001',
 DATE '2026-11-27',
 TIMESTAMP '2026-11-27 08:50:00',
 'Waiting');

INSERT INTO queue_tickets
(queue_id, appointment_id, queue_number,
 queue_date, check_in_time, queue_status)
VALUES
(2, 1002, 'B001',
 DATE '2026-11-27',
 TIMESTAMP '2026-11-27 09:20:00',
 'Waiting');

INSERT INTO queue_tickets
(queue_id, appointment_id, queue_number,
 queue_date, check_in_time, queue_status)
VALUES
(3, 1004, 'D001',
 DATE '2026-11-27',
 TIMESTAMP '2026-11-27 10:20:00',
 'Waiting');

COMMIT;


--SELECT
--    q.queue_id,
--    q.appointment_id,
--    p.first_name || ' ' || p.last_name AS patient_name,
--    d.department_name,
--    q.queue_number,
--    q.check_in_time,
--    q.queue_status
--FROM queue_tickets q
--JOIN appointments a
--    ON q.appointment_id = a.appointment_id
--JOIN patients p
--    ON a.patient_id = p.patient_id
--JOIN departments d
--    ON a.department_id = d.department_id
--ORDER BY q.queue_date, q.queue_number;

--Services tables 
CREATE TABLE SERVICES (
    service_id NUMBER GENERATED ALWAYS AS IDENTITY,
    department_id NUMBER NOT NULL,
    service_name VARCHAR2(100) NOT NULL,
    description VARCHAR2(200),
    estimated_time NUMBER,
    service_status VARCHAR2(20) DEFAULT 'ACTIVE',

    CONSTRAINT pk_services PRIMARY KEY (service_id),

    CONSTRAINT fk_services_department
        FOREIGN KEY (department_id)
        REFERENCES DEPARTMENTS(department_id)
);

--Counters tables

CREATE TABLE COUNTERS (
    counter_id NUMBER GENERATED ALWAYS AS IDENTITY,
    department_id NUMBER NOT NULL,
    counter_name VARCHAR2(50) NOT NULL,
    location VARCHAR2(100),
    counter_status VARCHAR2(20) DEFAULT 'ACTIVE',

    CONSTRAINT pk_counters PRIMARY KEY (counter_id),

    CONSTRAINT fk_counters_department
        FOREIGN KEY (department_id)
        REFERENCES DEPARTMENTS(department_id)
);

ALTER TABLE QUEUE_TICKETS
ADD (
    service_id NUMBER,
    counter_id NUMBER
);
ALTER TABLE QUEUE_TICKETS
ADD CONSTRAINT fk_ticket_service
FOREIGN KEY (service_id)
REFERENCES SERVICES(service_id);

ALTER TABLE QUEUE_TICKETS
ADD CONSTRAINT fk_ticket_counter
FOREIGN KEY (counter_id)
REFERENCES COUNTERS(counter_id);

-- Services data
INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (1, 'General Consultation', 'General medical examination', 20, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (1, 'Medical Checkup', 'Routine health examination', 15, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (2, 'Child Consultation', 'Medical care for children', 20, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (2, 'Child Vaccination', 'Child vaccination services', 15, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (3, 'Heart Examination', 'Cardiac health examination', 30, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (3, 'ECG Test', 'Electrocardiogram testing', 20, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (4, 'Dental Checkup', 'General dental examination', 20, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (4, 'Tooth Extraction', 'Dental extraction service', 30, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (5, 'Skin Examination', 'Skin condition examination', 20, 'ACTIVE');

INSERT INTO SERVICES
(department_id, service_name, description, estimated_time, service_status)
VALUES (5, 'Acne Treatment', 'Acne consultation and treatment', 25, 'ACTIVE');

COMMIT;

-- Counters data
INSERT INTO COUNTERS
(department_id, counter_name, location, counter_status)
VALUES (1, 'General Medicine Counter 1', 'Block A', 'ACTIVE');

INSERT INTO COUNTERS
(department_id, counter_name, location, counter_status)
VALUES (1, 'General Medicine Counter 2', 'Block A', 'ACTIVE');

INSERT INTO COUNTERS
(department_id, counter_name, location, counter_status)
VALUES (2, 'Pediatrics Counter 1', 'Block B', 'ACTIVE');

INSERT INTO COUNTERS
(department_id, counter_name, location, counter_status)
VALUES (3, 'Cardiology Counter 1', 'Block C', 'ACTIVE');

INSERT INTO COUNTERS
(department_id, counter_name, location, counter_status)
VALUES (3, 'Cardiology Counter 2', 'Block C', 'ACTIVE');

INSERT INTO COUNTERS
(department_id, counter_name, location, counter_status)
VALUES (4, 'Dentistry Counter 1', 'Block D', 'ACTIVE');

INSERT INTO COUNTERS
(department_id, counter_name, location, counter_status)
VALUES (5, 'Dermatology Counter 1', 'Block E', 'ACTIVE');

COMMIT;

SELECT * FROM COUNTERS ORDER BY COUNTER_ID;

--Queue_history table

CREATE TABLE queue_history (
    history_id NUMBER PRIMARY KEY,
    queue_id NUMBER NOT NULL,
    staff_id NUMBER NOT NULL,
    action_type VARCHAR2(30) NOT NULL,
    action_time TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    remarks VARCHAR2(200),

    CONSTRAINT fk_history_queue
        FOREIGN KEY (queue_id)
        REFERENCES queue_tickets(queue_id),

    CONSTRAINT fk_history_staff
        FOREIGN KEY (staff_id)
        REFERENCES staff(staff_id),

    CONSTRAINT chk_history_action
        CHECK (
            action_type IN (
                'CHECKED_IN',
                'CALLED',
                'SERVICE_STARTED',
                'SERVICE_COMPLETED',
                'SKIPPED'
            )
        )
);

--Queue_histpory data

-- Patient with queue ID 1
INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(1, 1, 106, 'CHECKED_IN',
 TIMESTAMP '2026-11-27 08:50:00',
 'Patient checked in at reception');

INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(2, 1, 101, 'CALLED',
 TIMESTAMP '2026-11-27 09:10:00',
 'Doctor called the patient');

INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(3, 1, 101, 'SERVICE_STARTED',
 TIMESTAMP '2026-11-27 09:12:00',
 'Doctor started consultation');

INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(4, 1, 101, 'SERVICE_COMPLETED',
 TIMESTAMP '2026-11-27 09:30:00',
 'Consultation completed');


-- Patient with queue ID 2
INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(5, 2, 106, 'CHECKED_IN',
 TIMESTAMP '2026-11-27 09:20:00',
 'Patient checked in at reception');

INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(6, 2, 102, 'CALLED',
 TIMESTAMP '2026-11-27 09:35:00',
 'Doctor called the patient');

INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(7, 2, 102, 'SERVICE_STARTED',
 TIMESTAMP '2026-11-27 09:37:00',
 'Consultation started');

INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(8, 2, 102, 'SERVICE_COMPLETED',
 TIMESTAMP '2026-11-27 09:55:00',
 'Consultation completed');


-- Patient with queue ID 3
INSERT INTO queue_history
(history_id, queue_id, staff_id, action_type, action_time, remarks)
VALUES
(9, 3, 106, 'CHECKED_IN',
 TIMESTAMP '2026-11-27 10:20:00',
 'Patient checked in at reception');

COMMIT;

--
--SELECT
--    h.history_id,
--    h.queue_id,
--    p.first_name || ' ' || p.last_name AS patient_name,
--    s.first_name || ' ' || s.last_name AS action_by,
--    h.action_type,
--    h.action_time,
--    h.remarks
--FROM queue_history h
--JOIN queue_tickets q
--    ON h.queue_id = q.queue_id
--JOIN appointments a
--    ON q.appointment_id = a.appointment_id
--JOIN patients p
--    ON a.patient_id = p.patient_id
--JOIN staff s
--    ON h.staff_id = s.staff_id
--ORDER BY h.action_time;


--SELECT
--    q.queue_id,
--    p.first_name || ' ' || p.last_name AS patient_name,
--
--    ROUND(
--        (CAST(c.action_time AS DATE) -
--         CAST(ci.action_time AS DATE)) * 1440,
--        2
--    ) AS waiting_time_minutes
--
--FROM queue_tickets q
--
--JOIN appointments a
--    ON q.appointment_id = a.appointment_id
--
--JOIN patients p
--    ON a.patient_id = p.patient_id
--
--JOIN queue_history ci
--    ON q.queue_id = ci.queue_id
--    AND ci.action_type = 'CHECKED_IN'
--
--JOIN queue_history c
--    ON q.queue_id = c.queue_id
--    AND c.action_type = 'CALLED'
--
--ORDER BY q.queue_id;

-- Generate unique queue ticket IDs
CREATE SEQUENCE queue_tickets_seq
START WITH 4
INCREMENT BY 1
NOCACHE
NOCYCLE;

-- Generate unique queue history IDs
CREATE SEQUENCE queue_history_seq
START WITH 10
INCREMENT BY 1
NOCACHE
NOCYCLE;
