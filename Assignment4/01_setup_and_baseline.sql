-- =========================================================================
-- AUCA Registrar Module - Phase 0 & Setup Script (01_setup_and_baseline.sql)
-- Student ID: 29762 (Isano Manyovu Prince Julien)
-- =========================================================================

-- Clean up existing objects if re-running script
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE enrollments CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE courses CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE students CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- 1. Create Registrar Log Table & Sequence (Phase 0.1)
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL 
                CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq 
    START WITH 1 
    INCREMENT BY 1 
    NOCACHE;

-- 2. Create Core Domain Tables
CREATE TABLE students (
    student_id  NUMBER PRIMARY KEY,
    first_name  VARCHAR2(50) NOT NULL,
    last_name   VARCHAR2(50) NOT NULL,
    department  VARCHAR2(100) NOT NULL,
    gpa         NUMBER(3,2) CHECK (gpa BETWEEN 0.00 AND 4.00),
    status      VARCHAR2(20) DEFAULT 'ACTIVE' CHECK (UPPER(status) IN ('ACTIVE', 'INACTIVE', 'GRADUATED', 'SUSPENDED'))
);

CREATE TABLE courses (
    course_id     NUMBER PRIMARY KEY,
    course_code   VARCHAR2(20) UNIQUE NOT NULL,
    course_name   VARCHAR2(100) NOT NULL,
    department    VARCHAR2(100) NOT NULL,
    credits       NUMBER(2) CHECK (credits > 0),
    max_students  NUMBER(3) CHECK (max_students > 0)
);

CREATE TABLE enrollments (
    enrollment_id NUMBER PRIMARY KEY,
    student_id    NUMBER NOT NULL REFERENCES students(student_id),
    course_id     NUMBER NOT NULL REFERENCES courses(course_id),
    enroll_date   DATE DEFAULT SYSDATE NOT NULL,
    score         NUMBER(5,2) CHECK (score BETWEEN 0 AND 100),
    status        VARCHAR2(20) DEFAULT 'ACTIVE' CHECK (UPPER(status) IN ('ACTIVE', 'COMPLETED', 'DROPPED'))
);

-- 3. Insert Baseline Seed Data
INSERT INTO students (student_id, first_name, last_name, department, gpa, status) VALUES (101, 'Alice', 'Uwase', 'Computer Science', 3.60, 'ACTIVE');
INSERT INTO students (student_id, first_name, last_name, department, gpa, status) VALUES (102, 'Eric', 'Mugisha', 'Information Systems', 2.85, 'ACTIVE');
INSERT INTO students (student_id, first_name, last_name, department, gpa, status) VALUES (103, 'Diane', 'Kamanzi', 'Computer Science', 3.90, 'ACTIVE');
INSERT INTO students (student_id, first_name, last_name, department, gpa, status) VALUES (104, 'Cedric', 'Nsengiyumva', 'Networking', 2.10, 'INACTIVE');
INSERT INTO students (student_id, first_name, last_name, department, gpa, status) VALUES (105, 'Claire', 'Ineza', 'Information Systems', 3.40, 'ACTIVE');

INSERT INTO courses (course_id, course_code, course_name, department, credits, max_students) VALUES (501, 'INSY8311', 'Database Development PL/SQL', 'Information Systems', 4, 30);
INSERT INTO courses (course_id, course_code, course_name, department, credits, max_students) VALUES (502, 'COMP3101', 'Data Structures & Algorithms', 'Computer Science', 4, 25);
INSERT INTO courses (course_id, course_code, course_name, department, credits, max_students) VALUES (503, 'NETW2020', 'Computer Networks & IP Subnetting', 'Networking', 3, 2);

INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, score, status) VALUES (1, 101, 501, SYSDATE - 30, 88.50, 'COMPLETED');
INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, score, status) VALUES (2, 102, 501, SYSDATE - 30, 72.00, 'COMPLETED');
INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, score, status) VALUES (3, 103, 502, SYSDATE - 10, NULL, 'ACTIVE');
INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, score, status) VALUES (4, 101, 503, SYSDATE - 5, NULL, 'ACTIVE');
INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, score, status) VALUES (5, 102, 503, SYSDATE - 5, NULL, 'ACTIVE');

COMMIT;

SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    NVL(e.active_count, 0) AS active_enrollments,
    (c.max_students - NVL(e.active_count, 0)) AS seats_left,
    ROUND((NVL(e.active_count, 0) / c.max_students) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
      FROM enrollments
     WHERE UPPER(status) = 'ACTIVE'
     GROUP BY course_id
) e ON c.course_id = e.course_id
ORDER BY fill_rate_pct DESC;


WITH student_calc AS (
    SELECT 
        s.student_id,
        s.first_name,
        s.last_name,
        s.gpa AS stored_gpa,
        LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa
      FROM students s
      JOIN enrollments e ON s.student_id = e.student_id
     WHERE e.score IS NOT NULL
     GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
)
SELECT 
    student_id,
    first_name,
    last_name,
    stored_gpa,
    calculated_gpa,
    ABS(stored_gpa - calculated_gpa) AS gpa_difference
  FROM student_calc
 WHERE ABS(stored_gpa - calculated_gpa) > 0.5;
 
 
 SELECT 
    s.student_id,
    s.first_name,
    s.last_name,
    (
        SELECT COUNT(*) 
          FROM enrollments e 
         WHERE e.student_id = s.student_id 
           AND e.score IS NULL
    ) AS ungraded_count
  FROM students s
 WHERE EXISTS (
    SELECT 1 
      FROM enrollments e 
     WHERE e.student_id = s.student_id 
       AND e.score IS NULL
);


ALTER TABLE courses ADD instructor VARCHAR2(50);