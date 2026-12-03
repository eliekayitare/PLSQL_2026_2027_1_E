-- ===========================================================
-- Script : 07_package_management.sql (Phase 5.2)
-- Purpose: DBA script - package status, size, dependencies,
--          recompilation, and retiring the Assignment 4 objects
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_name     FORMAT A22
COLUMN object_type     FORMAT A14
COLUMN name            FORMAT A22
COLUMN type            FORMAT A14
COLUMN referenced_name FORMAT A22
COLUMN referenced_type FORMAT A14

PROMPT === 1. The four packages: status and source lines ===
SELECT o.object_name, o.object_type, o.status,
       (SELECT COUNT(*) FROM user_source s
         WHERE s.name = o.object_name AND s.type = o.object_type) AS source_lines
  FROM user_objects o
 WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
 ORDER BY o.object_name, o.object_type;

PROMPT === 2. Who depends on reg_constants_pkg and reg_util_pkg ===
SELECT name, type, referenced_name, referenced_type
  FROM user_dependencies
 WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
 ORDER BY referenced_name, name, type;

PROMPT === 3. Recompile the registrar_pkg body ===
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS last_compiled
  FROM user_objects
 WHERE object_name = 'REGISTRAR_PKG'
 ORDER BY object_type;

PROMPT === 4a. Does any PACKAGE still use the old standalone objects? (expect no rows) ===
SELECT name, type, referenced_name
  FROM user_dependencies
 WHERE type IN ('PACKAGE', 'PACKAGE BODY')
   AND referenced_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                           'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                           'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                           'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
                           'PR_RECORD_SCORE', 'PR_ROUND_SCORE');

PROMPT === 4b. Old objects only reference each other ===
SELECT name, type, referenced_name
  FROM user_dependencies
 WHERE referenced_name LIKE 'FN\_%' ESCAPE '\'
    OR referenced_name LIKE 'PR\_%' ESCAPE '\'
 ORDER BY name;

PROMPT === 4c. Drop the old standalone functions and procedures ===
BEGIN
  FOR o IN (SELECT object_name, object_type
              FROM user_objects
             WHERE object_type IN ('FUNCTION', 'PROCEDURE')
               AND object_name IN ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                                   'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                                   'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT',
                                   'PR_LOG_ACTION', 'PR_RECALCULATE_ALL_GPAS',
                                   'PR_RECALCULATE_GPA', 'PR_RECORD_SCORE',
                                   'PR_ROUND_SCORE')
             ORDER BY object_type DESC, object_name)
  LOOP
    EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
    DBMS_OUTPUT.PUT_LINE('Dropped ' || o.object_type || ' ' || o.object_name);
  END LOOP;
END;
/

PROMPT === 4d. Objects remaining after the clean-up ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
 ORDER BY object_type, object_name;