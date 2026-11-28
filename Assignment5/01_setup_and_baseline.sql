-- =====================================================================
-- SCRIPT: 01_setup_and_baseline.sql
-- Purpose: Ensure REGISTRAR_LOG & sequence exist; capture Phase 0 SQL baselines
-- Author: [SHEMA CEDRIC] | ID: [29545]
-- =====================================================================

-- ============================================================
-- 0.1 REGISTRAR LOG TABLE
-- Create the table only if it does not already exist.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM USER_TABLES
    WHERE TABLE_NAME = 'REGISTRAR_LOG';

    IF v_count = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                log_id NUMBER PRIMARY KEY,
                action VARCHAR2(30) NOT NULL,
                student_id NUMBER,
                course_id NUMBER,
                details VARCHAR2(400),
                logged_by VARCHAR2(128) DEFAULT USER,
                logged_at DATE DEFAULT SYSDATE,

                CONSTRAINT chk_registrar_action
                CHECK (
                    action IN (
                        ''ENROLL'',
                        ''ENROLL_REJECTED'',
                        ''SCORE'',
                        ''SCORE_REJECTED'',
                        ''GPA_UPDATE''
                    )
                )
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists. Skipped.');
    END IF;
END;
/


-- ============================================================
-- 0.1 REGISTRAR LOG SEQUENCE
-- Create the sequence only if it does not already exist.
-- ============================================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE SEQUENCE REGISTRAR_LOG_SEQ
            START WITH 1
            INCREMENT BY 1
            NOCACHE
            NOCYCLE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists. Skipped.');
    END IF;
END;
/


-- ============================================================
-- 0.2 SQL BASELINE QUERIES
-- These queries capture the existing database results before
-- implementing Registrar Module 2.0.
-- ============================================================


-- ------------------------------------------------------------
-- QUERY 1: TUITION BASELINE
-- Students 1001 to 1010.
-- Count Active enrollments, calculate total credits and tuition.
-- Students without enrollments must also appear.
-- Tuition = total credits * 150,000 RWF.
-- ------------------------------------------------------------

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,

    COUNT(e.course_id) AS active_enrollments,

    NVL(SUM(c.credits), 0) AS total_credits,

    NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf

FROM STUDENTS s

LEFT JOIN ENROLLMENTS e
    ON s.student_id = e.student_id
    AND e.status = 'Active'

LEFT JOIN COURSES c
    ON e.course_id = c.course_id

WHERE s.student_id BETWEEN 1001 AND 1010

GROUP BY
    s.student_id,
    s.first_name,
    s.last_name

ORDER BY s.student_id;


-- ------------------------------------------------------------
-- QUERY 2: GRADE DISTRIBUTION
-- Show every Computer Science course.
-- Calculate letter grades directly from SCORE using CASE.
-- Do not use the stored GRADE column.
-- Also count ungraded enrollments.
--
-- A = 90 and above
-- B = 80 to below 90
-- C = 70 to below 80
-- D = 60 to below 70
-- F = below 60
-- ------------------------------------------------------------

SELECT
    c.course_code,

    COUNT(
        CASE
            WHEN e.score >= 90 THEN 1
        END
    ) AS grade_A,

    COUNT(
        CASE
            WHEN e.score >= 80 AND e.score < 90 THEN 1
        END
    ) AS grade_B,

    COUNT(
        CASE
            WHEN e.score >= 70 AND e.score < 80 THEN 1
        END
    ) AS grade_C,

    COUNT(
        CASE
            WHEN e.score >= 60 AND e.score < 70 THEN 1
        END
    ) AS grade_D,

    COUNT(
        CASE
            WHEN e.score < 60 THEN 1
        END
    ) AS grade_F,

    COUNT(
        CASE
            WHEN e.score IS NULL THEN 1
        END
    ) AS ungraded_enrollments

FROM COURSES c

LEFT JOIN ENROLLMENTS e
    ON c.course_id = e.course_id

WHERE c.course_code LIKE 'CS%'

GROUP BY c.course_id, c.course_code

ORDER BY c.course_code;


-- ------------------------------------------------------------
-- QUERY 3: CURRENT DATABASE OBJECTS
-- Find all standalone FUNCTIONS and PROCEDURES in this schema.
-- These are the objects that the new packages will replace.
-- ------------------------------------------------------------

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS

FROM USER_OBJECTS

WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')

ORDER BY OBJECT_TYPE, OBJECT_NAME;
-- ============================================================
-- END OF PHASE 0
-- ============================================================