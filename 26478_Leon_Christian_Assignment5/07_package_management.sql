-- ============================================================================
-- PHASE 6: Package Management and Dependency Checks
-- Student: Leon Christian | ID: 26478
-- Assignment 5: Registrar Module 2.0 – Packages
-- ============================================================================

SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 180;

-- ===========================================
-- TASK 6.1: Recompile Packages in Dependency Order
-- ===========================================
ALTER PACKAGE reg_constants_pkg COMPILE SPECIFICATION;
ALTER PACKAGE reg_util_pkg COMPILE SPECIFICATION;
ALTER PACKAGE reg_util_pkg COMPILE BODY;
ALTER PACKAGE registrar_pkg COMPILE SPECIFICATION;
ALTER PACKAGE registrar_pkg COMPILE BODY;
ALTER PACKAGE report_pkg COMPILE SPECIFICATION;
ALTER PACKAGE report_pkg COMPILE BODY;

-- ===========================================
-- TASK 6.2: Verify Package Status
-- Both package specifications and bodies should be VALID.
-- ===========================================
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

-- ===========================================
-- TASK 6.3: Display Compilation Errors
-- This query should return no rows when all packages compile successfully.
-- ===========================================
SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY name, type, sequence;

-- ===========================================
-- TASK 6.4: Inspect Package Dependencies
-- Confirms that report and registrar packages use the shared packages.
-- ===========================================
SELECT name, type, referenced_name, referenced_type
FROM user_dependencies
WHERE name IN (
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND referenced_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY name, referenced_name;

-- ===========================================
-- TASK 6.5: Inventory Replaced Standalone Routines
-- Keep these available until any external callers have been checked.
-- This management script does not drop application objects.
-- ===========================================
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'FN_CAN_ENROLL',
    'FN_LETTER_GRADE',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_STUDENT_NAME',
    'PR_COURSE_REPORT',
    'PR_ENROLL_STUDENT',
    'PR_LOG_ACTION',
    'PR_RECALCULATE_GPA',
    'PR_RECORD_SCORE',
    'PR_ROUND_SCORE'
)
AND object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;