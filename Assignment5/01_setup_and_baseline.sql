--------------------------------------------------------------------------------
-- SCRIPT: 01_setup_and_baseline.sql
-- PURPOSE: Phase 0 - Verify/Create REGISTRAR_LOG & run Phase 0 SQL baseline queries.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

--Creation of REGISTRAR_LOG and Sequence
DECLARE
v_table_count NUMBER;
BEGIN
SELECT COUNT(*) INTO v_table_count 
FROM user_tables 
WHERE table_name = 'REGISTRAR_LOG';

IF v_table_count = 0 THEN
EXECUTE IMMEDIATE '
CREATE TABLE registrar_log (log_id     NUMBER PRIMARY KEY,action     VARCHAR2(30) NOT NULL CHECK (action IN (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE'')),student_id NUMBER,
course_id  NUMBER,details    VARCHAR2(400),logged_by  VARCHAR2(30) DEFAULT USER,logged_at  DATE DEFAULT SYSDATE)';
DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG created.');
ELSE
DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG already exists.');
END IF;
END;
/

BEGIN
EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
DBMS_OUTPUT.PUT_LINE('Sequence registrar_log_seq created.');
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = -955 THEN
DBMS_OUTPUT.PUT_LINE('Sequence registrar_log_seq already exists.');
ELSE
RAISE;
END IF;
END;
/

-- Query 1: Tuition Baseline for students 1001 to 1010
SELECT s.student_id,s.first_name || ' ' || s.last_name AS student_name,COUNT(e.enrollment_id) AS active_enrollments,NVL(SUM(c.credits), 0) AS total_credits,NVL(SUM(c.credits), 0) * 150000 AS tuition
FROM students s LEFT JOIN enrollments e ON s.student_id = e.student_id AND e.status = 'Active' LEFT JOIN courses c ON e.course_id = c.course_id WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- Query 2: Grade Distribution for Computer Science courses
SELECT c.course_code,SUM(CASE WHEN e.score >= 90 THEN 1 ELSE 0 END) AS grade_a,SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 ELSE 0 END) AS grade_b,SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 ELSE 0 END) AS grade_c,
SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 ELSE 0 END) AS grade_d,SUM(CASE WHEN e.score < 60 THEN 1 ELSE 0 END) AS grade_f,SUM(CASE WHEN e.score IS NULL THEN 1 ELSE 0 END) AS ungraded_count
FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id WHERE c.department = 'Computer Science'
GROUP BY c.course_code ORDER BY c.course_code;

-- Query 3: Current standalone Functions and Procedures in schema
SELECT object_name, object_type, status FROM user_objects WHERE object_type IN ('FUNCTION', 'PROCEDURE') ORDER BY object_type, object_name;