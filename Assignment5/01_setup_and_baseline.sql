
-- =====================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 0: SETUP AND SQL BASELINE
-- QUESTION 0.1: REGISTRAR_LOG TABLE AND SEQUENCE
-- Author: Emerance Himbazwe
-- Student ID: 28769
-- =====================================================

-- ============================================================
-- 0.1 - LOG TABLE AND SEQUENCE SETUP
-- Create them only when they do not already exist.
-- Preserve existing data and objects.
-- ============================================================
SET SERVEROUTPUT ON;
DECLARE
    v_count NUMBER;
BEGIN
    -- Check whether REGISTRAR_LOG exists.
    SELECT COUNT(*)
    INTO v_count
    FROM USER_TABLES
    WHERE TABLE_NAME = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                LOG_ID NUMBER PRIMARY KEY,
                ACTION VARCHAR2(30) NOT NULL,
                STUDENT_ID NUMBER,
                COURSE_ID NUMBER,
                DETAILS VARCHAR2(400),
                LOGGED_BY VARCHAR2(30) DEFAULT USER,
                LOGGED_AT DATE DEFAULT SYSDATE,
                CONSTRAINT CK_REGISTRAR_LOG_ACTION
                CHECK (ACTION IN (
                    ''ENROLL'',
                    ''ENROLL_REJECTED'',
                    ''SCORE'',
                    ''SCORE_REJECTED'',
                    ''GPA_UPDATE''
                ))
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists. Preserved.');
    END IF;

    -- Check whether REGISTRAR_LOG_SEQ exists.
    SELECT COUNT(*)
    INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE REGISTRAR_LOG_SEQ
            START WITH 1
            INCREMENT BY 1
            NOCACHE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'REGISTRAR_LOG_SEQ already exists. Preserved.'
        );
    END IF;
END;
/

/* ============================================================
   PHASE 0.2 - BASELINE QUERIES
   Author: Emerance Himbazwe
   Student ID: 28769
   ============================================================ */
/* ------------------------------------------------------------
   QUESTION A: Tuition baseline
   Display tuition baseline for students 1001 to 1010.
   Count Active enrollments, calculate total credits,
   and calculate tuition at RWF 150,000 per credit.
   Include students with zero Active enrollments.
   ------------------------------------------------------------ */

SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    COUNT(e.enrollment_id) AS active_enrollments,
    NVL(SUM(c.credits), 0) AS total_credits,
    NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
    AND e.status = 'Active'
LEFT JOIN courses c
    ON e.course_id = c.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name
ORDER BY s.student_id;


/* ------------------------------------------------------------
   QUESTION B:Computer Science grade distribution
   Display grade distribution for every Computer Science course.
   Calculate grades from SCORE using the required grade ranges.
   Also count enrollments that have no score.
   ------------------------------------------------------------ */

SELECT
    c.course_code,
    c.course_name,

    COUNT(CASE WHEN e.score >= 90 THEN 1 END) AS grade_a,
    COUNT(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 END) AS grade_b,
    COUNT(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 END) AS grade_c,
    COUNT(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 END) AS grade_d,
    COUNT(CASE WHEN e.score < 60 THEN 1 END) AS grade_f,

    COUNT(CASE WHEN e.score IS NULL THEN 1 END) AS ungraded_enrollments

FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
WHERE c.department = 'Computer Science'
GROUP BY
    c.course_code,
    c.course_name
ORDER BY c.course_code;


/* ------------------------------------------------------------
   QUESTION C:Existing standalone objects
   List existing standalone FUNCTIONS and PROCEDURES.
   This provides a baseline before replacing them with packages.
   ------------------------------------------------------------ */

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;
