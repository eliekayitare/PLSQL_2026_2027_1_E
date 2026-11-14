--Query: 01_setup_and_baseline.sql
--This Query will: Sets up REGISTRAR_LOG table, sequence, and baseline SQL queries

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE REGISTRAR_LOG CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE REGISTRAR_LOG_SEQ';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
CREATE TABLE REGISTRAR_LOG (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE
);
CREATE SEQUENCE REGISTRAR_LOG_SEQ START WITH 1 INCREMENT BY 1 NOCACHE;
-- 0.2 SQL Baseline Queries (This will Run and save also the outputs)
-- Query 1: Capacity Overview
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    NVL(e.active_count, 0) AS active_enrollments,
    c.max_students - NVL(e.active_count, 0) AS seats_left,
    ROUND((NVL(e.active_count, 0) / c.max_students) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    select course_id, COUNT(*) AS active_count
    FROM enrollments
    WHERE status = 'Active'
    GROUP BY course_id
) e ON c.course_id = e.course_id
ORDER BY fill_rate_pct DESC;
-- Query 2: GPA Check (Discrepancy > 0.5)
WITH calculated_gpas AS (
    SELECT 
        s.student_id,
        s.first_name,
        s.last_name,
        s.gpa AS stored_gpa,
        ROUND(AVG(en.score) / 25, 2) AS calc_gpa
    FROM students s
    JOIN enrollments en ON s.student_id = en.student_id
    WHERE en.score IS NOT NULL
    GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
)
SELECT 
    student_id,
    first_name,
    last_name,
    stored_gpa,
    calc_gpa,
    ABS(stored_gpa - calc_gpa) AS discrepancy
FROM calculated_gpas
WHERE ABS(stored_gpa - calc_gpa) > 0.5
ORDER BY discrepancy DESC;
-- Query 3: This will Waiting for Grades 
SELECT 
    s.student_id,
    s.first_name || ' ' || last_name AS student_name,
    (SELECT COUNT(*) FROM enrollments en WHERE en.student_id = s.student_id AND en.score IS NULL) AS ungraded_count
FROM students s
WHERE EXISTS (
    SELECT 1 FROM enrollments en 
    WHERE en.student_id = s.student_id AND en.score IS NULL
);
