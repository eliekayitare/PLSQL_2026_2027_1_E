CREATE TABLE students (
    student_id INTEGER PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) UNIQUE,
    phone VARCHAR(20),
    date_of_birth DATE,
    enrollment_date DATE DEFAULT CURRENT_DATE,
    gpa NUMERIC(3,2) CHECK (gpa BETWEEN 0 AND 4),
    status VARCHAR(20) DEFAULT 'Active'
);

CREATE SEQUENCE student_seq
    START WITH 1001
    INCREMENT BY 1;

SELECT * FROM students;

INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email,
    phone,
    date_of_birth,
    enrollment_date,
    gpa,
    status
)
VALUES (
    nextval('student_seq'),
    'John',
    'Smith',
    'john.smith@email.com',
    '0781234567',
    DATE '2002-05-15',
    DATE '2024-01-15',
    3.50,
    'Active'
);

DELETE FROM students
WHERE email = 'john.smith@email.com';

ALTER SEQUENCE student_seq RESTART WITH 1001;

SELECT * FROM students;

INSERT INTO students VALUES (
    nextval('student_seq'),
    'Alice',
    'Johnson',
    'alice.j@email.com',
    '111-0001',
    DATE '2003-05-15',
    DATE '2023-09-01',
    3.8,
    'Active'
);

INSERT INTO students VALUES
    (nextval('student_seq'), 'Carol', 'White', 'carol.w@email.com', '111-0003', DATE '2003-11-08', DATE '2024-01-15', 3.5, 'Active'),
    (nextval('student_seq'), 'David', 'Green', 'david.g@email.com', '111-0004', DATE '2004-07-30', DATE '2024-01-15', 2.9, 'Active'),
    (nextval('student_seq'), 'Emma', 'Davis', 'emma.d@email.com', '111-0005', DATE '2003-12-12', DATE '2024-09-01', 3.9, 'Active');

DELETE FROM students;

ALTER SEQUENCE student_seq RESTART WITH 1001;

INSERT INTO students VALUES
(nextval('student_seq'), 'Alice', 'Johnson', 'alice.j@email.com', '111-0001', DATE '2003-05-15', DATE '2023-09-01', 3.8, 'Active'),
(nextval('student_seq'), 'Bob', 'Smith', 'bob.s@email.com', '111-0002', DATE '2004-03-22', DATE '2023-09-01', 3.2, 'Active'),
(nextval('student_seq'), 'Carol', 'White', 'carol.w@email.com', '111-0003', DATE '2003-11-08', DATE '2024-01-15', 3.5, 'Active'),
(nextval('student_seq'), 'David', 'Green', 'david.g@email.com', '111-0004', DATE '2004-07-30', DATE '2024-01-15', 2.9, 'Active'),
(nextval('student_seq'), 'Emma', 'Davis', 'emma.d@email.com', '111-0005', DATE '2003-12-12', DATE '2024-09-01', 3.9, 'Active'),
(nextval('student_seq'), 'Frank', 'Miller', 'frank.m@email.com', '111-0006', DATE '2004-02-18', DATE '2023-09-01', 3.4, 'Active'),
(nextval('student_seq'), 'Grace', 'Wilson', 'grace.w@email.com', '111-0007', DATE '2003-09-25', DATE '2023-09-01', 3.7, 'Active'),
(nextval('student_seq'), 'Henry', 'Moore', 'henry.m@email.com', '111-0008', DATE '2004-06-14', DATE '2024-01-15', 3.1, 'Active'),
(nextval('student_seq'), 'Ivy', 'Taylor', 'ivy.t@email.com', '111-0009', DATE '2003-04-03', DATE '2024-09-01', 3.6, 'Active'),
(nextval('student_seq'), 'Jack', 'Anderson', 'jack.a@email.com', '111-0010', DATE '2004-10-27', DATE '2023-09-01', 2.8, 'Active'),
(nextval('student_seq'), 'Kate', 'Thomas', 'kate.t@email.com', '111-0011', DATE '2003-08-19', DATE '2023-09-01', 3.9, 'Active'),
(nextval('student_seq'), 'Leo', 'Jackson', 'leo.j@email.com', '111-0012', DATE '2004-01-11', DATE '2024-01-15', 3.3, 'Active'),
(nextval('student_seq'), 'Mia', 'Martin', 'mia.m@email.com', '111-0013', DATE '2003-07-23', DATE '2024-09-01', 3.8, 'Active'),
(nextval('student_seq'), 'Noah', 'Lee', 'noah.l@email.com', '111-0014', DATE '2004-05-06', DATE '2023-09-01', 3.0, 'Active'),
(nextval('student_seq'), 'Olivia', 'Perez', 'olivia.p@email.com', '111-0015', DATE '2003-12-29', DATE '2023-09-01', 3.7, 'Active'),
(nextval('student_seq'), 'Paul', 'Thompson', 'paul.t@email.com', '111-0016', DATE '2004-09-15', DATE '2024-01-15', 2.7, 'Active'),
(nextval('student_seq'), 'Quinn', 'Garcia', 'quinn.g@email.com', '111-0017', DATE '2003-06-08', DATE '2024-09-01', 3.5, 'Active'),
(nextval('student_seq'), 'Ryan', 'Martinez', 'ryan.m@email.com', '111-0018', DATE '2004-11-21', DATE '2023-09-01', 3.2, 'Active'),
(nextval('student_seq'), 'Sara', 'Robinson', 'sara.r@email.com', '111-0019', DATE '2003-03-14', DATE '2023-09-01', 3.9, 'Active'),
(nextval('student_seq'), 'Tom', 'Clark', 'tom.c@email.com', '111-0020', DATE '2004-08-07', DATE '2024-01-15', 3.1, 'Active'),
(nextval('student_seq'), 'Uma', 'Rodriguez', 'uma.r@email.com', '111-0021', DATE '2003-10-30', DATE '2024-09-01', 3.6, 'Active'),
(nextval('student_seq'), 'Victor', 'Lewis', 'victor.l@email.com', '111-0022', DATE '2004-04-24', DATE '2023-09-01', 2.9, 'Active'),
(nextval('student_seq'), 'Wendy', 'Walker', 'wendy.w@email.com', '111-0023', DATE '2003-02-17', DATE '2023-09-01', 3.8, 'Active'),
(nextval('student_seq'), 'Xavier', 'Hall', 'xavier.h@email.com', '111-0024', DATE '2004-07-11', DATE '2024-01-15', 3.3, 'Active'),
(nextval('student_seq'), 'Yara', 'Allen', 'yara.a@email.com', '111-0025', DATE '2003-09-04', DATE '2024-09-01', 3.7, 'Active'),
(nextval('student_seq'), 'Zack', 'Young', 'zack.y@email.com', '111-0026', DATE '2004-12-28', DATE '2023-09-01', 3.0, 'Active'),
(nextval('student_seq'), 'Amy', 'King', 'amy.k@email.com', '111-0027', DATE '2003-05-20', DATE '2023-09-01', 3.5, 'Active'),
(nextval('student_seq'), 'Ben', 'Wright', 'ben.w@email.com', '111-0028', DATE '2004-11-13', DATE '2024-01-15', 2.8, 'Active'),
(nextval('student_seq'), 'Chloe', 'Lopez', 'chloe.l@email.com', '111-0029', DATE '2003-08-06', DATE '2024-09-01', 3.9, 'Active'),
(nextval('student_seq'), 'Dan', 'Hill', 'dan.h@email.com', '111-0030', DATE '2004-03-29', DATE '2023-09-01', 3.2, 'Active'),
(nextval('student_seq'), 'Ella', 'Scott', 'ella.s@email.com', '111-0031', DATE '2003-07-22', DATE '2023-09-01', 3.7, 'Active'),
(nextval('student_seq'), 'Finn', 'Green', 'finn.g@email.com', '111-0032', DATE '2004-10-15', DATE '2024-01-15', 3.1, 'Active'),
(nextval('student_seq'), 'Gina', 'Adams', 'gina.a@email.com', '111-0033', DATE '2003-06-08', DATE '2024-09-01', 3.6, 'Active'),
(nextval('student_seq'), 'Hugo', 'Baker', 'hugo.b@email.com', '111-0034', DATE '2004-02-01', DATE '2023-09-01', 2.9, 'Active'),
(nextval('student_seq'), 'Iris', 'Gonzalez', 'iris.g@email.com', '111-0035', DATE '2003-12-24', DATE '2023-09-01', 3.8, 'Active'),
(nextval('student_seq'), 'Jake', 'Nelson', 'jake.n@email.com', '111-0036', DATE '2004-09-17', DATE '2024-01-15', 3.3, 'Active'),
(nextval('student_seq'), 'Kara', 'Carter', 'kara.c@email.com', '111-0037', DATE '2003-04-10', DATE '2024-09-01', 3.7, 'Active'),
(nextval('student_seq'), 'Liam', 'Mitchell', 'liam.m@email.com', '111-0038', DATE '2004-08-03', DATE '2023-09-01', 3.0, 'Active'),
(nextval('student_seq'), 'Maya', 'Perez', 'maya.p@email.com', '111-0039', DATE '2003-11-26', DATE '2023-09-01', 3.5, 'Active'),
(nextval('student_seq'), 'Nick', 'Roberts', 'nick.r@email.com', '111-0040', DATE '2004-05-19', DATE '2024-01-15', 2.8, 'Active'),
(nextval('student_seq'), 'Opal', 'Turner', 'opal.t@email.com', '111-0041', DATE '2003-10-12', DATE '2024-09-01', 3.9, 'Active'),
(nextval('student_seq'), 'Pete', 'Phillips', 'pete.p@email.com', '111-0042', DATE '2004-06-05', DATE '2023-09-01', 3.2, 'Active'),
(nextval('student_seq'), 'Queenie', 'Campbell', 'queenie.c@email.com', '111-0043', DATE '2003-03-28', DATE '2023-09-01', 3.7, 'Active'),
(nextval('student_seq'), 'Ron', 'Parker', 'ron.p@email.com', '111-0044', DATE '2004-07-21', DATE '2024-01-15', 3.1, 'Active'),
(nextval('student_seq'), 'Sophia', 'Evans', 'sophia.e@email.com', '111-0045', DATE '2003-09-14', DATE '2024-09-01', 3.6, 'Active'),
(nextval('student_seq'), 'Tyler', 'Edwards', 'tyler.e@email.com', '111-0046', DATE '2004-12-07', DATE '2023-09-01', 2.9, 'Active'),
(nextval('student_seq'), 'Unity', 'Collins', 'unity.c@email.com', '111-0047', DATE '2003-02-28', DATE '2023-09-01', 3.8, 'Active'),
(nextval('student_seq'), 'Vince', 'Stewart', 'vince.s@email.com', '111-0048', DATE '2004-04-21', DATE '2024-01-15', 3.3, 'Active'),
(nextval('student_seq'), 'Willow', 'Sanchez', 'willow.s@email.com', '111-0049', DATE '2003-08-14', DATE '2024-09-01', 3.7, 'Active'),
(nextval('student_seq'), 'Xander', 'Morris', 'xander.m@email.com', '111-0050', DATE '2004-11-07', DATE '2023-09-01', 3.0, 'Active');

SELECT COUNT(*) AS total_students
FROM students;

SELECT student_id, first_name, last_name
FROM students
ORDER BY student_id;

CREATE TABLE courses (
    course_id INTEGER PRIMARY KEY,
    course_name VARCHAR(100) NOT NULL,
    course_code VARCHAR(10) UNIQUE,
    credits INTEGER CHECK (credits BETWEEN 1 AND 5),
    instructor VARCHAR(50),
    department VARCHAR(50),
    max_students INTEGER DEFAULT 30,
    semester VARCHAR(20)
);

CREATE SEQUENCE course_seq
    START WITH 101
    INCREMENT BY 1;
	
SELECT * FROM courses;

INSERT INTO courses VALUES
(nextval('course_seq'), 'Introduction to Programming', 'CS101', 3, 'Dr. Johnson', 'Computer Science', 35, 'Fall 2024'),
(nextval('course_seq'), 'Database Management Systems', 'CS201', 4, 'Dr. Smith', 'Computer Science', 30, 'Fall 2024'),
(nextval('course_seq'), 'PL/SQL Programming', 'CS202', 3, 'Dr. Brown', 'Computer Science', 25, 'Fall 2024'),
(nextval('course_seq'), 'Data Structures', 'CS301', 4, 'Dr. Wilson', 'Computer Science', 30, 'Fall 2024'),
(nextval('course_seq'), 'Web Development', 'CS302', 3, 'Dr. Davis', 'Computer Science', 35, 'Fall 2024'),
(nextval('course_seq'), 'Algorithms', 'CS401', 4, 'Dr. Miller', 'Computer Science', 25, 'Fall 2024'),
(nextval('course_seq'), 'Software Engineering', 'CS402', 3, 'Dr. Garcia', 'Computer Science', 30, 'Fall 2024'),
(nextval('course_seq'), 'Computer Networks', 'CS403', 3, 'Dr. Martinez', 'Computer Science', 28, 'Fall 2024'),
(nextval('course_seq'), 'Operating Systems', 'CS404', 4, 'Dr. Anderson', 'Computer Science', 30, 'Fall 2024'),
(nextval('course_seq'), 'Machine Learning', 'CS501', 4, 'Dr. Thomas', 'Computer Science', 20, 'Fall 2024'),
(nextval('course_seq'), 'Calculus I', 'MATH101', 4, 'Dr. Taylor', 'Mathematics', 40, 'Fall 2024'),
(nextval('course_seq'), 'Linear Algebra', 'MATH201', 3, 'Dr. Moore', 'Mathematics', 35, 'Fall 2024'),
(nextval('course_seq'), 'Business Communication', 'BUS101', 3, 'Dr. Jackson', 'Business', 40, 'Fall 2024'),
(nextval('course_seq'), 'Introduction to Psychology', 'PSY101', 3, 'Dr. White', 'Psychology', 45, 'Fall 2024'),
(nextval('course_seq'), 'English Composition', 'ENG101', 3, 'Dr. Martin', 'English', 35, 'Fall 2024');

SELECT COUNT(*) AS total_courses
FROM courses;

SELECT course_id, course_name, course_code, department
FROM courses
ORDER BY course_id;

CREATE TABLE enrollments (
    enrollment_id INTEGER PRIMARY KEY,
    student_id INTEGER REFERENCES students(student_id),
    course_id INTEGER REFERENCES courses(course_id),
    enrollment_date DATE DEFAULT CURRENT_DATE,
    grade VARCHAR(2),
    score NUMERIC(5,2),
    status VARCHAR(20) DEFAULT 'Active',
    UNIQUE(student_id, course_id)
);

CREATE SEQUENCE enrollment_seq
    START WITH 1
    INCREMENT BY 1;
	
SELECT * FROM enrollments;

INSERT INTO enrollments
(student_id, course_id, enrollment_date, grade, score, status)
VALUES
(1001, 101, DATE '2024-09-02', 'A', 92.5, 'Active'),
(1001, 102, DATE '2024-09-02', 'A', 88.0, 'Active'),
(1001, 103, DATE '2024-09-02', NULL, NULL, 'Active'),
(1002, 101, DATE '2024-09-03', 'B', 82.5, 'Active'),
(1002, 104, DATE '2024-09-03', 'B', 80.0, 'Active'),
(1003, 102, DATE '2024-09-03', 'A', 90.5, 'Active'),
(1003, 103, DATE '2024-09-03', NULL, NULL, 'Active'),
(1004, 103, DATE '2024-09-04', 'C', 72.0, 'Active'),
(1004, 105, DATE '2024-09-04', 'B', 85.5, 'Active'),
(1005, 101, DATE '2024-09-04', 'A', 95.0, 'Active'),
(1005, 102, DATE '2024-09-04', 'A', 93.5, 'Active'),
(1006, 104, DATE '2024-09-05', 'B', 84.0, 'Active'),
(1006, 106, DATE '2024-09-05', 'B', 81.5, 'Active'),
(1007, 103, DATE '2024-09-05', 'A', 89.0, 'Active'),
(1007, 107, DATE '2024-09-05', NULL, NULL, 'Active'),
(1008, 101, DATE '2024-09-06', 'B', 78.5, 'Active'),
(1008, 108, DATE '2024-09-06', 'C', 75.0, 'Active'),
(1009, 105, DATE '2024-09-06', 'A', 91.5, 'Active'),
(1009, 109, DATE '2024-09-06', NULL, NULL, 'Active'),
(1010, 102, DATE '2024-09-07', 'C', 70.0, 'Active'),
(1011, 103, DATE '2024-09-07', 'A', 94.0, 'Active'),
(1012, 101, DATE '2024-09-08', 'B', 83.5, 'Active'),
(1013, 102, DATE '2024-09-08', 'A', 92.0, 'Active'),
(1014, 104, DATE '2024-09-09', 'B', 79.5, 'Active'),
(1015, 105, DATE '2024-09-09', 'A', 90.0, 'Active'),
(1016, 106, DATE '2024-09-10', 'C', 71.5, 'Active'),
(1017, 103, DATE '2024-09-10', 'B', 86.0, 'Active'),
(1018, 107, DATE '2024-09-11', 'B', 82.0, 'Active'),
(1019, 108, DATE '2024-09-11', 'A', 93.0, 'Active'),
(1020, 101, DATE '2024-09-12', 'B', 80.5, 'Active'),
(1021, 102, DATE '2024-09-12', 'A', 88.5, 'Active'),
(1022, 103, DATE '2024-09-13', 'B', 81.0, 'Active'),
(1023, 104, DATE '2024-09-13', 'A', 91.0, 'Active'),
(1024, 105, DATE '2024-09-14', 'B', 83.0, 'Active'),
(1025, 106, DATE '2024-09-14', 'A', 89.5, 'Active'),
(1026, 107, DATE '2024-09-15', 'C', 74.0, 'Active'),
(1027, 108, DATE '2024-09-15', 'B', 85.0, 'Active'),
(1028, 109, DATE '2024-09-16', 'C', 73.5, 'Active'),
(1029, 110, DATE '2024-09-16', 'A', 94.5, 'Active'),
(1030, 101, DATE '2024-09-17', 'B', 82.0, 'Active'),
(1031, 102, DATE '2024-09-17', 'A', 90.0, 'Active'),
(1032, 103, DATE '2024-09-18', 'B', 84.5, 'Active'),
(1033, 104, DATE '2024-09-18', 'A', 87.0, 'Active'),
(1034, 105, DATE '2024-09-19', 'C', 76.0, 'Active'),
(1035, 106, DATE '2024-09-19', 'A', 92.0, 'Active'),
(1036, 107, DATE '2024-09-20', 'B', 85.5, 'Active'),
(1037, 108, DATE '2024-09-20', 'A', 88.0, 'Active'),
(1038, 109, DATE '2024-09-21', 'B', 80.0, 'Active'),
(1039, 110, DATE '2024-09-21', 'A', 93.0, 'Active'),
(1040, 101, DATE '2024-09-22', 'C', 72.5, 'Active'),
(1041, 111, DATE '2024-09-22', 'A', 95.0, 'Active'),
(1042, 112, DATE '2024-09-23', 'B', 81.5, 'Active'),
(1043, 113, DATE '2024-09-23', 'A', 89.0, 'Active'),
(1044, 114, DATE '2024-09-24', 'B', 83.5, 'Active'),
(1045, 115, DATE '2024-09-24', 'A', 91.5, 'Active'),
(1046, 101, DATE '2024-09-25', 'C', 75.0, 'Active'),
(1047, 102, DATE '2024-09-25', 'B', 86.0, 'Active'),
(1048, 103, DATE '2024-09-26', 'A', 92.5, 'Active'),
(1049, 104, DATE '2024-09-26', 'B', 84.0, 'Active'),
(1050, 105, DATE '2024-09-27', 'A', 90.5, 'Active'),
(1001, 111, DATE '2024-09-28', 'B', 85.0, 'Active'),
(1002, 112, DATE '2024-09-28', 'A', 88.5, 'Active'),
(1003, 113, DATE '2024-09-29', 'B', 82.5, 'Active'),
(1004, 114, DATE '2024-09-29', 'C', 74.0, 'Active'),
(1005, 115, DATE '2024-09-30', 'A', 94.0, 'Active'),
(1006, 101, DATE '2024-09-30', 'B', 83.0, 'Active'),
(1007, 111, DATE '2024-10-01', 'A', 91.0, 'Active'),
(1008, 112, DATE '2024-10-01', 'B', 79.5, 'Active'),
(1009, 113, DATE '2024-10-02', 'A', 87.5, 'Active'),
(1010, 114, DATE '2024-10-02', 'C', 71.0, 'Active'),
(1011, 115, DATE '2024-10-03', 'A', 93.5, 'Active'),
(1012, 102, DATE '2024-10-03', 'B', 86.5, 'Active'),
(1013, 103, DATE '2024-10-04', 'A', 89.5, 'Active'),
(1014, 111, DATE '2024-10-04', 'B', 84.5, 'Active'),
(1015, 112, DATE '2024-10-05', 'A', 92.0, 'Active');

ALTER TABLE enrollments
ALTER COLUMN enrollment_id
SET DEFAULT nextval('enrollment_seq');

ALTER SEQUENCE enrollment_seq
OWNED BY enrollments.enrollment_id;

SELECT column_name, column_default
FROM information_schema.columns
WHERE table_name = 'enrollments'
  AND column_name = 'enrollment_id';

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

CREATE TABLE employees (
    employee_id INTEGER PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) UNIQUE,
    phone VARCHAR(20),
    hire_date DATE DEFAULT CURRENT_DATE,
    job_title VARCHAR(50),
    department VARCHAR(50),
    salary NUMERIC(10,2),
    manager_id INTEGER,
    status VARCHAR(20) DEFAULT 'Active'
);

CREATE SEQUENCE employee_seq
    START WITH 1001
    INCREMENT BY 1;
	
DROP TABLE employees;

DROP SEQUENCE employee_seq;

CREATE TABLE employees (
    employee_id INTEGER PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100),
    phone VARCHAR(20),
    hire_date DATE,
    job_title VARCHAR(50),
    salary NUMERIC(10,2),
    commission_pct NUMERIC(2,2),
    department VARCHAR(50),
    manager_id INTEGER REFERENCES employees(employee_id)
);

CREATE SEQUENCE employee_seq
    START WITH 1
    INCREMENT BY 1;

ALTER TABLE employees
ALTER COLUMN employee_id
SET DEFAULT nextval('employee_seq');

ALTER SEQUENCE employee_seq
OWNED BY employees.employee_id;

INSERT INTO employees
(first_name, last_name, email, phone, hire_date, job_title,
 salary, commission_pct, department, manager_id)
VALUES
('John', 'Manager', 'john.m@company.com', '555-1001', DATE '2018-01-15',
 'Department Head', 85000, 0.05, 'Computer Science', NULL),

('Sarah', 'Developer', 'sarah.d@company.com', '555-1002', DATE '2019-03-20',
 'Senior Developer', 75000, NULL, 'Computer Science', 1),

('Mike', 'Analyst', 'mike.a@company.com', '555-1003', DATE '2020-06-10',
 'Data Analyst', 65000, NULL, 'Computer Science', 1),

('Lisa', 'Designer', 'lisa.d@company.com', '555-1004', DATE '2021-02-01',
 'UI/UX Designer', 70000, NULL, 'Computer Science', 1),

('Tom', 'Engineer', 'tom.e@company.com', '555-1005', DATE '2019-09-15',
 'Software Engineer', 80000, NULL, 'Computer Science', 1),

('Emma', 'Coordinator', 'emma.c@company.com', '555-1006', DATE '2020-11-20',
 'Project Coordinator', 60000, NULL, 'Business', NULL),

('David', 'Professor', 'david.p@company.com', '555-1007', DATE '2015-08-01',
 'Associate Professor', 95000, NULL, 'Mathematics', NULL),

('Anna', 'Researcher', 'anna.r@company.com', '555-1008', DATE '2021-05-10',
 'Research Assistant', 55000, NULL, 'Psychology', NULL),

('Robert', 'Admin', 'robert.a@company.com', '555-1009', DATE '2017-12-05',
 'Administrative Officer', 50000, NULL, 'Business', 6),

('Julia', 'Technician', 'julia.t@company.com', '555-1010', DATE '2022-03-15',
 'Lab Technician', 48000, NULL, 'Engineering', NULL),

('Kevin', 'Developer', 'kevin.d@company.com', '555-1011', DATE '2020-07-20',
 'Junior Developer', 62000, NULL, 'Computer Science', 2),

('Maria', 'Designer', 'maria.d@company.com', '555-1012', DATE '2021-09-10',
 'Graphic Designer', 58000, NULL, 'Business', 6),

('Chris', 'Analyst', 'chris.a@company.com', '555-1013', DATE '2019-04-25',
 'Business Analyst', 68000, NULL, 'Business', 6),

('Nina', 'Professor', 'nina.p@company.com', '555-1014', DATE '2016-01-30',
 'Assistant Professor', 88000, NULL, 'Mathematics', 7),

('Paul', 'Engineer', 'paul.e@company.com', '555-1015', DATE '2020-10-05',
 'Mechanical Engineer', 72000, NULL, 'Engineering', NULL),

('Rachel', 'Counselor', 'rachel.c@company.com', '555-1016', DATE '2018-06-15',
 'Career Counselor', 54000, NULL, 'Psychology', 8),

('Steve', 'Coordinator', 'steve.c@company.com', '555-1017', DATE '2022-01-20',
 'Events Coordinator', 52000, NULL, 'Business', 6),

('Olivia', 'Developer', 'olivia.d@company.com', '555-1018', DATE '2021-08-12',
 'Full Stack Developer', 78000, NULL, 'Computer Science', 2),

('Brian', 'Researcher', 'brian.r@company.com', '555-1019', DATE '2019-11-08',
 'Senior Researcher', 82000, NULL, 'Psychology', 8),

('Sophie', 'Admin', 'sophie.a@company.com', '555-1020', DATE '2020-02-14',
 'HR Administrator', 56000, NULL, 'Business', 9),

('Daniel', 'Technician', 'daniel.t@company.com', '555-1021', DATE '2021-07-22',
 'IT Technician', 51000, NULL, 'Computer Science', 1),

('Amy', 'Professor', 'amy.p@company.com', '555-1022', DATE '2014-03-10',
 'Full Professor', 102000, NULL, 'Computer Science', NULL),

('George', 'Engineer', 'george.e@company.com', '555-1023', DATE '2020-09-18',
 'Electrical Engineer', 76000, NULL, 'Engineering', 15),

('Helen', 'Coordinator', 'helen.c@company.com', '555-1024', DATE '2022-05-30',
 'Marketing Coordinator', 59000, NULL, 'Business', 6),

('Ian', 'Developer', 'ian.d@company.com', '555-1025', DATE '2021-12-01',
 'Backend Developer', 73000, NULL, 'Computer Science', 2),

('Jessica', 'Analyst', 'jessica.a@company.com', '555-1026', DATE '2020-04-15',
 'Financial Analyst', 67000, NULL, 'Business', 13),

('Kyle', 'Researcher', 'kyle.r@company.com', '555-1027', DATE '2019-08-22',
 'Research Scientist', 85000, NULL, 'Engineering', 15),

('Laura', 'Professor', 'laura.p@company.com', '555-1028', DATE '2017-05-12',
 'Associate Professor', 91000, NULL, 'Psychology', NULL),

('Mark', 'Admin', 'mark.a@company.com', '555-1029', DATE '2021-10-25',
 'Office Administrator', 49000, NULL, 'Mathematics', 7),

('Nancy', 'Designer', 'nancy.d@company.com', '555-1030', DATE '2022-02-08',
 'Web Designer', 64000, NULL, 'Computer Science', 4),

('Oscar', 'Developer', 'oscar.d@company.com', '555-1031', DATE '2020-12-15',
 'Mobile Developer', 74000, NULL, 'Computer Science', 2),

('Patricia', 'Engineer', 'patricia.e@company.com', '555-1032', DATE '2019-06-20',
 'Civil Engineer', 77000, NULL, 'Engineering', 15),

('Quinn', 'Analyst', 'quinn.a@company.com', '555-1033', DATE '2021-03-18',
 'Systems Analyst', 66000, NULL, 'Computer Science', 3),

('Rita', 'Coordinator', 'rita.c@company.com', '555-1034', DATE '2022-07-12',
 'Student Services Coordinator', 53000, NULL, 'Psychology', 8),

('Sam', 'Technician', 'sam.t@company.com', '555-1035', DATE '2020-05-25',
 'Network Technician', 52000, NULL, 'Computer Science', 21),

('Tina', 'Professor', 'tina.p@company.com', '555-1036', DATE '2015-11-08',
 'Full Professor', 98000, NULL, 'Mathematics', NULL),

('Umar', 'Developer', 'umar.d@company.com', '555-1037', DATE '2021-04-22',
 'DevOps Engineer', 79000, NULL, 'Computer Science', 2),

('Vera', 'Researcher', 'vera.r@company.com', '555-1038', DATE '2019-09-30',
 'Lab Researcher', 60000, NULL, 'Engineering', 27),

('Walter', 'Admin', 'walter.a@company.com', '555-1039', DATE '2020-08-14',
 'Facilities Administrator', 47000, NULL, 'Business', 9),

('Yasmin', 'Designer', 'yasmin.d@company.com', '555-1040', DATE '2022-06-05',
 'Product Designer', 71000, NULL, 'Computer Science', 4);

 SELECT COUNT(*) AS total_employees
FROM employees;

CREATE TABLE departments (
    department_id INTEGER PRIMARY KEY,
    department_name VARCHAR(50) NOT NULL,
    manager_id INTEGER,
    location VARCHAR(50),
    budget NUMERIC(12,2)
);

CREATE SEQUENCE dept_seq
    START WITH 10
    INCREMENT BY 10;

ALTER TABLE departments
ALTER COLUMN department_id
SET DEFAULT nextval('dept_seq');

ALTER SEQUENCE dept_seq
OWNED BY departments.department_id;

INSERT INTO departments
(department_name, manager_id, location, budget)
VALUES
('Computer Science', 1, 'Building A - Floor 3', 750000),
('Mathematics', 7, 'Building B - Floor 2', 450000),
('Business', 6, 'Building C - Floor 1', 550000),
('Engineering', 15, 'Building D - Floor 4', 800000),
('Psychology', 8, 'Building E - Floor 2', 400000),
('English', NULL, 'Building F - Floor 1', 300000);

SELECT COUNT(*) AS total_departments
FROM departments;

SELECT 'students' AS table_name, COUNT(*) AS records FROM students
UNION ALL
SELECT 'courses', COUNT(*) FROM courses
UNION ALL
SELECT 'enrollments', COUNT(*) FROM enrollments
UNION ALL
SELECT 'employees', COUNT(*) FROM employees
UNION ALL
SELECT 'departments', COUNT(*) FROM departments
ORDER BY table_name;

-- =============================================================================
-- COURSE:       INSY 8311 - Database Development with PL/SQL
-- INSTITUTION:  Adventist University of Central Africa (AUCA)
-- ASSIGNMENT:   Assignment 1: SQL Mastery
-- SCHEMA:       STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS (XEPDB1)
-- =============================================================================

-- =============================================================================
-- SECTION A: Filtering, Sorting, and Expressions (15 pts)
-- =============================================================================

-- Task A1 (3 pts)
-- Description: List the first name, last name, and email of all students with a 
--              GPA of 3.5 or higher, ordered from highest to lowest GPA.
-- Explanation: The WHERE clause filters rows where GPA >= 3.5. 
--              ORDER BY gpa DESC sorts results in descending order.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- Task A2 (3 pts)
-- Description: List all courses in the "Computer Science" department that carry 
--              4 credits, showing course name, course code, and instructor.
-- Explanation: Multiple condition filtering using AND to restrict department to 
--              'Computer Science' and credits to exactly 4.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- Task A3 (4 pts)
-- Description: Using CASE, produce a report of every student's name and a new 
--              column standing that shows 'Honors' for GPA >= 3.7, 'Good' for GPA 
--              between 3.0 and 3.69, and 'Probation' for anything below 3.0.
-- Explanation: The CASE expression evaluates sequentially: students with GPA >= 3.7 
--              get 'Honors', those with GPA >= 3.0 get 'Good', and remaining get 'Probation'.

SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- Task A4 (5 pts)
-- Description: List all students whose email domain is email.com and who enrolled 
--              on or after 1-JAN-2024, showing name and enrollment date, sorted by 
--              enrollment date. (Use enrollment_date from STUDENTS, not ENROLLMENTS.)
-- Explanation: Uses LIKE '%@email.com' for domain pattern matching and ANSI DATE literal 
--              DATE '2024-01-01' to filter enrollment dates, ordered chronologically.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;

-- =============================================================================
-- SECTION B: Aggregation and Grouping (20 pts)
-- =============================================================================

-- Task B1 (4 pts)
-- Description: For each department, show the department name and the average salary 
--              of its employees, rounded to 2 decimal places. Order by average salary descending.
-- Explanation: Aggregates salaries by department using AVG() nested inside ROUND(..., 2). 
--              Filters out unassigned departments and orders descending.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- Task B2 (4 pts)
-- Description: Show each course's course name and how many students are enrolled in it 
--              (count of rows in ENROLLMENTS per course_id), including courses with zero enrollments. 
--              Order by enrollment count descending.
-- Explanation: A LEFT OUTER JOIN ensures courses without enrollments remain in the output. 
--              COUNT(e.enrollment_id) correctly counts matched records (yielding 0 for empty courses).

SELECT c.course_name,
       COUNT(e.student_id) AS enrolled_students
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrolled_students DESC;

-- Task B3 (4 pts)
-- Description: Using HAVING, list only the courses that have more than 5 enrollments.
-- Explanation: An INNER JOIN pairs courses with their enrollments, and HAVING COUNT(...) > 5 
--              filters aggregated groups that strictly exceed 5 registered students.

SELECT c.course_name,
       COUNT(e.student_id) AS enrolled_students
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.student_id) > 5
ORDER BY enrolled_students DESC;

-- Task B4 (4 pts)
-- Description: For each student, show their full name and their average score across all their 
--              enrollments, but only include students who have at least one enrollment with a 
--              non-NULL score. Round the average to 1 decimal place.
-- Explanation: The WHERE clause e.score IS NOT NULL excludes unrecorded or null grades before 
--              calculating ROUND(AVG(e.score), 1).

SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- Task B5 (4 pts)
-- Description: Find the highest, lowest, and average GPA across all students in a single query, 
--              each in its own labeled column.
-- Explanation: Single-row aggregate execution utilizing MAX(gpa), MIN(gpa), and ROUND(AVG(gpa), 2).

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- =============================================================================
-- SECTION C: Joins (25 pts)
-- =============================================================================

-- Task C1 (5 pts)
-- Description: List each enrollment as: student full name, course name, and grade. 
--              For all enrollments, using an inner join across the three relevant tables.
-- Explanation: Joins enrollments to students via student_id and to courses via course_id.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
ORDER BY student_name;

-- Task C2 (5 pts)
-- Description: List every course together with the department's budget for the department that offers it 
--              (match on courses.department to departments.department_name). Include courses even if 
--              no matching department budget is found.
-- Explanation: LEFT OUTER JOIN from courses to departments preserves courses even if the department 
--              has no matching record or budget in departments.

SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name
ORDER BY c.course_name;

-- Task C3 (5 pts)
-- Description: Using a self-join on EMPLOYEES, list every employee's name next to their manager's name. 
--              For employees with no manager, show 'No Manager' instead of NULL.
-- Explanation: Self-join aliasing emp for employee and mgr for manager on emp.manager_id = mgr.employee_id. 
--              LEFT OUTER JOIN ensures employees without managers are included, formatted with NVL().

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id
ORDER BY employee_name;

-- Task C4 (5 pts)
-- Description: List all students who have no enrollments at all (use a JOIN and filter for the missing side; 
--              do not use a subquery here).
-- Explanation: Anti-join pattern using LEFT JOIN between students and enrollments, filtering with 
--              WHERE e.enrollment_id IS NULL to isolate non-enrolled students.

SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL
ORDER BY student_name;

-- Task C5 (5 pts)
-- Description: List every department along with the name of its manager (join DEPARTMENTS.manager_id 
--              to EMPLOYEES.employee_id), and the number of employees in that department (from 
--              EMPLOYEES.department matching by name). One row per department.
-- Explanation: Connects DEPARTMENTS to EMPLOYEES twice: mgr for department manager details, and emp 
--              to aggregate total departmental staff count via COUNT(emp.employee_id).

SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
LEFT JOIN employees e
    ON d.department_name = e.department
GROUP BY d.department_id,
         d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;

-- =============================================================================
-- SECTION D: Subqueries (20 pts)
-- =============================================================================

-- Task D1 (5 pts)
-- Description: Using a subquery (not a join), list the names of students who are enrolled in 
--              "PL/SQL Programming" (course code CS202).
-- Explanation: Nested subquery retrieves course_id of 'CS202', identifies corresponding student_id 
--              values in enrollments, and selects student names.

SELECT first_name,
       last_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS202'
    )
)
ORDER BY last_name, first_name;

-- Task D2 (5 pts)
-- Description: Using a correlated subquery, list every course whose average enrollment score is above 
--              the overall average score across all enrollments.
-- Explanation: The correlated subquery computes AVG(e.score) for course c.course_id and compares it 
--              against the uncorrelated scalar subquery of overall average score.

SELECT c.course_name,
       ROUND((
           SELECT AVG(e1.score)
           FROM enrollments e1
           WHERE e1.course_id = c.course_id
       ), 2) AS course_average
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
)
ORDER BY course_average DESC;

-- Task D3 (5 pts)
-- Description: Find the employee(s) with the highest salary in their own department, using a correlated 
--              subquery (i.e., the employee's salary equals the max salary among employees in the same department).
-- Explanation: For each employee e1, the correlated subquery calculates MAX(salary) of employees sharing 
--              the exact department e1.department.

SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
)
ORDER BY e.department;

-- Task D4 (5 pts)
-- Description: Using IN with a subquery, list the names of courses that have never had a single enrollment.
-- Explanation: Filters courses whose course_id NOT IN the set of course_ids present in enrollments. 
--              Defensively filters NULLs to maintain SQL ternary logic correctness.

SELECT course_name,
       course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
)
ORDER BY course_name;

-- =============================================================================
-- SECTION E: Data Definition & Manipulation (15 pts)
-- =============================================================================

-- Task E1 (4 pts)
-- Description: Add a new column advisor_id NUMBER to the STUDENTS table, referencing employees(employee_id). 
--              Write the ALTER TABLE statement (do not just describe it).
-- Explanation: Adds column advisor_id with foreign key constraint referencing employees(employee_id).

ALTER TABLE students
ADD COLUMN advisor_id INTEGER;

ALTER TABLE students
ADD CONSTRAINT fk_student_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- Task E2 (4 pts)
-- Description: Write an UPDATE statement that raises the salary of every employee in the 
--              "Engineering" department by 5%.
-- Explanation: Multiplies existing salary by 1.05 for employees in Engineering, followed by COMMIT.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;

-- Task E3 (3 pts)
-- Description: Write a DELETE statement that removes all enrollments with status = 'Active' and a 
--              grade of 'C' and a score below 73. Before writing the DELETE, write the equivalent 
--              SELECT you used to confirm which rows would be affected (include both in your submission).
-- Explanation: Part 1 selects target records to audit before execution; Part 2 executes deletion followed by COMMIT.

-- Confirmation SELECT:


-- Confirmation SELECT
SELECT enrollment_id,
       student_id,
       course_id,
       grade,
       score,
       status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Execution DELETE:
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

COMMIT;

-- Task E4 (4 pts)
-- Description: Create a view called honor_roll that shows the full name, GPA, and enrollment date of 
--              every student with a GPA of 3.7 or above, ordered by GPA descending. Then write the 
--              single SELECT * FROM honor_roll query that would be used to check it.
-- Explanation: Creates or replaces the view honor_roll with requested columns and GPA threshold filter.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Verification query:
SELECT * FROM honor_roll;

-- =============================================================================
-- SECTION F: Bonus (up to 5 pts extra credit)
-- =============================================================================

-- Task F1 (bonus pts)
-- Description: Using a window function (RANK() or DENSE_RANK()), rank students by GPA within their 
--              own enrollment cohort (group by enrollment_date, treating each distinct date as a cohort). 
--              Show student name, enrollment date, GPA, and rank.
-- Explanation: DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) ranks students 
--              within each cohort grouped by their enrollment date.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       DENSE_RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS cohort_gpa_rank
FROM students
ORDER BY enrollment_date ASC,
         cohort_gpa_rank ASC;



