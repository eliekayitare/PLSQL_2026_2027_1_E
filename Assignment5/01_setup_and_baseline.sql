
-- ============================================================
-- COURSE       : INSY 8311 - Database Development with PL/SQL
-- ASSIGNMENT   : 5 - Registrar Module 2.0
-- FILE         : 01_setup_and_baseline.sql
-- PHASE        : 0 - Setup and SQL Baseline
-- STUDENT      : Umwali Keza Kenia
-- STUDENT ID   : 29079
-- DATABASE     : XEPDB1
-- SCHEMA       : LECTURER
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1 - LOG TABLE AND SEQUENCE SETUP
-- Create them only when they do not already exist.
-- Preserve existing data and objects.
-- ============================================================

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

-- ============================================================
-- 0.2 - SQL BASELINE
-- ============================================================

-- ------------------------------------------------------------
-- 0.2.1 - TUITION BASELINE
-- Students 1001 to 1010.
-- Count only Active enrollments.
-- Students without enrollments must show zero.
-- Tuition = total credits * RWF 150,000.
-- ------------------------------------------------------------

SELECT
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME,
    COUNT(e.ENROLLMENT_ID) AS ACTIVE_ENROLLMENTS,
    NVL(SUM(c.CREDITS), 0) AS TOTAL_CREDITS,
    NVL(SUM(c.CREDITS), 0) * 150000 AS TUITION_RWF
FROM STUDENTS s
LEFT JOIN ENROLLMENTS e
    ON s.STUDENT_ID = e.STUDENT_ID
    AND e.STATUS = 'Active'
LEFT JOIN COURSES c
    ON e.COURSE_ID = c.COURSE_ID
WHERE s.STUDENT_ID BETWEEN 1001 AND 1010
GROUP BY
    s.STUDENT_ID,
    s.FIRST_NAME,
    s.LAST_NAME
ORDER BY s.STUDENT_ID;


-- ------------------------------------------------------------
-- 0.2.2 - COMPUTER SCIENCE GRADE DISTRIBUTION
-- Calculate grades from SCORE using CASE.
-- Do not use the stored GRADE column.
-- Count ungraded enrollments separately.
-- ------------------------------------------------------------

SELECT
    c.COURSE_CODE,
    c.COURSE_NAME,

    SUM(CASE
        WHEN e.SCORE >= 90 THEN 1
        ELSE 0
    END) AS GRADE_A,

    SUM(CASE
        WHEN e.SCORE >= 80 AND e.SCORE < 90 THEN 1
        ELSE 0
    END) AS GRADE_B,

    SUM(CASE
        WHEN e.SCORE >= 70 AND e.SCORE < 80 THEN 1
        ELSE 0
    END) AS GRADE_C,

    SUM(CASE
        WHEN e.SCORE >= 60 AND e.SCORE < 70 THEN 1
        ELSE 0
    END) AS GRADE_D,

    SUM(CASE
        WHEN e.SCORE < 60 THEN 1
        ELSE 0
    END) AS GRADE_F,

    SUM(CASE
        WHEN e.ENROLLMENT_ID IS NOT NULL
             AND e.SCORE IS NULL THEN 1
        ELSE 0
    END) AS UNGRADED_ENROLLMENTS

FROM COURSES c
LEFT JOIN ENROLLMENTS e
    ON c.COURSE_ID = e.COURSE_ID
WHERE c.DEPARTMENT = 'Computer Science'
GROUP BY
    c.COURSE_CODE,
    c.COURSE_NAME
ORDER BY c.COURSE_CODE;


-- ------------------------------------------------------------
-- 0.2.3 - CURRENT STANDALONE FUNCTIONS AND PROCEDURES
-- Identify objects that will be replaced by packages.
-- ------------------------------------------------------------

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;


-- ============================================================
-- END OF PHASE 0 - STEP 0.8
-- ============================================================
