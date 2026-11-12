-- ========================================================
-- SCRIPT : 01_setup_and_baseline.sql
-- PURPOSE: Setup registrar_log table, sequence, and baseline queries
-- AUTHOR : [Shema Cedric] [ID: 29545]
-- ========================================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- Drop table and sequence if re-running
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

-- Create REGISTRAR_LOG table
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE
);

-- Create sequence for log_id
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

PROMPT === 1. Capacity Overview ===
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    NVL(e_active.active_count, 0) AS active_enrollments,
    (c.max_students - NVL(e_active.active_count, 0)) AS seats_left,
    ROUND((NVL(e_active.active_count, 0) * 100.0) / c.max_students, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
    FROM enrollments
    WHERE status = 'Active'
    GROUP BY course_id
) e_active ON c.course_id = e_active.course_id
ORDER BY fill_rate_pct DESC;

PROMPT === 2. GPA Check (Stored vs Calculated Rule R7) ===
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    s.gpa AS stored_gpa,
    ROUND(AVG(e.score) / 25, 2) AS calculated_gpa
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - ROUND(AVG(e.score) / 25, 2)) > 0.5;

PROMPT === 3. Waiting for Grades ===
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    (
        SELECT COUNT(*) 
        FROM enrollments e 
        WHERE e.student_id = s.student_id 
          AND e.status = 'Active' 
          AND e.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e
    WHERE e.student_id = s.student_id 
      AND e.status = 'Active' 
      AND e.score IS NULL
);