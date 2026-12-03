--------------------------------------------------------------------------------
-- SCRIPT: 01_setup_and_baseline.sql
-- PURPOSE: Phase 0 - Create ENROLLMENT_AUDIT table, sequence, and run baseline SQL.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- Clean drop for idempotency
BEGIN
EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- 1.Create Audit Table & Sequence
CREATE TABLE enrollment_audit (audit_id NUMBER PRIMARY KEY,enrollment_id NUMBER,student_id NUMBER,course_id NUMBER,action CHAR(1) NOT NULL CHECK (action IN ('I', 'U', 'D')),old_status VARCHAR2(20),new_status VARCHAR2(20),
old_score NUMBER(5,2),new_score NUMBER(5,2),old_grade VARCHAR2(2),new_grade VARCHAR2(2),changed_by VARCHAR2(30) DEFAULT USER,changed_at TIMESTAMP DEFAULT SYSTIMESTAMP);

CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE;

-- Query 1: Grade Mismatches (Rule R5)[cite: 21]
SELECT e.enrollment_id,s.first_name || ' ' || s.last_name AS student_name,c.course_code,e.score,e.grade AS stored_grade,
CASE
WHEN e.score >= 90 THEN 'A'
WHEN e.score >= 80 THEN 'B'
WHEN e.score >= 70 THEN 'C'
WHEN e.score >= 60 THEN 'D'
ELSE 'F'
END AS correct_grade
FROM enrollments eJOIN students s ON e.student_id = s.student_id JOIN courses c ON e.course_id = c.course_id WHERE e.score IS NOT NULL
AND NVL(e.grade, 'X') <> CASE
WHEN e.score >= 90 THEN 'A'
WHEN e.score >= 80 THEN 'B'
WHEN e.score >= 70 THEN 'C'
WHEN e.score >= 60 THEN 'D'
ELSE 'F'
END;

-- Query 2: Capacity Check (Courses exceeding max_students)[cite: 21]
SELECT c.course_id,c.course_code,c.course_name,c.max_students,COUNT(e.enrollment_id) AS active_enrollmentsFROM courses c
JOIN enrollments e ON c.course_id = e.course_id WHERE e.status = 'Active' GROUP BY c.course_id, c.course_code, c.course_name, c.max_students HAVING COUNT(e.enrollment_id) > c.max_students;

-- Query 3: Formatting Check (Mixed-case emails or non-INITCAP names)[cite: 21]
SELECT student_id,first_name,last_name,email FROM students WHERE email <> LOWER(email) OR first_name <> INITCAP(first_name) OR last_name <> INITCAP(last_name);