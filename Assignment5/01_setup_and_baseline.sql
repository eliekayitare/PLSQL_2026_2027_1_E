-- ============================================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- PURPOSE : Verify/create REGISTRAR_LOG & REGISTRAR_LOG_SEQ and run baseline SQL
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R6, R8, R10
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
--  Log Table & Sequence (Create only if missing)
-- ----------------------------------------------------------------------------
DECLARE
    v_table_cnt NUMBER;
    v_seq_cnt   NUMBER;
BEGIN
    SELECT COUNT(*)
      INTO v_table_cnt
      FROM user_tables
     WHERE table_name = 'REGISTRAR_LOG';

    IF v_table_cnt = 0 THEN
        EXECUTE IMMEDIATE '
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
                        ''ENROLL'',
                        ''ENROLL_REJECTED'',
                        ''SCORE'',
                        ''SCORE_REJECTED'',
                        ''GPA_UPDATE''
                    )
                )
            )';
        DBMS_OUTPUT.PUT_LINE('Created table REGISTRAR_LOG.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table REGISTRAR_LOG already exists - kept existing table.');
    END IF;

    SELECT COUNT(*)
      INTO v_seq_cnt
      FROM user_sequences
     WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_seq_cnt = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('Created sequence REGISTRAR_LOG_SEQ.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence REGISTRAR_LOG_SEQ already exists - kept existing sequence.');
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 0.2  SQL Baseline Queries
-- ----------------------------------------------------------------------------

-- Query 1: Tuition Baseline (Students 1001 to 1010)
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

-- Query 2: Grade Distribution for Computer Science Courses (Rule R6 via CASE)
SELECT 
    c.course_code,
    COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS grade_a,
    COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
    COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
    COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
    COUNT(CASE WHEN e.score < 60 THEN 1 END) AS grade_f,
    COUNT(CASE WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL THEN 1 END) AS ungraded
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
WHERE UPPER(c.department) = 'COMPUTER SCIENCE'
GROUP BY c.course_code
ORDER BY c.course_code;

-- Query 3: Current Standalone Functions and Procedures in Schema
SELECT 
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;