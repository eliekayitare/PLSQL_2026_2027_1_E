SET SERVEROUTPUT ON;
-- ============================================================================
-- PACKAGE : 01_setup_and_baseline.sql (Phase 0)
-- Purpose : Ensure REGISTRAR_LOG and REGISTRAR_LOG_SEQ exist, then run the
--           three plain SQL baseline queries (tuition for students 1001-1010,
--           CS grade distribution via CASE, and USER_OBJECTS routines).
-- Public  : REGISTRAR_LOG, REGISTRAR_LOG_SEQ, baseline SQL queries
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ============================================================================
DECLARE
v_count NUMBER;
BEGIN
-- create the table only when USER_TABLES says it is missing
SELECT COUNT(*) INTO v_count FROM user_tables WHERE table_name = 'REGISTRAR_LOG';
IF v_count = 0 THEN
EXECUTE IMMEDIATE q'[CREATE TABLE registrar_log (
log_id NUMBER PRIMARY KEY,
action VARCHAR2(30) NOT NULL,
student_id NUMBER,
course_id NUMBER,
details VARCHAR2(400),
logged_by VARCHAR2(30) DEFAULT USER,
logged_at DATE DEFAULT SYSDATE,
CONSTRAINT ck_registrar_log_action
CHECK (action IN ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))  )]';

END IF;
-- create the sequence only when it is missing
SELECT COUNT(*) INTO v_count FROM user_sequences WHERE sequence_name = 'REGISTRAR_LOG_SEQ';
IF v_count = 0 THEN
EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';
END IF;
END;
/

-- ===========================================
-- PHASE 0 | Task 0.2 (a): Tuition baseline for students 1001 to 1010
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
SELECT s.student_id,
s.first_name || ' ' || s.last_name  AS student_name,
COUNT(e.enrollment_id)  AS active_enrollments,
NVL(SUM(c.credits), 0) AS total_credits,
NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM students s
-- the Active filter is in ON so students without enrollments still appear with 0
LEFT JOIN enrollments e ON e.student_id = s.student_id AND e.status = 'Active'
LEFT JOIN courses c ON c.course_id  = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- ===========================================
-- PHASE 0 | Task 0.2 (b): Grade distribution of Computer Science courses (from the score, rule R6)
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
SELECT c.course_code,
COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS a_count,
COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS b_count,
COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS c_count,
COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS d_count,
COUNT(CASE WHEN e.score < 60 THEN 1 END) AS f_count,
COUNT(CASE WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL THEN 1 END) AS ungraded
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code
ORDER BY c.course_code;

-- ===========================================
-- PHASE 0 | Task 0.2 (c): Current functions and procedures (the objects the packages will replace)
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
ORDER  BY object_type, object_name;