SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 0: Setup and SQL Baseline
-- Purpose : Create the log table, sequence, and run baseline queries
-- Names  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================

-- ==========================================
-- 0.1: Create the Sequence and Log Table
-- ==========================================
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,
    CONSTRAINT chk_action CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

-- ==========================================
-- 0.2: Baseline Query 1 - Capacity Overview
-- ==========================================
SELECT c.course_code, 
       c.course_name, 
       c.max_students,
       COUNT(e.enrollment_id) AS active_enrollments,
       (c.max_students - COUNT(e.enrollment_id)) AS seats_left,
       ROUND((COUNT(e.enrollment_id) / c.max_students) * 100, 1) AS fill_rate
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id AND e.status = 'Active'
GROUP BY c.course_code, c.course_name, c.max_students
ORDER BY fill_rate DESC;

-- ==========================================
-- 0.2: Baseline Query 2 - GPA Check
-- ==========================================
SELECT s.student_id, 
       s.first_name, 
       s.last_name, 
       s.gpa AS stored_gpa,
       ROUND(LEAST(AVG(e.score) / 25, 4.00), 2) AS calculated_gpa
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - ROUND(LEAST(AVG(e.score) / 25, 4.00), 2)) > 0.5;

-- ==========================================
-- 0.2: Baseline Query 3 - Waiting for Grades
-- ==========================================
SELECT s.student_id, 
       s.first_name, 
       s.last_name,
       (SELECT COUNT(*) FROM enrollments e2 WHERE e2.student_id = s.student_id AND e2.score IS NULL) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM enrollments e
    WHERE e.student_id = s.student_id AND e.score IS NULL
);