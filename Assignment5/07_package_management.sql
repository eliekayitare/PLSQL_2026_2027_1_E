
-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- Phase 5.2: Package Management
-- Student ID: 26233
-- =========================================================

SET SERVEROUTPUT ON;

-- ---------------------------------------------------------
-- 1. LIST ASSIGNMENT 5 PACKAGES AND THEIR STATUS
-- ---------------------------------------------------------

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;


-- ---------------------------------------------------------
-- 2. DISPLAY PACKAGE SOURCE LINE COUNTS
-- ---------------------------------------------------------

SELECT u.object_name,
       u.object_type,
       u.status,
       COUNT(s.line) AS source_lines
FROM user_objects u
LEFT JOIN user_source s
    ON u.object_name = s.name
   AND u.object_type = s.type
WHERE u.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND u.object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
GROUP BY u.object_name, u.object_type, u.status
ORDER BY u.object_name, u.object_type;


-- ---------------------------------------------------------
-- 3. SHOW PACKAGES THAT DEPEND ON THE SHARED PACKAGES
-- ---------------------------------------------------------

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name AS referenced_package,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY referenced_name, name;


-- ---------------------------------------------------------
-- 4. RECOMPILE REGISTRAR PACKAGE BODY
-- ---------------------------------------------------------

ALTER PACKAGE registrar_pkg COMPILE BODY;

-- Verify package status after recompilation

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;


-- ---------------------------------------------------------
-- 5. CHECK WHETHER PACKAGES USE OLD STANDALONE ROUTINES
-- ---------------------------------------------------------

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name AS old_routine,
       referenced_type
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_name IN (
      'FN_LETTER_GRADE',
      'FN_STUDENT_NAME',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_CAN_ENROLL',
      'PR_LOG_ACTION',
      'PR_ROUND_SCORE',
      'PR_ENROLL_STUDENT',
      'PR_RECORD_SCORE',
      'PR_RECALCULATE_GPA',
      'PR_RECALCULATE_ALL_GPAS',
      'PR_COURSE_REPORT'
  )
ORDER BY referenced_name, name;


-- ---------------------------------------------------------
-- 6. CHECK INTERNAL DEPENDENCIES AMONG OLD ROUTINES
-- ---------------------------------------------------------

SELECT name AS dependent_object,
       type AS dependent_type,
       referenced_name AS referenced_object,
       referenced_type
FROM user_dependencies
WHERE referenced_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY referenced_name, name;


-- ---------------------------------------------------------
-- 7. REMOVE OLD ASSIGNMENT 4 STANDALONE ROUTINES
-- These routines were already removed and verified.
-- Do not execute these DROP statements again.
-- ---------------------------------------------------------

-- DROP PROCEDURE PR_RECALCULATE_ALL_GPAS;
-- DROP PROCEDURE PR_COURSE_REPORT;
-- DROP PROCEDURE PR_ENROLL_STUDENT;
-- DROP PROCEDURE PR_RECORD_SCORE;
-- DROP PROCEDURE PR_RECALCULATE_GPA;

-- DROP FUNCTION FN_CAN_ENROLL;
-- DROP FUNCTION FN_SEATS_LEFT;
-- DROP FUNCTION FN_STUDENT_AVERAGE;
-- DROP FUNCTION FN_STUDENT_NAME;
-- DROP FUNCTION FN_LETTER_GRADE;

-- DROP PROCEDURE PR_LOG_ACTION;
-- DROP PROCEDURE PR_ROUND_SCORE;


-- ---------------------------------------------------------
-- 8. VERIFY OLD ASSIGNMENT 4 ROUTINES WERE REMOVED
-- ---------------------------------------------------------

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_type, object_name;


-- ---------------------------------------------------------
-- 9. FINAL LIST OF REMAINING FUNCTIONS AND PROCEDURES
-- ---------------------------------------------------------

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;


-- ---------------------------------------------------------
-- 10. FINAL ASSIGNMENT 5 PACKAGE STATUS
-- ---------------------------------------------------------

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
  )
ORDER BY object_name, object_type;

-- END OF PACKAGE MANAGEMENT SCRIPT
