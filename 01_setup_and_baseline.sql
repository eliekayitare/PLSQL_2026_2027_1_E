-- =====================================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE: 01_setup_and_baseline
-- Purpose: Creates REGISTRAR_LOG and provides Phase 0 SQL baseline queries
-- Author: [Mutimura Danny] | ID: [29643]
-- =====================================================================

-- PHASE 0.1 Create REGISTRAR_LOG table and sequence
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action CHECK (action IN (
        'ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'
    ))
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

-- PHASE 0.2 SQL Baseline Queries 

-- Query A: Capacity Overview 
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    NVL(e_active.active_count, 0) AS active_enrollments,
    c.max_students - NVL(e_active.active_count, 0) AS seats_left,
    ROUND((NVL(e_active.active_count, 0) / c.max_students) * 100, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
    FROM enrollments
    WHERE status = 'Active'
    GROUP BY course_id
) e_active ON c.course_id = e_active.course_id
ORDER BY fill_rate_pct DESC;

-- Query B: GPA Check (Stored GPA vs R7 Calculated GPA where difference > 0.5)
WITH calc_gpas AS (
    SELECT 
        s.student_id,
        s.first_name || ' ' || s.last_name AS student_name,
        s.gpa AS stored_gpa,
        ROUND(LEAST(NVL(AVG(en.score), 0) / 25, 4.00), 2) AS calculated_gpa
    FROM students s
    LEFT JOIN enrollments en ON s.student_id = en.student_id AND en.score IS NOT NULL
    GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
    HAVING COUNT(en.score) > 0
)
SELECT 
    student_id,
    student_name,
    stored_gpa,
    calculated_gpa,
    ABS(stored_gpa - calculated_gpa) AS diff
FROM calc_gpas
WHERE ABS(stored_gpa - calculated_gpa) > 0.5;

-- Query C: Waiting for Grades 
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    (SELECT COUNT(*) FROM enrollments en WHERE en.student_id = s.student_id AND en.score IS NULL) AS ungraded_count
FROM students s
WHERE EXISTS (
    SELECT 1 FROM enrollments en 
    WHERE en.student_id = s.student_id AND en.score IS NULL
);
-- ============================================================
-- END OF PHASE 0
-- ============================================================