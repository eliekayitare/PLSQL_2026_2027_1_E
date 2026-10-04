-- =====================================================================
-- LAB SETUP SCRIPT (SELF-MADE DATASET)
-- Rebuilt from the table descriptions in the course notes (section 1.4)
-- because the lecturer's official setup script was not available.
-- It is NOT the official dataset: names and values were invented, so your
-- results may differ from the lecturer's database. State this in your README.
-- Run in SQL Developer as user LECTURER on XEPDB1 with F5 (Run Script).
-- WARNING: it drops and recreates the five lab tables (and their data).
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON

-- 1. Drop old tables if they exist (ignores 'table does not exist')
BEGIN
  FOR t IN (SELECT column_value AS name FROM TABLE(sys.odcivarchar2list(
              'ENROLLMENTS','STUDENTS','COURSES','DEPARTMENTS','EMPLOYEES'))) LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP TABLE ' || t.name || ' CASCADE CONSTRAINTS';
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE != -942 THEN RAISE; END IF;
    END;
  END LOOP;
END;
/

-- 2. Create tables
CREATE TABLE employees (
  employee_id    NUMBER(4)     CONSTRAINT pk_employees PRIMARY KEY,
  first_name     VARCHAR2(50)  NOT NULL,
  last_name      VARCHAR2(50)  NOT NULL,
  email          VARCHAR2(100) CONSTRAINT uq_emp_email UNIQUE,
  phone          VARCHAR2(20),
  hire_date      DATE          NOT NULL,
  job_title      VARCHAR2(60),
  salary         NUMBER(10,2)  CONSTRAINT ck_emp_salary CHECK (salary > 0),
  commission_pct NUMBER(3,2),
  department     VARCHAR2(50),
  manager_id     NUMBER(4)     CONSTRAINT fk_emp_manager REFERENCES employees(employee_id)
);

CREATE TABLE departments (
  department_id   NUMBER(3)     CONSTRAINT pk_departments PRIMARY KEY,
  department_name VARCHAR2(50)  NOT NULL CONSTRAINT uq_dept_name UNIQUE,
  manager_id      NUMBER(4)     CONSTRAINT fk_dept_manager REFERENCES employees(employee_id),
  location        VARCHAR2(60),
  budget          NUMBER(12,2)
);

CREATE TABLE students (
  student_id      NUMBER(4)     CONSTRAINT pk_students PRIMARY KEY,
  first_name      VARCHAR2(50)  NOT NULL,
  last_name       VARCHAR2(50)  NOT NULL,
  email           VARCHAR2(100) NOT NULL CONSTRAINT uq_stu_email UNIQUE,
  phone           VARCHAR2(20),
  date_of_birth   DATE,
  enrollment_date DATE,
  gpa             NUMBER(3,2)   CONSTRAINT ck_stu_gpa CHECK (gpa BETWEEN 0 AND 4),
  status          VARCHAR2(20)
);

CREATE TABLE courses (
  course_id     NUMBER(3)     CONSTRAINT pk_courses PRIMARY KEY,
  course_name   VARCHAR2(100) NOT NULL,
  course_code   VARCHAR2(10)  NOT NULL CONSTRAINT uq_course_code UNIQUE,
  credits       NUMBER(1)     CONSTRAINT ck_course_credits CHECK (credits BETWEEN 1 AND 5),
  instructor    VARCHAR2(100),
  department    VARCHAR2(50),
  max_students  NUMBER(3),
  semester      VARCHAR2(20)
);

CREATE TABLE enrollments (
  enrollment_id   NUMBER(4)    CONSTRAINT pk_enrollments PRIMARY KEY,
  student_id      NUMBER(4)    NOT NULL CONSTRAINT fk_enr_student REFERENCES students(student_id),
  course_id       NUMBER(3)    NOT NULL CONSTRAINT fk_enr_course  REFERENCES courses(course_id),
  enrollment_date DATE,
  grade           VARCHAR2(2),
  score           NUMBER(5,2),
  status          VARCHAR2(20),
  CONSTRAINT uq_enr_student_course UNIQUE (student_id, course_id)
);

-- 3. Employees (40), inserted in ID order so every manager exists before staff

INSERT INTO employees VALUES (1, 'John', 'Manager', 'john.manager@auca.ac.rw', '0788000001', DATE '2015-03-01', 'Department Head', 95000, 0.1, 'Computer Science', NULL);
INSERT INTO employees VALUES (2, 'Grace', 'Uwimana', 'grace.uwimana@auca.ac.rw', '0788000002', DATE '2014-08-15', 'Full Professor', 88000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (3, 'David', 'Habimana', 'david.habimana@auca.ac.rw', '0788000003', DATE '2018-01-10', 'Software Developer', 72000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (4, 'Sarah', 'Ingabire', 'sarah.ingabire@auca.ac.rw', '0788000004', DATE '2021-09-01', 'Assistant Professor', 68000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (5, 'Tom', 'Engineer', 'tom.engineer@auca.ac.rw', '0788000005', DATE '2019-09-15', 'Software Engineer', 80000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (6, 'Eric', 'Niyonzima', 'eric.niyonzima@auca.ac.rw', '0788000006', DATE '2022-02-14', 'Lab Technician', 62000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (7, 'Claire', 'Mutesi', 'claire.mutesi@auca.ac.rw', '0788000007', DATE '2017-06-20', 'Associate Professor', 78000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (8, 'Patrick', 'Nkurunziza', 'patrick.nkurunziza@auca.ac.rw', '0788000008', DATE '2023-05-02', 'Junior Developer', 59000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (9, 'Diane', 'Uwase', 'diane.uwase@auca.ac.rw', '0788000009', DATE '2020-11-23', 'IT Coordinator', 66000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (10, 'Joseph', 'Bizimana', 'joseph.bizimana@auca.ac.rw', '0788000010', DATE '2016-04-18', 'Database Administrator', 75000, NULL, 'Computer Science', 1);
INSERT INTO employees VALUES (11, 'Robert', 'Kamanzi', 'robert.kamanzi@auca.ac.rw', '0788000011', DATE '2012-09-01', 'Full Professor', 98000, NULL, 'Mathematics', NULL);
INSERT INTO employees VALUES (12, 'Alice', 'Murekatete', 'alice.murekatete@auca.ac.rw', '0788000012', DATE '2016-01-18', 'Associate Professor', 82000, NULL, 'Mathematics', 11);
INSERT INTO employees VALUES (13, 'Samuel', 'Rugamba', 'samuel.rugamba@auca.ac.rw', '0788000013', DATE '2017-08-28', 'Associate Professor', 79000, NULL, 'Mathematics', 11);
INSERT INTO employees VALUES (14, 'Nina', 'Kayitesi', 'nina.kayitesi@auca.ac.rw', '0788000014', DATE '2020-02-03', 'Assistant Professor', 71000, NULL, 'Mathematics', 11);
INSERT INTO employees VALUES (15, 'Peter', 'Gasana', 'peter.gasana@auca.ac.rw', '0788000015', DATE '2021-03-15', 'Assistant Professor', 69000, NULL, 'Mathematics', 11);
INSERT INTO employees VALUES (16, 'Olive', 'Mukeshimana', 'olive.mukeshimana@auca.ac.rw', '0788000016', DATE '2022-07-11', 'Math Coordinator', 62000, NULL, 'Mathematics', 11);
INSERT INTO employees VALUES (17, 'Jean', 'Habyarimana', 'jean.habyarimana@auca.ac.rw', '0788000017', DATE '2013-05-06', 'Engineering Manager', 90000, NULL, 'Engineering', NULL);
INSERT INTO employees VALUES (18, 'Linda', 'Umutoni', 'linda.umutoni@auca.ac.rw', '0788000018', DATE '2016-10-03', 'Civil Engineer', 76000, NULL, 'Engineering', 17);
INSERT INTO employees VALUES (19, 'Kevin', 'Mugisha', 'kevin.mugisha@auca.ac.rw', '0788000019', DATE '2018-03-19', 'Electrical Engineer', 74000, NULL, 'Engineering', 17);
INSERT INTO employees VALUES (20, 'Marie', 'Uwera', 'marie.uwera@auca.ac.rw', '0788000020', DATE '2019-07-08', 'Mechanical Engineer', 72000, NULL, 'Engineering', 17);
INSERT INTO employees VALUES (21, 'Paul', 'Rutayisire', 'paul.rutayisire@auca.ac.rw', '0788000021', DATE '2015-09-14', 'Associate Professor', 80000, NULL, 'Engineering', 17);
INSERT INTO employees VALUES (22, 'Amy', 'Carter', 'amy.carter@auca.ac.rw', '0788000022', DATE '2011-08-22', 'Full Professor', 105000, NULL, 'Engineering', 17);
INSERT INTO employees VALUES (23, 'Brian', 'Nsabimana', 'brian.nsabimana@auca.ac.rw', '0788000023', DATE '2022-01-24', 'Assistant Professor', 66000, NULL, 'Engineering', 17);
INSERT INTO employees VALUES (24, 'Chantal', 'Uwamahoro', 'chantal.uwamahoro@auca.ac.rw', '0788000024', DATE '2023-09-04', 'Engineering Technician', 58000, NULL, 'Engineering', 17);
INSERT INTO employees VALUES (25, 'Michael', 'Karangwa', 'michael.karangwa@auca.ac.rw', '0788000025', DATE '2014-02-10', 'Business Development Manager', 92000, 0.15, 'Business', NULL);
INSERT INTO employees VALUES (26, 'Sandra', 'Mukarwego', 'sandra.mukarwego@auca.ac.rw', '0788000026', DATE '2019-04-29', 'Marketing Coordinator', 64000, 0.05, 'Business', 25);
INSERT INTO employees VALUES (27, 'Felix', 'Ndayisaba', 'felix.ndayisaba@auca.ac.rw', '0788000027', DATE '2016-06-13', 'Associate Professor', 81000, NULL, 'Business', 25);
INSERT INTO employees VALUES (28, 'Josiane', 'Iradukunda', 'josiane.iradukunda@auca.ac.rw', '0788000028', DATE '2021-08-30', 'Assistant Professor', 67000, NULL, 'Business', 25);
INSERT INTO employees VALUES (29, 'Aline', 'Umutesi', 'aline.umutesi@auca.ac.rw', '0788000029', DATE '2020-01-20', 'Accountant', 63000, NULL, 'Business', 25);
INSERT INTO employees VALUES (30, 'Moses', 'Tuyishime', 'moses.tuyishime@auca.ac.rw', '0788000030', DATE '2022-10-10', 'Lecturer', 60000, NULL, 'Business', 25);
INSERT INTO employees VALUES (31, 'Hannah', 'Uwineza', 'hannah.uwineza@auca.ac.rw', '0788000031', DATE '2013-09-09', 'Full Professor', 91000, NULL, 'Psychology', NULL);
INSERT INTO employees VALUES (32, 'Isaac', 'Manzi', 'isaac.manzi@auca.ac.rw', '0788000032', DATE '2017-02-27', 'Associate Professor', 78000, NULL, 'Psychology', 31);
INSERT INTO employees VALUES (33, 'Ruth', 'Akimana', 'ruth.akimana@auca.ac.rw', '0788000033', DATE '2021-01-18', 'Assistant Professor', 68000, NULL, 'Psychology', 31);
INSERT INTO employees VALUES (34, 'Daniel', 'Kalisa', 'daniel.kalisa@auca.ac.rw', '0788000034', DATE '2022-05-23', 'Counselor', 56000, NULL, 'Psychology', 31);
INSERT INTO employees VALUES (35, 'Esther', 'Ishimwe', 'esther.ishimwe@auca.ac.rw', '0788000035', DATE '2020-09-07', 'Research Coordinator', 61000, NULL, 'Psychology', 31);
INSERT INTO employees VALUES (36, 'Nadine', 'Uwamariya', 'nadine.uwamariya@auca.ac.rw', '0788000036', DATE '2015-12-01', 'Administrative Manager', 78000, NULL, 'Administration', NULL);
INSERT INTO employees VALUES (37, 'Innocent', 'Hakizimana', 'innocent.hakizimana@auca.ac.rw', '0788000037', DATE '2019-03-11', 'Admin Assistant', 52000, NULL, 'Administration', 36);
INSERT INTO employees VALUES (38, 'Beatha', 'Mukashema', 'beatha.mukashema@auca.ac.rw', '0788000038', DATE '2018-06-04', 'HR Coordinator', 58000, NULL, 'Administration', 36);
INSERT INTO employees VALUES (39, 'Vincent', 'Rwigema', 'vincent.rwigema@auca.ac.rw', '0788000039', DATE '2021-11-15', 'Registrar Clerk', 50000, NULL, 'Administration', 36);
INSERT INTO employees VALUES (40, 'Clarisse', 'Nikuze', 'clarisse.nikuze@auca.ac.rw', '0788000040', DATE '2017-07-31', 'Finance Officer', 64000, NULL, 'Administration', 36);

-- 4. Departments (6)
INSERT INTO departments VALUES (10, 'Computer Science', 1, 'Block A, Kigali Campus', 800000);
INSERT INTO departments VALUES (20, 'Mathematics', 11, 'Block B, Kigali Campus', 450000);
INSERT INTO departments VALUES (30, 'Engineering', 17, 'Block C, Kigali Campus', 700000);
INSERT INTO departments VALUES (40, 'Business', 25, 'Block D, Kigali Campus', 395000);
INSERT INTO departments VALUES (50, 'Psychology', 31, 'Block E, Kigali Campus', 420000);
INSERT INTO departments VALUES (60, 'Administration', 36, 'Admin Building', 320000);

-- 5. Courses (15)
INSERT INTO courses VALUES (101, 'Introduction to Programming', 'CS101', 3, 'Grace Uwimana', 'Computer Science', 30, 'Fall 2025');
INSERT INTO courses VALUES (102, 'Database Management Systems', 'CS201', 4, 'Claire Mutesi', 'Computer Science', 25, 'Fall 2025');
INSERT INTO courses VALUES (103, 'PL/SQL Programming', 'CS202', 3, 'Joseph Bizimana', 'Computer Science', 10, 'Spring 2026');
INSERT INTO courses VALUES (104, 'Data Structures and Algorithms', 'CS203', 4, 'Grace Uwimana', 'Computer Science', 20, 'Spring 2026');
INSERT INTO courses VALUES (105, 'Calculus I', 'MT101', 4, 'Robert Kamanzi', 'Mathematics', 15, 'Fall 2025');
INSERT INTO courses VALUES (106, 'Linear Algebra', 'MT201', 3, 'Alice Murekatete', 'Mathematics', 20, 'Spring 2026');
INSERT INTO courses VALUES (107, 'Principles of Management', 'BS101', 3, 'Felix Ndayisaba', 'Business', 12, 'Fall 2025');
INSERT INTO courses VALUES (108, 'Financial Accounting', 'BS201', 3, 'Josiane Iradukunda', 'Business', 10, 'Spring 2026');
INSERT INTO courses VALUES (109, 'Engineering Mechanics', 'EN101', 4, 'Paul Rutayisire', 'Engineering', 15, 'Fall 2025');
INSERT INTO courses VALUES (110, 'Machine Learning', 'CS301', 4, 'Claire Mutesi', 'Computer Science', 25, 'Spring 2026');
INSERT INTO courses VALUES (111, 'Circuit Analysis', 'EN201', 3, 'Linda Umutoni', 'Engineering', 30, 'Spring 2026');
INSERT INTO courses VALUES (112, 'Introduction to Psychology', 'PS101', 3, 'Hannah Uwineza', 'Psychology', 20, 'Fall 2025');
INSERT INTO courses VALUES (113, 'Cognitive Psychology', 'PS201', 3, 'Isaac Manzi', 'Psychology', 12, 'Spring 2026');
INSERT INTO courses VALUES (114, 'Marketing Strategy', 'BS301', 3, 'Michael Karangwa', 'Business', 15, 'Spring 2026');
INSERT INTO courses VALUES (115, 'Discrete Mathematics', 'MT301', 3, 'Samuel Rugamba', 'Mathematics', 10, 'Fall 2025');

-- 6. Students (50)
INSERT INTO students VALUES (1001, 'Alice', 'Johnson', 'alice.johnson@email.com', '0781399869', DATE '2002-03-24', DATE '2023-02-06', 3.8, 'Active');
INSERT INTO students VALUES (1002, 'Bob', 'Smith', 'bob.smith@email.com', '0779730911', DATE '1999-07-07', DATE '2025-02-03', 3.2, 'Active');
INSERT INTO students VALUES (1003, 'Carol', 'Williams', 'carol.williams@email.com', '0770753645', DATE '1998-09-30', DATE '2024-02-05', 3.95, 'Active');
INSERT INTO students VALUES (1004, 'David', 'Brown', 'david.brown@email.com', '0781518844', DATE '1998-11-07', DATE '2024-02-05', 3.55, 'Active');
INSERT INTO students VALUES (1005, 'Emma', 'Davis', 'emma.davis@email.com', '0794055761', DATE '2005-05-28', DATE '2024-09-02', 2.8, 'Active');
INSERT INTO students VALUES (1006, 'Frank', 'Miller', 'frank.miller@email.com', '0787168976', DATE '1998-08-27', DATE '2024-09-02', 3.4, 'Active');
INSERT INTO students VALUES (1007, 'Grace', 'Wilson', 'grace.wilson@email.com', '0769788093', DATE '2004-10-07', DATE '2025-02-03', 3.65, 'Active');
INSERT INTO students VALUES (1008, 'Henry', 'Moore', 'henry.moore@email.com', '0781967273', DATE '1998-04-25', DATE '2023-09-04', 3.9, 'Active');
INSERT INTO students VALUES (1009, 'Irene', 'Taylor', 'irene.taylor@email.com', '0777848648', DATE '1999-06-18', DATE '2023-02-06', 3.0, 'Active');
INSERT INTO students VALUES (1010, 'Jack', 'Anderson', 'jack.anderson@email.com', '0776634400', DATE '2003-02-25', DATE '2025-09-01', 3.72, 'Active');
INSERT INTO students VALUES (1011, 'Karen', 'Thomas', 'karen.thomas@email.com', '0778753477', DATE '1999-10-11', DATE '2023-09-04', 3.4, 'Active');
INSERT INTO students VALUES (1012, 'Liam', 'Jackson', 'liam.jackson@gmail.com', '0768045717', DATE '2000-03-12', DATE '2025-02-03', 3.25, 'Active');
INSERT INTO students VALUES (1013, 'Mia', 'White', 'mia.white@auca.ac.rw', '0747267147', DATE '2001-03-22', DATE '2025-09-01', 3.94, 'Active');
INSERT INTO students VALUES (1014, 'Noah', 'Harris', 'noah.harris@email.com', '0762701079', DATE '2005-03-24', DATE '2024-02-05', 3.62, 'Active');
INSERT INTO students VALUES (1015, 'Olivia', 'Martin', 'olivia.martin@yahoo.com', '0733190845', DATE '1998-09-15', DATE '2025-02-03', 2.62, 'Active');
INSERT INTO students VALUES (1016, 'Paul', 'Thompson', 'paul.thompson@email.com', '0797283792', DATE '2005-08-18', DATE '2023-09-04', 3.5, 'Active');
INSERT INTO students VALUES (1017, 'Quinn', 'Garcia', 'quinn.garcia@gmail.com', '0716229486', DATE '1999-03-18', DATE '2025-02-03', 3.26, 'Active');
INSERT INTO students VALUES (1018, 'Ryan', 'Martinez', 'ryan.martinez@auca.ac.rw', '0736016105', DATE '1999-05-27', DATE '2024-09-02', 3.28, 'Active');
INSERT INTO students VALUES (1019, 'Sophia', 'Robinson', 'sophia.robinson@email.com', '0700875475', DATE '2004-06-27', DATE '2025-09-01', 3.65, 'Active');
INSERT INTO students VALUES (1020, 'Tom', 'Clark', 'tom.clark@yahoo.com', '0777992298', DATE '2001-05-14', DATE '2023-09-04', 3.87, 'Active');
INSERT INTO students VALUES (1021, 'Uma', 'Rodriguez', 'uma.rodriguez@email.com', '0793186032', DATE '2001-10-10', DATE '2023-09-04', 3.0, 'Active');
INSERT INTO students VALUES (1022, 'Victor', 'Lewis', 'victor.lewis@gmail.com', '0707370283', DATE '1999-04-08', DATE '2023-02-06', 3.9, 'Active');
INSERT INTO students VALUES (1023, 'Wendy', 'Lee', 'wendy.lee@auca.ac.rw', '0726468616', DATE '1999-01-16', DATE '2025-02-03', 2.71, 'Active');
INSERT INTO students VALUES (1024, 'Xavier', 'Walker', 'xavier.walker@email.com', '0777647258', DATE '2004-05-31', DATE '2024-02-05', 2.76, 'Active');
INSERT INTO students VALUES (1025, 'Yvonne', 'Hall', 'yvonne.hall@yahoo.com', '0784133017', DATE '2002-09-03', DATE '2024-09-02', 3.29, 'Active');
INSERT INTO students VALUES (1026, 'Zack', 'Allen', 'zack.allen@email.com', '0720525898', DATE '2004-09-11', DATE '2025-09-01', 3.32, 'Active');
INSERT INTO students VALUES (1027, 'Aline', 'Uwase', 'aline.uwase@gmail.com', '0789394948', DATE '2004-09-08', DATE '2023-09-04', 3.57, 'Active');
INSERT INTO students VALUES (1028, 'Bosco', 'Habimana', 'bosco.habimana@auca.ac.rw', '0762105218', DATE '2004-10-05', DATE '2023-09-04', 2.9, 'Active');
INSERT INTO students VALUES (1029, 'Chantal', 'Mukamana', 'chantal.mukamana@email.com', '0745244106', DATE '2003-08-10', DATE '2024-02-05', 3.76, 'Active');
INSERT INTO students VALUES (1030, 'Didier', 'Niyonsenga', 'didier.niyonsenga@yahoo.com', '0713041189', DATE '2002-05-14', DATE '2024-02-05', 2.52, 'Active');
INSERT INTO students VALUES (1031, 'Espoir', 'Ishimwe', 'espoir.ishimwe@email.com', '0790659397', DATE '2003-04-07', DATE '2024-02-05', 3.18, 'Active');
INSERT INTO students VALUES (1032, 'Fabrice', 'Nsengiyumva', 'fabrice.nsengiyumva@gmail.com', '0758464506', DATE '1997-11-10', DATE '2024-09-02', 3.82, 'Active');
INSERT INTO students VALUES (1033, 'Gisele', 'Umuhoza', 'gisele.umuhoza@auca.ac.rw', '0714659085', DATE '2002-07-27', DATE '2023-02-06', 3.0, 'On Leave');
INSERT INTO students VALUES (1034, 'Herve', 'Ndayambaje', 'herve.ndayambaje@email.com', '0712911028', DATE '2000-08-17', DATE '2023-09-04', 3.58, 'Active');
INSERT INTO students VALUES (1035, 'Immaculee', 'Uwera', 'immaculee.uwera@yahoo.com', '0740692566', DATE '2000-09-22', DATE '2024-02-05', 3.96, 'Active');
INSERT INTO students VALUES (1036, 'Jean-Paul', 'Kamanzi', 'jean-paul.kamanzi@email.com', '0732280886', DATE '2004-07-08', DATE '2024-09-02', 3.13, 'Active');
INSERT INTO students VALUES (1037, 'Kevin', 'Mugabo', 'kevin.mugabo@gmail.com', '0704876452', DATE '1999-01-07', DATE '2024-02-05', 2.84, 'Active');
INSERT INTO students VALUES (1038, 'Laetitia', 'Nyirahabimana', 'laetitia.nyirahabimana@auca.ac.rw', '0780845850', DATE '2002-04-30', DATE '2025-09-01', 3.76, 'Active');
INSERT INTO students VALUES (1039, 'Moise', 'Ntirenganya', 'moise.ntirenganya@email.com', '0737038265', DATE '2000-02-08', DATE '2025-09-01', 3.44, 'Active');
INSERT INTO students VALUES (1040, 'Nadine', 'Umuhoza', 'nadine.umuhoza@yahoo.com', '0735577879', DATE '2000-08-15', DATE '2023-09-04', 2.91, 'Active');
INSERT INTO students VALUES (1041, 'Olivier', 'Hakizimana', 'olivier.hakizimana@email.com', '0727058602', DATE '2004-05-28', DATE '2024-02-05', 3.44, 'On Leave');
INSERT INTO students VALUES (1042, 'Peace', 'Irakoze', 'peace.irakoze@gmail.com', '0742108394', DATE '2002-05-30', DATE '2023-02-06', 3.32, 'Active');
INSERT INTO students VALUES (1043, 'Quentin', 'Bizimungu', 'quentin.bizimungu@auca.ac.rw', '0788281126', DATE '2006-09-10', DATE '2025-02-03', 3.09, 'Active');
INSERT INTO students VALUES (1044, 'Rachel', 'Mutoni', 'rachel.mutoni@email.com', '0793244845', DATE '2001-03-03', DATE '2024-02-05', 2.97, 'Active');
INSERT INTO students VALUES (1045, 'Samuel', 'Gatera', 'samuel.gatera@yahoo.com', '0709765828', DATE '1996-12-02', DATE '2023-09-04', 2.78, 'Active');
INSERT INTO students VALUES (1046, 'Teta', 'Kayitesi', 'teta.kayitesi@email.com', '0720180515', DATE '2003-06-27', DATE '2023-02-06', 3.31, 'Active');
INSERT INTO students VALUES (1047, 'Ulrich', 'Niyigena', 'ulrich.niyigena@gmail.com', '0793215711', DATE '2004-02-25', DATE '2024-02-05', 2.73, 'On Leave');
INSERT INTO students VALUES (1048, 'Vestine', 'Murekatete', 'vestine.murekatete@auca.ac.rw', '0715771883', DATE '2004-04-23', DATE '2024-09-02', 2.95, 'Active');
INSERT INTO students VALUES (1049, 'Wilson', 'Tuyisenge', 'wilson.tuyisenge@email.com', '0795111744', DATE '1999-12-12', DATE '2024-02-05', 3.18, 'Active');
INSERT INTO students VALUES (1050, 'Yolande', 'Ingabire', 'yolande.ingabire@yahoo.com', '0788557652', DATE '2005-08-20', DATE '2025-09-01', 2.99, 'Active');

-- 7. Enrollments (75)
INSERT INTO enrollments VALUES (1, 1001, 101, DATE '2023-04-12', 'B', 88.4, 'Completed');
INSERT INTO enrollments VALUES (2, 1001, 102, DATE '2023-02-17', 'B', 84.1, 'Completed');
INSERT INTO enrollments VALUES (3, 1001, 103, DATE '2023-07-10', 'C', 70.5, 'Active');
INSERT INTO enrollments VALUES (4, 1001, 109, DATE '2023-03-17', 'C', 71.0, 'Active');
INSERT INTO enrollments VALUES (5, 1002, 101, DATE '2025-06-03', 'B', 85.5, 'Completed');
INSERT INTO enrollments VALUES (6, 1002, 105, DATE '2025-04-06', 'C', 73.2, 'Completed');
INSERT INTO enrollments VALUES (7, 1003, 101, DATE '2024-06-15', 'D', 62.8, 'Completed');
INSERT INTO enrollments VALUES (8, 1003, 102, DATE '2024-02-15', 'C', 72.5, 'Active');
INSERT INTO enrollments VALUES (9, 1003, 106, DATE '2024-03-05', 'D', 65.4, 'Completed');
INSERT INTO enrollments VALUES (10, 1004, 104, DATE '2024-06-07', 'C', 74.0, 'Active');
INSERT INTO enrollments VALUES (11, 1006, 107, DATE '2025-01-15', 'C', 76.5, 'Active');
INSERT INTO enrollments VALUES (12, 1006, 110, DATE '2024-10-07', 'A', 95.0, 'Completed');
INSERT INTO enrollments VALUES (13, 1007, 101, DATE '2025-05-24', 'B', 82.7, 'Completed');
INSERT INTO enrollments VALUES (14, 1007, 102, DATE '2025-05-04', 'D', 68.0, 'Active');
INSERT INTO enrollments VALUES (15, 1007, 104, DATE '2025-05-08', 'B', 81.9, 'Active');
INSERT INTO enrollments VALUES (16, 1008, 113, DATE '2024-01-23', 'C', 74.2, 'Active');
INSERT INTO enrollments VALUES (17, 1009, 104, DATE '2023-03-05', 'C', 71.2, 'Completed');
INSERT INTO enrollments VALUES (18, 1009, 110, DATE '2023-02-07', 'C', 79.3, 'Active');
INSERT INTO enrollments VALUES (19, 1010, 101, DATE '2025-10-14', 'A', 95.0, 'Completed');
INSERT INTO enrollments VALUES (20, 1010, 106, DATE '2025-09-22', 'B', 82.3, 'Active');
INSERT INTO enrollments VALUES (21, 1010, 110, DATE '2026-02-28', 'C', 79.0, 'Completed');
INSERT INTO enrollments VALUES (22, 1011, 102, DATE '2024-01-25', 'C', 74.7, 'Active');
INSERT INTO enrollments VALUES (23, 1011, 109, DATE '2023-12-04', 'F', 59.2, 'Completed');
INSERT INTO enrollments VALUES (24, 1012, 103, DATE '2025-07-30', NULL, NULL, 'Dropped');
INSERT INTO enrollments VALUES (25, 1012, 107, DATE '2025-06-14', 'B', 81.8, 'Completed');
INSERT INTO enrollments VALUES (26, 1013, 101, DATE '2025-10-19', NULL, NULL, 'Active');
INSERT INTO enrollments VALUES (27, 1013, 109, DATE '2026-02-14', 'B', 81.0, 'Active');
INSERT INTO enrollments VALUES (28, 1014, 102, DATE '2024-03-28', 'C', 77.5, 'Completed');
INSERT INTO enrollments VALUES (29, 1014, 112, DATE '2024-04-11', 'C', 73.4, 'Completed');
INSERT INTO enrollments VALUES (30, 1015, 103, DATE '2025-08-01', 'C', 73.6, 'Completed');
INSERT INTO enrollments VALUES (31, 1015, 106, DATE '2025-07-15', NULL, NULL, 'Active');
INSERT INTO enrollments VALUES (32, 1016, 102, DATE '2023-12-03', 'C', 72.0, 'Active');
INSERT INTO enrollments VALUES (33, 1016, 104, DATE '2023-12-13', 'C', 76.1, 'Completed');
INSERT INTO enrollments VALUES (34, 1017, 101, DATE '2025-05-12', 'C', 76.1, 'Completed');
INSERT INTO enrollments VALUES (35, 1017, 107, DATE '2025-07-12', 'C', 78.1, 'Active');
INSERT INTO enrollments VALUES (36, 1018, 103, DATE '2025-01-09', 'C', 77.3, 'Completed');
INSERT INTO enrollments VALUES (37, 1018, 104, DATE '2025-02-14', NULL, NULL, 'Active');
INSERT INTO enrollments VALUES (38, 1019, 103, DATE '2025-09-05', 'A', 91.3, 'Active');
INSERT INTO enrollments VALUES (39, 1019, 105, DATE '2026-01-24', 'C', 75.9, 'Completed');
INSERT INTO enrollments VALUES (40, 1020, 103, DATE '2024-01-03', 'D', 69.7, 'Active');
INSERT INTO enrollments VALUES (41, 1020, 111, DATE '2023-11-25', NULL, NULL, 'Active');
INSERT INTO enrollments VALUES (42, 1021, 101, DATE '2023-12-10', 'D', 69.8, 'Completed');
INSERT INTO enrollments VALUES (43, 1021, 106, DATE '2024-02-29', 'C', 74.0, 'Completed');
INSERT INTO enrollments VALUES (44, 1022, 107, DATE '2023-06-17', 'D', 62.5, 'Completed');
INSERT INTO enrollments VALUES (45, 1022, 110, DATE '2023-02-27', NULL, NULL, 'Dropped');
INSERT INTO enrollments VALUES (46, 1023, 101, DATE '2025-07-19', 'B', 83.6, 'Active');
INSERT INTO enrollments VALUES (47, 1023, 106, DATE '2025-04-21', 'A', 94.4, 'Completed');
INSERT INTO enrollments VALUES (48, 1024, 103, DATE '2024-06-29', 'A', 92.3, 'Active');
INSERT INTO enrollments VALUES (49, 1024, 108, DATE '2024-02-12', 'C', 76.0, 'Completed');
INSERT INTO enrollments VALUES (50, 1025, 110, DATE '2024-10-16', 'C', 74.3, 'Completed');
INSERT INTO enrollments VALUES (51, 1025, 112, DATE '2024-10-12', 'C', 76.6, 'Active');
INSERT INTO enrollments VALUES (52, 1026, 110, DATE '2026-02-17', 'B', 89.5, 'Active');
INSERT INTO enrollments VALUES (53, 1026, 113, DATE '2026-01-14', 'C', 77.0, 'Completed');
INSERT INTO enrollments VALUES (54, 1027, 108, DATE '2023-12-17', 'C', 76.4, 'Completed');
INSERT INTO enrollments VALUES (55, 1027, 110, DATE '2023-09-09', NULL, NULL, 'Dropped');
INSERT INTO enrollments VALUES (56, 1028, 102, DATE '2024-02-13', 'C', 74.1, 'Completed');
INSERT INTO enrollments VALUES (57, 1028, 111, DATE '2023-10-05', 'B', 82.6, 'Active');
INSERT INTO enrollments VALUES (58, 1029, 110, DATE '2024-02-22', 'B', 82.4, 'Completed');
INSERT INTO enrollments VALUES (59, 1029, 111, DATE '2024-05-27', 'D', 64.7, 'Active');
INSERT INTO enrollments VALUES (60, 1030, 102, DATE '2024-07-13', 'B', 80.4, 'Active');
INSERT INTO enrollments VALUES (61, 1030, 105, DATE '2024-04-20', 'D', 68.0, 'Completed');
INSERT INTO enrollments VALUES (62, 1031, 113, DATE '2024-03-28', 'B', 88.1, 'Active');
INSERT INTO enrollments VALUES (63, 1032, 104, DATE '2025-02-27', 'B', 85.0, 'Completed');
INSERT INTO enrollments VALUES (64, 1033, 105, DATE '2023-04-04', 'A', 99.0, 'Completed');
INSERT INTO enrollments VALUES (65, 1034, 108, DATE '2023-10-16', 'C', 70.8, 'Active');
INSERT INTO enrollments VALUES (66, 1035, 105, DATE '2024-03-08', NULL, NULL, 'Active');
INSERT INTO enrollments VALUES (67, 1036, 107, DATE '2024-11-18', 'D', 62.9, 'Active');
INSERT INTO enrollments VALUES (68, 1037, 109, DATE '2024-06-21', NULL, NULL, 'Dropped');
INSERT INTO enrollments VALUES (69, 1038, 105, DATE '2026-02-25', NULL, NULL, 'Dropped');
INSERT INTO enrollments VALUES (70, 1039, 111, DATE '2025-12-25', 'B', 86.2, 'Completed');
INSERT INTO enrollments VALUES (71, 1040, 112, DATE '2024-02-10', 'C', 72.7, 'Completed');
INSERT INTO enrollments VALUES (72, 1041, 106, DATE '2024-05-25', NULL, NULL, 'Active');
INSERT INTO enrollments VALUES (73, 1042, 104, DATE '2023-05-13', NULL, NULL, 'Active');
INSERT INTO enrollments VALUES (74, 1043, 108, DATE '2025-07-09', 'C', 75.8, 'Active');
INSERT INTO enrollments VALUES (75, 1044, 108, DATE '2024-05-01', 'A', 91.8, 'Completed');

COMMIT;

-- 8. Check: expect 50 students, 15 courses, 75 enrollments, 40 employees, 6 departments
SELECT (SELECT COUNT(*) FROM students)    AS students,
       (SELECT COUNT(*) FROM courses)     AS courses,
       (SELECT COUNT(*) FROM enrollments) AS enrollments,
       (SELECT COUNT(*) FROM employees)   AS employees,
       (SELECT COUNT(*) FROM departments) AS departments
FROM dual;
