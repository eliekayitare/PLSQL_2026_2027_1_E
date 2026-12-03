--------------------------------------------------------------------------------
-- SCRIPT: 07_package_management.sql
-- PURPOSE: Phase 5.2 - Package inspection, dependency tracking, re-compilation,and retirement of legacy Assignment 4 standalone objects.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- 1. List all package specifications and bodies from USER_OBJECTS with source line counts from USER_SOURCE
SELECT o.object_name,o.object_type,o.status,(SELECT COUNT(*) FROM user_source s WHERE s.name = o.object_name AND s.type = o.object_type) AS source_lines FROM user_objects o
WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG') ORDER BY o.object_type, o.object_name;

-- 2. Show dependencies on reg_constants_pkg and reg_util_pkg from USER_DEPENDENCIES
SELECT name, type, referenced_name, referenced_type FROM user_dependencies WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG') ORDER BY referenced_name, name;

-- 3. Recompile registrar_pkg body and verify validity
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name, object_type, status FROM user_objects WHERE object_name = 'REGISTRAR_PKG';
-- 4. Retire legacy Assignment 4 standalone objects
-- First verify no package depends on them
SELECT name, type, referenced_name FROM user_dependencies WHERE referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT','FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION','PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE','PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');
-- Drop legacy standalone functions and procedures safely
BEGIN
FOR r IN (SELECT object_name, object_type FROM user_objects WHERE object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT','FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION','PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE','PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT') AND object_type IN ('FUNCTION', 'PROCEDURE')) LOOP
EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' "' || r.object_name || '"';
DBMS_OUTPUT.PUT_LINE('Dropped legacy ' || r.object_type || ': ' || r.object_name);
END LOOP;
END;
/

-- Final inspection of USER_OBJECTS
SELECT object_name, object_type, status FROM user_objects WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE') ORDER BY object_type, object_name;