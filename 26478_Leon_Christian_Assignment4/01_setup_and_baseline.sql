-- ============================================================================
-- PHASE 0: Setup and SQL Baseline
-- Student: Leon Christian | ID: 26478
-- Assignment 4: The AUCA Registrar Module
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- TASK 0.1: Create Log Table and Sequence
-- Creates the audit trail table and sequence required by Rule R8.
-- The CHECK constraint ensures only valid actions are logged.
-- ===========================================
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action 
        CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- Verify creation
SELECT COUNT(*) AS log_table_exists FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
SELECT COUNT(*) AS seq_exists FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

-- ===========================================
-- TASK 0.2(a): Capacity Overview
-- Shows every course with its active enrollment count, seats left, and fill rate.
-- Uses LEFT JOIN to include courses with zero enrollments.
-- Ordered by fill rate descending as required.
-- ===========================================
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    (c.max_students - COUNT(e.enrollment_id)) AS seats_left,
    ROUND((COUNT(e.enrollment_id) / c.max_students) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id AND e.status = 'Active'
GROUP BY c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- ===========================================
-- TASK 0.2(b): GPA Check
-- Identifies students whose stored GPA differs by more than 0.5 from 
-- the actual calculated GPA based on Rule R7 (avg_score / 25, capped at 4.0).
-- Only includes students who have at least one graded enrollment.
-- ===========================================
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa,
    ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)) AS difference
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)) > 0.5
ORDER BY difference DESC;

-- ===========================================
-- TASK 0.2(c): Waiting for Grades
-- Lists students who have at least one enrollment without a score.
-- Uses EXISTS subquery as required (no JOINs).
-- Shows the count of ungraded courses per student via a correlated subquery.
-- ===========================================
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    (SELECT COUNT(*) 
     FROM enrollments e2 
     WHERE e2.student_id = s.student_id AND e2.score IS NULL) AS ungraded_count
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
)
ORDER BY ungraded_count DESC, s.last_name;
