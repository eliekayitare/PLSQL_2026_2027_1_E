-- =====================================================================
-- SCRIPT: 01_setup_and_baseline.sql
-- Purpose: Setup REGISTRAR_LOG table, sequence, and Phase 0 baseline queries.
-- Author: IZERE UMWALI CHRISTA  ID: 28285
-- =====================================================================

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

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE registrar_log (
    log_id      NUMBER CONSTRAINT registrar_log_pk PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL 
                CONSTRAINT chk_log_action CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE
);

-- Baseline 1: Capacity overview
SELECT 
    c.course_code, c.course_name, c.max_students,
    NVL(e.active_count, 0) AS active_enrollments,
    c.max_students - NVL(e.active_count, 0) AS seats_left,
    ROUND((NVL(e.active_count, 0) * 100.0) / c.max_students, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
    FROM enrollments WHERE status = 'Active' GROUP BY course_id
) e ON c.course_id = e.course_id
ORDER BY fill_rate_pct DESC;

-- Baseline 2: GPA check (difference > 0.5)
SELECT 
    s.student_id, s.first_name || ' ' || s.last_name AS student_name,
    s.gpa AS stored_gpa,
    ROUND(calc.calc_gpa, 2) AS calculated_gpa
FROM students s
JOIN (
    SELECT student_id, LEAST(4.00, ROUND(AVG(score) / 25, 2)) AS calc_gpa
    FROM enrollments WHERE score IS NOT NULL GROUP BY student_id
) calc ON s.student_id = calc.student_id
WHERE ABS(s.gpa - ROUND(calc.calc_gpa, 2)) > 0.5;

-- Baseline 3: Waiting for grades (using EXISTS)
SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name
FROM students s
WHERE EXISTS (
    SELECT 1 FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL
);