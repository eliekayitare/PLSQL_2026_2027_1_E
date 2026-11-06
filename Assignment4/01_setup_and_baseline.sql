-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- PURPOSE : Create REGISTRAR_LOG table, sequence, and baseline SQL queries
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R8
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 0.1 (4 pts). The Log Table & Sequence
-- ----------------------------------------------------------------------------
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

CREATE SEQUENCE registrar_log_seq 
  START WITH 1 
  INCREMENT BY 1 
  NOCACHE;

CREATE TABLE registrar_log (
    log_id     NUMBER PRIMARY KEY,
    action     VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id  NUMBER,
    details    VARCHAR2(400),
    logged_by  VARCHAR2(30) DEFAULT USER,
    logged_at  DATE DEFAULT SYSDATE,
    CONSTRAINT chk_log_action CHECK (
        action IN (
            'ENROLL', 
            'ENROLL_REJECTED', 
            'SCORE', 
            'SCORE_REJECTED', 
            'GPA_UPDATE'
        )
    )
);

-- ----------------------------------------------------------------------------
-- 0.2 (6 pts). SQL Baseline Queries
-- ----------------------------------------------------------------------------

-- Query 1: Capacity Overview
-- For every course: code, name, max_students, active enrollments, seats left, fill rate %.
-- Includes courses with 0 enrollments, ordered by fill rate (highest first).
SELECT 
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students - COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left,
    ROUND(
        (COUNT(CASE WHEN e.status = 'Active' THEN 1 END) / c.max_students) * 100, 
        1
    ) AS fill_rate_pct
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- Query 2: GPA Check
-- Students whose stored GPA differs by > 0.5 from rule R7 (avg graded score / 25).
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    s.gpa AS stored_gpa,
    ROUND(AVG(e.score) / 25, 2) AS calculated_gpa,
    ABS(s.gpa - ROUND(AVG(e.score) / 25, 2)) AS gpa_diff
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - ROUND(AVG(e.score) / 25, 2)) > 0.5;

-- Query 3: Waiting for Grades
-- Students with at least one ungraded course (uses EXISTS subquery, no JOIN).
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    (
        SELECT COUNT(*) 
        FROM enrollments e 
        WHERE e.student_id = s.student_id 
          AND e.score IS NULL
    ) AS ungraded_courses_count
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e 
    WHERE e.student_id = s.student_id 
      AND e.score IS NULL
);