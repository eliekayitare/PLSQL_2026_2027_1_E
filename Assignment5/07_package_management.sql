
-- ============================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 5 - PHASE 5.2
-- FILE: 07_package_management.sql
--
-- Purpose:
-- Inspect packages, dependencies, recompile package body,
-- and retire old standalone Assignment 4 routines.
--
-- Student: Emerance Himbazwe
-- Student ID: 28769
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 5.2.1 LIST THE FOUR PACKAGES AND THEIR STATUS
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
  AND OBJECT_NAME IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY OBJECT_NAME, OBJECT_TYPE;


-- ============================================================
-- 5.2.2 SHOW SOURCE LINE COUNTS
-- ============================================================

SELECT
    NAME AS PACKAGE_NAME,
    TYPE AS SOURCE_TYPE,
    COUNT(*) AS SOURCE_LINES
FROM USER_SOURCE
WHERE NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND TYPE IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY NAME, TYPE
ORDER BY NAME, TYPE;


-- ============================================================
-- 5.2.3 SHOW DEPENDENCIES ON REG_CONSTANTS_PKG
-- ============================================================

SELECT
    NAME AS DEPENDENT_OBJECT,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME = 'REG_CONSTANTS_PKG'
ORDER BY NAME, TYPE;


-- ============================================================
-- 5.2.4 SHOW DEPENDENCIES ON REG_UTIL_PKG
-- ============================================================

SELECT
    NAME AS DEPENDENT_OBJECT,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME = 'REG_UTIL_PKG'
ORDER BY NAME, TYPE;


-- ============================================================
-- 5.2.5 RECOMPILE REGISTRAR_PKG BODY
-- ============================================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

-- Verify that the package specification and body are VALID.

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
ORDER BY OBJECT_TYPE;


-- ============================================================
-- 5.2.6 LIST OLD STANDALONE FUNCTIONS AND PROCEDURES
-- BEFORE RETIRING THEM
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;


-- ============================================================
-- 5.2.7 CHECK THAT NO PACKAGE DEPENDS ON OLD ROUTINES
-- ============================================================

SELECT
    D.NAME AS DEPENDENT_PACKAGE,
    D.TYPE AS DEPENDENT_TYPE,
    D.REFERENCED_NAME AS OLD_ROUTINE,
    D.REFERENCED_TYPE
FROM USER_DEPENDENCIES D
WHERE D.TYPE IN ('PACKAGE', 'PACKAGE BODY')
  AND D.REFERENCED_TYPE IN ('FUNCTION', 'PROCEDURE')
  AND D.REFERENCED_NAME IN (
      'FN_CAN_ENROLL',
      'FN_LETTER_GRADE',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_STUDENT_NAME',
      'FUNC_COURSE_GPA',
      'FUNC_EMPLOYEE_DETAILS',
      'PROC_COURSE_GPA',
      'PROC_SALARY_RANK',
      'PROC_STUDENTS_BY_COURSE',
      'PR_COURSE_REPORT',
      'PR_ENROLL_STUDENT',
      'PR_LOG_ACTION',
      'PR_RECALCULATE_ALL_GPAS',
      'PR_RECALCULATE_GPA',
      'PR_RECORD_SCORE',
      'PR_ROUND_SCORE'
  )
ORDER BY D.REFERENCED_NAME, D.NAME;


-- ============================================================
-- 5.2.8 DROP OLD STANDALONE FUNCTIONS
-- ============================================================

DROP FUNCTION FN_CAN_ENROLL;
DROP FUNCTION FN_LETTER_GRADE;
DROP FUNCTION FN_SEATS_LEFT;
DROP FUNCTION FN_STUDENT_AVERAGE;
DROP FUNCTION FN_STUDENT_NAME;
DROP FUNCTION FUNC_COURSE_GPA;
DROP FUNCTION FUNC_EMPLOYEE_DETAILS;


-- ============================================================
-- 5.2.9 DROP OLD STANDALONE PROCEDURES
-- ============================================================

DROP PROCEDURE PROC_COURSE_GPA;
DROP PROCEDURE PROC_SALARY_RANK;
DROP PROCEDURE PROC_STUDENTS_BY_COURSE;
DROP PROCEDURE PR_COURSE_REPORT;
DROP PROCEDURE PR_ENROLL_STUDENT;
DROP PROCEDURE PR_LOG_ACTION;
DROP PROCEDURE PR_RECALCULATE_ALL_GPAS;
DROP PROCEDURE PR_RECALCULATE_GPA;
DROP PROCEDURE PR_RECORD_SCORE;
DROP PROCEDURE PR_ROUND_SCORE;


-- ============================================================
-- 5.2.10 SHOW FINAL DATABASE OBJECTS
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
ORDER BY OBJECT_TYPE, OBJECT_NAME;


-- ============================================================
-- END OF PHASE 5.2
-- ============================================================
