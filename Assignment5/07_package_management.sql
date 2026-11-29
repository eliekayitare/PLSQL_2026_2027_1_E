-- ============================================================
-- ASSIGNMENT 5 - PHASE 5
-- Section 5.2 - Package Management
-- Name : Nelia Pius Okumu
-- ID     : 28215
-- ============================================================

SET SERVEROUTPUT ON;

 PROMPT ============================================================
 PROMPT 1. FOUR PACKAGES - STATUS AND SOURCE LINE COUNT
 PROMPT ============================================================

SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
       ON s.name = o.object_name
      AND s.type = o.object_type
WHERE o.object_name IN (
      'REG_CONSTANTS_PKG',
      'REG_UTIL_PKG',
      'REGISTRAR_PKG',
      'REPORT_PKG'
)
AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

 PROMPT ============================================================
 PROMPT 2. PACKAGE DEPENDENCIES
 PROMPT ============================================================

SELECT name AS package_name,
       type AS object_type,
       referenced_name AS depends_on
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_type = 'PACKAGE'
  AND referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name, type;

 PROMPT ============================================================
 PROMPT 3. RECOMPILE REGISTRAR_PKG BODY
 PROMPT ============================================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

 PROMPT ============================================================
 PROMPT 4. OLD STANDALONE ROUTINE DEPENDENCIES
 PROMPT ============================================================

SELECT name AS package_name,
       type AS object_type,
       referenced_name AS old_routine,
       referenced_type
FROM user_dependencies
WHERE referenced_type IN ('FUNCTION', 'PROCEDURE')
  AND referenced_name IN (
      'FN_CAN_ENROLL',
      'FN_LETTER_GRADE',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_STUDENT_NAME',
      'CATEGORIZE_EMPLOYEES_BY_DEPT',
      'PROC_EMPLOYEE_DETAILS',
      'PROC_EVEN_ODD',
      'PRO_EVEN_ODD',
      'PRO_GREETINGS',
      'PRO_NUMBERS',
      'PRO_SQUARE_ROOT',
      'PR_COURSE_REPORT',
      'PR_ENROLL_STUDENT',
      'PR_LOG_ACTION',
      'PR_RECALCULATE_ALL_GPAS',
      'PR_RECALCULATE_GPA',
      'PR_RECORD_SCORE',
      'PR_ROUND_SCORE'
  )
ORDER BY referenced_name, name;

 PROMPT ============================================================
 PROMPT PACKAGES USING OLD STANDALONE ROUTINES
 PROMPT ============================================================

SELECT name AS package_name,
       type AS object_type,
       referenced_name AS old_routine,
       referenced_type
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY referenced_name, name;

 PROMPT ============================================================
 PROMPT DROPPING OLD ASSIGNMENT 4 STANDALONE ROUTINES
 PROMPT ============================================================

DROP PROCEDURE PR_ENROLL_STUDENT;
DROP PROCEDURE PR_RECORD_SCORE;
DROP PROCEDURE PR_RECALCULATE_ALL_GPAS;
DROP PROCEDURE PR_RECALCULATE_GPA;
DROP PROCEDURE PR_COURSE_REPORT;

DROP FUNCTION FN_CAN_ENROLL;
DROP FUNCTION FN_SEATS_LEFT;
DROP FUNCTION FN_STUDENT_AVERAGE;
DROP FUNCTION FN_STUDENT_NAME;
DROP FUNCTION FN_LETTER_GRADE;

DROP PROCEDURE PR_LOG_ACTION;
DROP PROCEDURE PR_ROUND_SCORE;


 PROMPT ============================================================
 PROMPT 5. FINAL DATABASE OBJECTS AFTER RETIRING OLD ROUTINES
 PROMPT ============================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN (
    'PACKAGE',
    'PACKAGE BODY',
    'PROCEDURE',
    'FUNCTION'
)
ORDER BY object_type, object_name;