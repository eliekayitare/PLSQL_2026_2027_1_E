-- ============================================================================
-- SCRIPT    : 01_setup_and_baseline.sql
-- PHASE     : Phase 0 - Setup and SQL Baseline
-- COURSE    : INSY 8311 - Database Development with PL/SQL
-- AUTHOR    : Ineza Daniella | ID: 26897
-- TARGET    : Oracle Database 21c XE (PDB: XEPDB1 / Schema: LECTURER)
-- PURPOSE   : Creates REGISTRAR_LOG audit table and sequence (idempotent),
--             and executes baseline SQL queries for tuition, grade distribution,
--             and existing schema functions/procedures before package migration.
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;
SET FEEDBACK ON;

PROMPT ============================================================================
PROMPT PHASE 0.1: Idempotent Setup of REGISTRAR_LOG and REGISTRAR_LOG_SEQ
PROMPT ============================================================================

DECLARE
    v_table_exists    NUMBER := 0;
    v_sequence_exists NUMBER := 0;
BEGIN
    -- Check if REGISTRAR_LOG table exists
    SELECT COUNT(*) INTO v_table_exists
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_table_exists = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE registrar_log (
                log_id     NUMBER PRIMARY KEY,
                action     VARCHAR2(30) NOT NULL 
                           CHECK (action IN (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE'')),
                student_id NUMBER,
                course_id  NUMBER,
                details    VARCHAR2(400),
                logged_by  VARCHAR2(30) DEFAULT USER,
                logged_at  DATE DEFAULT SYSDATE
            )';
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG created successfully.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG already exists. Retaining existing table.');
    END IF;

    -- Check if REGISTRAR_LOG_SEQ sequence exists
    SELECT COUNT(*) INTO v_sequence_exists
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_sequence_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ created successfully.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ already exists. Retaining existing sequence.');
    END IF;
END;
/

-- Verify table structure
DESC registrar_log;


PROMPT ============================================================================
PROMPT PHASE 0.2: Baseline SQL Queries
PROMPT ============================================================================

-- ============================================================================
-- BASELINE QUERY 1: Tuition Baseline (Students 1001 to 1010)
-- Calculates full name, active enrollments, total credits, and tuition (credits * 150,000)
-- ============================================================================
PROMPT 
PROMPT --- BASELINE 1: Tuition Calculation (Students 1001 to 1010) ---
COLUMN student_id FORMAT 9999 HEADING "Student ID"
COLUMN full_name FORMAT A25 HEADING "Student Name"
COLUMN active_enrollments FORMAT 9999 HEADING "Active Enr"
COLUMN total_credits FORMAT 9999 HEADING "Credits"
COLUMN tuition_rwf FORMAT 999,999,999 HEADING "Tuition (RWF)"

SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) AS total_credits,
    NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
LEFT JOIN courses c ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;


-- ============================================================================
-- BASELINE QUERY 2: Grade Distribution for Computer Science Courses
-- Calculates count of A, B, C, D, F scores (via CASE on score) and ungraded courses
-- ============================================================================
PROMPT 
PROMPT --- BASELINE 2: Grade Distribution for Computer Science Courses ---
COLUMN course_code FORMAT A10 HEADING "Code"
COLUMN course_name FORMAT A30 HEADING "Course Name"
COLUMN count_a FORMAT 999 HEADING "A (>=90)"
COLUMN count_b FORMAT 999 HEADING "B (80-89)"
COLUMN count_c FORMAT 999 HEADING "C (70-79)"
COLUMN count_d FORMAT 999 HEADING "D (60-69)"
COLUMN count_f FORMAT 999 HEADING "F (<60)"
COLUMN count_ungraded FORMAT 999 HEADING "Ungraded"

SELECT 
    c.course_code,
    c.course_name,
    COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS count_a,
    COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS count_b,
    COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS count_c,
    COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS count_d,
    COUNT(CASE WHEN e.score < 60 AND e.score IS NOT NULL THEN 1 END) AS count_f,
    COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS count_ungraded
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
WHERE c.department = 'Computer Science'
GROUP BY c.course_code, c.course_name
ORDER BY c.course_code;


-- ============================================================================
-- BASELINE QUERY 3: Current Functions and Procedures in USER_OBJECTS
-- Lists existing standalone objects that packages will reorganize and replace
-- ============================================================================
PROMPT 
PROMPT --- BASELINE 3: Existing Standalone Functions and Procedures in Schema ---
COLUMN object_name FORMAT A30 HEADING "Object Name"
COLUMN object_type FORMAT A18 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

PROMPT 
PROMPT [01_setup_and_baseline.sql executed successfully]
