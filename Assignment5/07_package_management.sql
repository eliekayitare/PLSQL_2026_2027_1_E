-- =========================================================================
-- SCRIPT: 07_package_management.sql
-- Phase 5.2: Package Inspection, Dependencies, Recompilation, and Retirement
--            of Standalone Assignment 4 Routines
-- Author: Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
-- 1. List the four packages (SPECIFICATION and BODY) with status and source line count
SELECT o.object_name,o.object_type,o.status,COUNT(s.line) AS source_lines FROM user_objects o
LEFT JOIN user_source s ON o.object_name = s.name AND o.object_type = s.type WHERE o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
GROUP BY o.object_name, o.object_type, o.status ORDER BY o.object_name, o.object_type;

-- 2. Check dependencies on REG_CONSTANTS_PKG and REG_UTIL_PKG
SELECT name AS dependent_object, type AS dependent_type, referenced_name, referenced_type FROM user_dependencies WHERE referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG') ORDER BY referenced_name, name;
-- 3. Recompile registrar_pkg body and verify VALID status
ALTER PACKAGE registrar_pkg COMPILE BODY;
SELECT object_name, object_type, status FROM user_objects WHERE object_name = 'REGISTRAR_PKG';

-- 4. Verify no package still depends on standalone Assignment 4 objects, then drop them
SELECT name, type, referenced_name, referenced_type FROM user_dependencies WHERE referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE','PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

BEGIN
FOR r IN (SELECT object_name, object_type FROM user_objects WHERE object_type IN ('FUNCTION', 'PROCEDURE') AND object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL','PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 
'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')) LOOP
EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
DBMS_OUTPUT.PUT_LINE('Dropped standalone ' || r.object_type || ': ' || r.object_name);
END LOOP;
END;
/
-- 5. Final USER_OBJECTS check confirming clean retirement
SELECT object_name, object_type, status FROM user_objects WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'FUNCTION', 'PROCEDURE') ORDER BY object_type, object_name;