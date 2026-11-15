-- ============================================================================
-- Script : 01_setup_and_baseline.sql
-- Phase  : Phase 0 - Setup and SQL Baseline (10 pts)
-- Purpose: Creates REGISTRAR_LOG table and REGISTRAR_LOG_SEQ sequence, and
--          runs the three SQL baseline queries (Capacity overview, GPA check,
--          and Waiting for grades).
-- Author : [Muhire Daddy]  ID: [29637]
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Clean reset (ensures script re-runs cleanly if objects already exist)
-- ----------------------------------------------------------------------------
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log CASCADE CONSTRAINTS';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- ----------------------------------------------------------------------------
-- 0.1 Create REGISTRAR_LOG table and sequence (4 pts)
-- ----------------------------------------------------------------------------
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_log_action CHECK (
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

CREATE SEQUENCE registrar_log_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

-- ----------------------------------------------------------------------------
-- 0.2 SQL Baseline Queries (6 pts)
-- ----------------------------------------------------------------------------

-- 1. Capacity overview:
-- For every course, show course code, course name, max capacity, number of
-- Active enrollments, seats left, and fill rate in percent (1 decimal place).
-- Courses with no enrollments must appear. Order by fill rate, highest first.
SELECT 
    c.course_code,
    c.course_name,
    c.max_capacity,
    COUNT(e.enrollment_id) AS active_enrollments,
    (c.max_capacity - COUNT(e.enrollment_id)) AS seats_left,
    ROUND((COUNT(e.enrollment_id) / c.max_capacity) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e 
    ON c.course_id = e.course_id 
    AND e.status = 'Active'
GROUP BY 
    c.course_code, 
    c.course_name, 
    c.max_capacity
ORDER BY fill_rate_pct DESC;

-- 2. GPA check:
-- Students whose stored GPA differs by more than 0.5 from the GPA that Rule R7
-- would give them (average of graded scores / 25, rounded to 2 decimal places
-- and never above 4.00), with both values side by side.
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
HAVING ABS(NVL(s.gpa, 0) - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)) > 0.5
ORDER BY s.student_id;

-- 3. Waiting for grades:
-- Students who have at least one enrollment without a score, with the number
-- of ungraded courses. Uses a subquery and EXISTS (no join).
SELECT 
    s.student_id,
    s.first_name,
    s.last_name,
    (SELECT COUNT(*) 
     FROM enrollments e 
     WHERE e.student_id = s.student_id 
       AND e.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e 
    WHERE e.student_id = s.student_id 
      AND e.score IS NULL
)
ORDER BY s.student_id;