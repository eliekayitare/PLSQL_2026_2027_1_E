- =====================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 0: SETUP AND BASELINE
-- Purpose: Prepare the database and collect baseline data
-- Author: [UMUTONIWASE Sonia]
-- Student ID: [20251IMA013]
-- ===================================================== 
-- 0.1 CHECK AND CREATE REGISTRAR_LOG TABLE 

Code:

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
                LOGGED_AT DATE DEFAULT SYSDATE
            )';
    END IF;
END;
/
-- This section checks whether the REGISTRAR_LOG table exists.
-- If the table does not exist, it creates a new one.
-- USER_TABLES is used to check the current database tables.
-- EXECUTE IMMEDIATE runs the CREATE TABLE statement.
-- This prevents errors when the script is run more than once.

-- 0.2 (A) STUDENT TUITION BASELINE

CODE:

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

-- This query displays tuition information for students 1001 to 1010.
-- It counts their Active enrollments and calculates total course credits.
-- Tuition is calculated using 150000 RWF per credit.
-- LEFT JOIN includes students even if they have no enrollments.
-- NVL replaces NULL values with zero. 

-- 0.2 (B) COMPUTER SCIENCE GRADE DISTRIBUTION

CODE:


SELECT
    c.COURSE_CODE,
    SUM(CASE WHEN e.SCORE >= 90 THEN 1 ELSE 0 END) AS A_GRADES,
    SUM(CASE WHEN e.SCORE >= 80 AND e.SCORE < 90 THEN 1 ELSE 0 END) AS B_GRADES,
    SUM(CASE WHEN e.SCORE >= 70 AND e.SCORE < 80 THEN 1 ELSE 0 END) AS C_GRADES,
    SUM(CASE WHEN e.SCORE >= 60 AND e.SCORE < 70 THEN 1 ELSE 0 END) AS D_GRADES,
    SUM(CASE WHEN e.SCORE < 60 THEN 1 ELSE 0 END) AS F_GRADES,
    SUM(CASE WHEN e.SCORE IS NULL THEN 1 ELSE 0 END) AS UNGRADED
FROM COURSES c
LEFT JOIN ENROLLMENTS e
    ON c.COURSE_ID = e.COURSE_ID
WHERE c.DEPARTMENT = 'Computer Science'
GROUP BY c.COURSE_CODE
ORDER BY c.COURSE_CODE; 


-- This query shows the grade distribution for Computer Science courses.
-- CASE calculates grades directly from students' scores.
-- It counts A, B, C, D and F grades separately.
-- It also counts enrollments without scores.
-- LEFT JOIN includes courses even when they have no enrollments. 

-- 0.2 (C) CHECK EXISTING FUNCTIONS AND PROCEDURES

CODE:

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME; 

-- This query displays standalone functions and procedures
-- available in the current database schema.
-- It also shows their compilation status.
-- These objects will help us identify the old routines
-- that may need to be replaced by the new packages. 