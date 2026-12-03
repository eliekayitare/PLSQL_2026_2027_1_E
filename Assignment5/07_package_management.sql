-- ============================================================================
-- SCRIPT  : 07_package_management.sql
-- PURPOSE : Phase 5.2 - Package Inventory, Dependencies, Recompilation, and Cleanup
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

COLUMN object_name      FORMAT A28
COLUMN object_type      FORMAT A15
COLUMN dependent_object FORMAT A20
COLUMN dependent_type   FORMAT A15
COLUMN referenced_name  FORMAT A20
COLUMN referenced_type  FORMAT A15
COLUMN dependency_type  FORMAT A10

-- ----------------------------------------------------------------------------
-- 1. List the four packages from USER_OBJECTS (spec and body) with status
--    and number of source lines from USER_SOURCE
-- ----------------------------------------------------------------------------
SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
FROM   user_objects o
LEFT JOIN user_source s
       ON s.name = o.object_name
      AND s.type = o.object_type
WHERE  o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
AND    o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- ----------------------------------------------------------------------------
-- 2. Show from USER_DEPENDENCIES which packages depend on reg_constants_pkg
--    and reg_util_pkg
-- ----------------------------------------------------------------------------
SELECT name            AS dependent_object,
       type            AS dependent_type,
       referenced_name,
       referenced_type,
       dependency_type
FROM   user_dependencies
WHERE  referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
AND    type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY referenced_name, name, type;

-- ----------------------------------------------------------------------------
-- 3. Recompile registrar_pkg body and verify all packages remain VALID
-- ----------------------------------------------------------------------------
ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
AND    object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

-- ----------------------------------------------------------------------------
-- 4. Retire the old standalone Assignment 4 functions and procedures
-- ----------------------------------------------------------------------------

-- 4a. Confirm via USER_DEPENDENCIES that no package still depends on them
SELECT name AS dependent_package,
       type AS dependent_type,
       referenced_name,
       referenced_type
FROM   user_dependencies
WHERE  referenced_name IN (
           'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
           'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
           'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
           'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
           'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
       )
AND    type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY name, referenced_name;

-- 4b. Drop standalone Assignment 4 objects safely (works on both existing and fresh DB)
DECLARE
    v_dropped PLS_INTEGER := 0;
BEGIN
    FOR r IN (
        SELECT object_type, object_name
        FROM   user_objects
        WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
        AND    object_name IN (
                   'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                   'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                   'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                   'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                   'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
               )
        ORDER BY object_type, object_name
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
        v_dropped := v_dropped + 1;
    END LOOP;

    IF v_dropped = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No standalone Assignment 4 functions or procedures found to drop.');
    END IF;
END;
/

-- 4c. List USER_OBJECTS again after retirement
SELECT object_name,
       object_type,
       status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;
