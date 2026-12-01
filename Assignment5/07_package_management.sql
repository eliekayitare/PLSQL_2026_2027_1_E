-- ===========================================
-- SCRIPT  : 07_package_management.sql
-- Purpose : Phase 5.2 DBA inspection, dependency
--           checks, body recompilation, and cleanup
--           of standalone Assignment 4 routines
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 140;

SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
  FROM user_objects o
  LEFT JOIN user_source s
    ON s.name = o.object_name
   AND s.type = o.object_type
 WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
   AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
 GROUP BY o.object_name, o.object_type, o.status
 ORDER BY o.object_name, o.object_type;

 SELECT referenced_name,
       referenced_type,
       name            AS dependent_name,
       type            AS dependent_type,
       dependency_type
  FROM user_dependencies
 WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
   AND referenced_owner = USER
 ORDER BY referenced_name, dependent_type, dependent_name;

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;

 SELECT referenced_name,
       referenced_type,
       name            AS dependent_name,
       type            AS dependent_type
  FROM user_dependencies
 WHERE referenced_name IN (
           'FN_CAN_ENROLL',
           'FN_LETTER_GRADE',
           'FN_SEATS_LEFT',
           'FN_STUDENT_AVERAGE',
           'FN_STUDENT_NAME',
           'PR_COURSE_REPORT',
           'PR_ENROLL_STUDENT',
           'PR_LOG_ACTION',
           'PR_RECALCULATE_ALL_GPAS',
           'PR_RECALCULATE_GPA',
           'PR_RECORD_SCORE',
           'PR_ROUND_SCORE'
       )
   AND referenced_owner = USER
 ORDER BY referenced_name, dependent_name;

SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;