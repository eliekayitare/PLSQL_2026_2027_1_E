-- ============================================================================
-- File: 07_package_management.sql
-- Phase 5.2: Package Management and Retirement of Standalone Objects
-- Author: Daddy Muhire | ID: 29637
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

-- 5.2 (a) Inspect package specifications and bodies, status, and source line counts
SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
  FROM user_objects o
  LEFT JOIN user_source s
    ON s.name = o.object_name
   AND s.type = o.object_type
 WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
   AND o.object_name IN (
       'REG_CONSTANTS_PKG',
       'REG_UTIL_PKG',
       'REGISTRAR_PKG',
       'REPORT_PKG'
   )
 GROUP BY o.object_name, o.object_type, o.status
 ORDER BY o.object_name, o.object_type;

-- 5.2 (b) Inspect dependencies on REG_CONSTANTS_PKG and REG_UTIL_PKG
SELECT name,
       type,
       referenced_name,
       referenced_type,
       dependency_type
  FROM user_dependencies
 WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
 ORDER BY referenced_name, name, type;

-- 5.2 (c) Recompile REGISTRAR_PKG body and verify status
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG';

-- 5.2 (d) Check if any remaining schema objects depend on standalone registrar routines
SELECT name,
       type,
       referenced_name,
       referenced_type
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
 ORDER BY referenced_name, name;

-- 5.2 (e) Drop standalone registrar functions and procedures retired into packages
BEGIN
    FOR r_obj IN (
        SELECT object_name, object_type
          FROM user_objects
         WHERE object_type IN ('FUNCTION', 'PROCEDURE')
           AND object_name IN (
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
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || r_obj.object_type || ' ' || r_obj.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r_obj.object_type || ' ' || r_obj.object_name);
    END LOOP;
END;
/

-- 5.2 (f) Final object inventory check
SELECT object_name,
       object_type,
       status
  FROM user_objects
 WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE')
 ORDER BY object_type, object_name;