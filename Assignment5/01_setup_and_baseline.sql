-- ============================================================================
-- File: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline (INSY 8311 - Assignment 5)
-- Schema: Lecturer schema in XEPDB1 (STUDENTS, COURSES, ENROLLMENTS, DEPARTMENTS)
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 0.1 Log Table and Sequence Setup (Create only if missing)
-- ----------------------------------------------------------------------------
DECLARE
    v_table_cnt NUMBER := 0;
    v_seq_cnt   NUMBER := 0;
BEGIN
    SELECT COUNT(*)
      INTO v_table_cnt
      FROM user_tables
     WHERE table_name = 'REGISTRAR_LOG';

    IF v_table_cnt = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE registrar_log (
                log_id     NUMBER        CONSTRAINT pk_registrar_log PRIMARY KEY,
                action     VARCHAR2(30)  CONSTRAINT nn_reg_log_action NOT NULL,
                student_id NUMBER,
                course_id  NUMBER,
                details    VARCHAR2(400),
                logged_by  VARCHAR2(128) DEFAULT USER NOT NULL,
                logged_at  DATE          DEFAULT SYSDATE NOT NULL,
                CONSTRAINT chk_reg_log_action CHECK (
                    action IN (
                        'ENROLL',
                        'ENROLL_REJECTED',
                        'SCORE',
                        'SCORE_REJECTED',
                        'GPA_UPDATE'
                    )
                )
            )
        ]';
        DBMS_OUTPUT.PUT_LINE('Created REGISTRAR_LOG table.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists; keeping existing table.');
    END IF;

    SELECT COUNT(*)
      INTO v_seq_cnt
      FROM user_sequences
     WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_seq_cnt = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE SEQUENCE registrar_log_seq
                START WITH 1
                INCREMENT BY 1
                NOCACHE
                NOCYCLE
        ]';
        DBMS_OUTPUT.PUT_LINE('Created REGISTRAR_LOG_SEQ sequence.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists; keeping existing sequence.');
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 0.2 SQL Baseline Queries
-- ----------------------------------------------------------------------------

-- Query 1: Tuition Baseline for Students 1001 to 1010
-- Shows full name, count of Active enrollments, total credits, and tuition (credits * 150,000)
SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) AS total_credits,
    NVL(SUM(CASE WHEN e.status = 'Active' THEN c.credits ELSE 0 END), 0) * 150000 AS tuition_rwf
FROM
    students s
LEFT JOIN
    enrollments e ON s.student_id = e.student_id
LEFT JOIN
    courses c ON e.course_id = c.course_id
WHERE
    s.student_id BETWEEN 1001 AND 1010
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY
    s.student_id;

-- Query 2: Grade Distribution for Every Computer Science Course (Rule R6 via CASE on score)
-- Counts A, B, C, D, F from score (not stored grade) plus ungraded enrollments
SELECT
    c.course_code,
    c.course_name,
    COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 90 THEN 1 END) AS grade_a,
    COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
    COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
    COUNT(CASE WHEN e.score IS NOT NULL AND e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
    COUNT(CASE WHEN e.score IS NOT NULL AND e.score < 60 THEN 1 END) AS grade_f,
    COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS ungraded_count
FROM
    courses c
LEFT JOIN
    enrollments e ON c.course_id = e.course_id
WHERE
    UPPER(c.department) LIKE '%COMPUTER SCIENCE%'
    OR UPPER(c.course_code) LIKE 'CS%'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name
ORDER BY
    c.course_code;

-- Query 3: Current Standalone Functions and Procedures in Schema
SELECT
    object_name,
    object_type,
    status
FROM
    user_objects
WHERE
    object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY
    object_type,
    object_name;