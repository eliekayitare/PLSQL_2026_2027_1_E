-- =========================================================================
-- SCRIPT: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline
-- Author: NIYONKURU Patrick | ID: 20251SEN018
-- =========================================================================

SET SERVEROUTPUT ON;

-- 0.1: Create REGISTRAR_LOG table and sequence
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

CREATE TABLE registrar_log (log_id NUMBER PRIMARY KEY,action VARCHAR2(30) NOT NULL CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')),student_id  NUMBER,course_id  NUMBER,details  VARCHAR2(400),logged_by   VARCHAR2(30) DEFAULT USER,logged_at   DATE DEFAULT SYSDATE
);

CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;
COMMIT;


-- 0.2: SQL Baseline Queries

-- Query 1: Capacity Overview
SELECT c.course_code,c.course_name,c.max_students,NVL(e_active.active_count, 0) AS active_enrollments,c.max_students - NVL(e_active.active_count, 0) AS seats_left,ROUND((NVL(e_active.active_count, 0) / c.max_students) * 100, 1) AS fill_rate_pct FROM courses c LEFT JOIN (SELECT course_id, COUNT(*) AS active_count FROM enrollments WHERE status = 'Active'GROUP BY course_id) e_active ON c.course_id = e_active.course_id ORDER BY fill_rate_pct DESC;


-- Query 2: GPA Check (Stored vs Calculated Rule R7)
SELECT s.student_id,s.first_name || ' ' || s.last_name AS full_name,s.gpa AS stored_gpa,ROUND(LEAST(NVL((SELECT AVG(e.score) / 25  FROM enrollments e  WHERE e.student_id = s.student_id AND e.score IS NOT NULL), s.gpa), 4.00),2) AS calculated_gpa FROM students s WHERE ABS(s.gpa - ROUND(LEAST(NVL((SELECT AVG(e.score) / 25  FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NOT NULL),s.gpa), 4.00), 2)) > 0.5;


-- Query 3: Waiting for Grades (Students with ungraded enrollments)
SELECT s.student_id,s.first_name || ' ' || s.last_name AS student_name,(SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_count FROM students s WHERE EXISTS (SELECT 1 FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL);