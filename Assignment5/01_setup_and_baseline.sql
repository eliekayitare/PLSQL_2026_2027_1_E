
-- Assignment 5: Registrar Module 2.0
-- Author: Joshua Hirwa
-- Student ID: 28324
-- Phase 0: Setup and SQL Baseline

SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
     EXECUTE IMMEDIATE '
     CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,action VARCHAR2(30) NOT NULL,student_id NUMBER,course_id NUMBER,details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,logged_at DATE DEFAULT SYSDATE,CHECK (action IN (''ENROLL'',''ENROLL_REJECTED'',''SCORE'',''SCORE_REJECTED'',''GPA_UPDATE'')))';
    DBMS_OUTPUT.PUT_LINE('Log table created');
    ELSE  DBMS_OUTPUT.PUT_LINE('Log table already exists');
    END IF;
END;
/

-- Create the log sequence if it does not exist

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
    IF v_count = 0 THEN
     EXECUTE IMMEDIATE'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
    DBMS_OUTPUT.PUT_LINE('Log sequence created');
    ELSE
    DBMS_OUTPUT.PUT_LINE('Log sequence already exists');
    END IF;
END;
/


-- Tuition baseline

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,
    NVL(SUM(c.credits), 0) * 150000 AS tuition
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
    AND e.status = 'Active'
LEFT JOIN courses c
    ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;




-- Grade distribution for Computer Science courses

SELECT c.course_code,
    COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS grade_a,
    COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
    COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
    COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
    COUNT(CASE WHEN e.score < 60 THEN 1 END) AS grade_f,
    COUNT(CASE WHEN e.score IS NULL THEN e.enrollment_id END) AS ungraded
FROM courses c
LEFT JOIN enrollments e
ON c.course_id = e.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;


-- Display existing functions and procedures

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;