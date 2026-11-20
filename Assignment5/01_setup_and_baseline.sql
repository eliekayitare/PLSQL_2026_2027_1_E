
-- ============================================================
-- ASSIGNMENT 5: REGISTRAR MANAGEMENT SYSTEM
-- PHASE 0: SETUP AND SQL BASELINE
-- Student: Umuhoza Chanisse
-- Student ID: 27769
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 0.1 REGISTRAR LOG TABLE AND SEQUENCE
-- Create only when they do not already exist.
-- ============================================================

DECLARE
    v_table_count    NUMBER;
    v_sequence_count NUMBER;
    v_next_id        NUMBER;
BEGIN
    -- Check whether REGISTRAR_LOG exists
    SELECT COUNT(*)
    INTO v_table_count
    FROM USER_TABLES
    WHERE TABLE_NAME = 'REGISTRAR_LOG';

    IF v_table_count = 0 THEN

        EXECUTE IMMEDIATE '
            CREATE TABLE REGISTRAR_LOG (
                LOG_ID NUMBER PRIMARY KEY,
                ACTION VARCHAR2(30) NOT NULL,
                STUDENT_ID NUMBER,
                COURSE_ID NUMBER,
                DETAILS VARCHAR2(400),
                LOGGED_BY VARCHAR2(30) DEFAULT USER,
                LOGGED_AT DATE DEFAULT SYSDATE,

                CONSTRAINT CHK_REGISTRAR_ACTION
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
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists. Kept existing table.');
    END IF;

    -- Check whether REGISTRAR_LOG_SEQ exists
    SELECT COUNT(*)
    INTO v_sequence_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';

    IF v_sequence_count = 0 THEN

        -- Start after the highest existing log ID
        SELECT NVL(MAX(LOG_ID), 0) + 1
        INTO v_next_id
        FROM REGISTRAR_LOG;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE REGISTRAR_LOG_SEQ
             START WITH ' || v_next_id || '
             INCREMENT BY 1
             NOCACHE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists. Kept existing sequence.');
    END IF;

END;
/

-- ============================================================
-- VERIFY LOG TABLE AND SEQUENCE
-- ============================================================

SELECT TABLE_NAME
FROM USER_TABLES
WHERE TABLE_NAME = 'REGISTRAR_LOG';

SELECT SEQUENCE_NAME
FROM USER_SEQUENCES
WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';


-- ============================================================
-- 0.2 SQL BASELINE QUERIES
-- These results will be compared with our packages later.
-- ============================================================


-- ------------------------------------------------------------
-- BASELINE 1: TUITION FOR STUDENTS 1001 TO 1010
-- Count Active enrollments.
-- Calculate total credits and tuition.
-- Students without enrollments must show zero.
-- Tuition = Total Credits * 150,000 RWF.
-- ------------------------------------------------------------

PROMPT ==========================================
PROMPT BASELINE 1: STUDENT TUITION
PROMPT ==========================================

SELECT
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME AS FULL_NAME,

    COUNT(e.ENROLLMENT_ID) AS ACTIVE_ENROLLMENTS,

    NVL(SUM(c.CREDITS), 0) AS TOTAL_CREDITS,

    NVL(SUM(c.CREDITS), 0) * 150000 AS TUITION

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
-- BASELINE 2: COMPUTER SCIENCE GRADE DISTRIBUTION
-- Apply R6 directly using CASE.
-- Do not use stored grades.
-- Count ungraded enrollments separately.
-- Include courses with zero enrollments.
-- ------------------------------------------------------------

PROMPT ==========================================
PROMPT BASELINE 2: COMPUTER SCIENCE GRADES
PROMPT ==========================================

SELECT
    c.COURSE_CODE,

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

GROUP BY c.COURSE_ID, c.COURSE_CODE

ORDER BY c.COURSE_CODE;


-- ------------------------------------------------------------
-- BASELINE 3: CURRENT STANDALONE FUNCTIONS AND PROCEDURES
-- These are the objects our packages will replace.
-- ------------------------------------------------------------

PROMPT ==========================================
PROMPT BASELINE 3: CURRENT DATABASE OBJECTS
PROMPT ==========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS

FROM USER_OBJECTS

WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')

ORDER BY OBJECT_TYPE, OBJECT_NAME;



