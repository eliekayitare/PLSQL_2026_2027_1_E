--phase 0: Setup and SQL Baseline

-- SCRIPT: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline
--AUTHOR: IRANZI FIDELE | ID: 29604

SET SERVEROUTPUT ON;
SET LINESIZE 200;
-- 0.1 The Log Table and Sequence
-- Create sequence starting at 1

CREATE SEQUENCE registrar_log_seq 
    START WITH 1 
    INCREMENT BY 1;

-- Create the REGISTRAR_LOG table with the specified columns and CHECK constraint
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action CHECK (
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

--===================================================
--0.2: SQL baseline (recap of SQL)

-- Baseline Query 1: Capacity overview for every course ordered by fill rate descending

SELECT c.course_code, c.course_name, c.max_students, 
       NVL(e_active.active_count, 0) AS active_enrollments,
       (c.max_students - NVL(e_active.active_count, 0)) AS seats_left,
       ROUND(NVL(e_active.active_count, 0) * 100.0 / c.max_students, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
    FROM enrollments
    WHERE status = 'Active'
    GROUP BY course_id
) e_active ON c.course_id = e_active.course_id
ORDER BY fill_rate_pct DESC;

-- Baseline Query 2: GPA check for students whose stored GPA differs from rule R7 by more than 0.5

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)
) > 0.5
ORDER BY s.student_id;

-- Baseline Query 3: Students waiting for grades with the number of ungraded courses using EXISTS

SELECT s.student_id, s.first_name, s.last_name, 
       (SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_count
FROM students s
WHERE EXISTS (
    SELECT 1 FROM enrollments e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
);





 
 

 
 
 
 
 
 
 
 
 
