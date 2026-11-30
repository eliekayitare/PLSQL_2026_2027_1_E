-- ============================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- FILE: 01_setup_and_baseline.sql
-- PURPOSE: Create required logging objects and capture baseline
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PART 1: CREATE REGISTRAR_LOG TABLE IF IT DOES NOT EXIST
-- ============================================================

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
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table already exists.');
    END IF;
END;
/

-- ============================================================
-- PART 2: CREATE REGISTRAR_LOG_SEQ IF IT DOES NOT EXIST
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
            NOCACHE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists.');
    END IF;
END;
/

-- ============================================================
-- PART 3: TUITION BASELINE FOR STUDENTS 1001–1010
-- ============================================================

SELECT
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME AS FULL_NAME,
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

-- ============================================================
-- PART 4: GRADE DISTRIBUTION FOR COMPUTER SCIENCE COURSES
-- Grades are calculated from SCORE, not the stored GRADE column.
-- ============================================================

SELECT
    c.COURSE_CODE,

    COUNT(CASE
        WHEN e.SCORE >= 90 THEN 1
    END) AS GRADE_A,

    COUNT(CASE
        WHEN e.SCORE >= 80 AND e.SCORE < 90 THEN 1
    END) AS GRADE_B,

    COUNT(CASE
        WHEN e.SCORE >= 70 AND e.SCORE < 80 THEN 1
    END) AS GRADE_C,

    COUNT(CASE
        WHEN e.SCORE >= 60 AND e.SCORE < 70 THEN 1
    END) AS GRADE_D,

    COUNT(CASE
        WHEN e.SCORE < 60 THEN 1
    END) AS GRADE_F,

    COUNT(CASE
        WHEN e.SCORE IS NULL THEN 1
    END) AS UNGRADED

FROM COURSES c
LEFT JOIN ENROLLMENTS e
    ON c.COURSE_ID = e.COURSE_ID
WHERE UPPER(c.DEPARTMENT) = 'COMPUTER SCIENCE'
GROUP BY c.COURSE_CODE
ORDER BY c.COURSE_CODE;

-- ============================================================
-- PART 5: EXISTING STANDALONE FUNCTIONS AND PROCEDURES
-- ============================================================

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