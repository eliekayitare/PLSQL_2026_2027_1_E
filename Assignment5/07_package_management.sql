-- ===========================================
-- SCRIPT: 07_package_management.sql
-- Purpose: Package management and dependencies
-- Author: HIRWA Joshua | ID: 28324
-- ===========================================

SET ECHO OFF;
SET VERIFY OFF;
SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;
SET PAGESIZE 100;
SET LINESIZE 160;
SET FEEDBACK ON;

-- 1. Display package status and source lines

PROMPT === PACKAGE STATUS AND SOURCE LINES ===

SELECT o.object_name,
       o.object_type,
       o.status,
       COUNT(s.line) AS source_lines
FROM user_objects o
LEFT JOIN user_source s
    ON o.object_name = s.name
    AND o.object_type = s.type
WHERE o.object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY o.object_name, o.object_type, o.status
ORDER BY o.object_name, o.object_type;

-- 2. Display package dependencies

PROMPT === PACKAGE DEPENDENCIES ===

SELECT referenced_name,
       referenced_type,
       name AS dependent_name,
       type AS dependent_type,
       dependency_type
FROM user_dependencies
WHERE referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
AND referenced_owner = USER
ORDER BY referenced_name, type, name;

-- 3. Recompile registrar package body

PROMPT === RECOMPILE REGISTRAR PACKAGE BODY ===

ALTER PACKAGE registrar_pkg COMPILE BODY;

SHOW ERRORS PACKAGE BODY registrar_pkg;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

-- 4. Check package dependencies on old routines

PROMPT === OLD ROUTINE DEPENDENCIES ===

SELECT referenced_name,
       referenced_type,
       name AS dependent_name,
       type AS dependent_type
FROM user_dependencies
WHERE referenced_name IN (
    'FN_CAN_ENROLL',
    'FN_GPA',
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
AND type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY referenced_name, name;

-- 5. Drop old Assignment 4 routines

PROMPT === REMOVE OLD STANDALONE ROUTINES ===

DECLARE
    v_dependencies NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_dependencies
    FROM user_dependencies
    WHERE referenced_name IN (
        'FN_CAN_ENROLL',
        'FN_GPA',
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
    AND type IN ('PACKAGE', 'PACKAGE BODY');

    IF v_dependencies = 0 THEN

        FOR rec IN (
            SELECT object_name, object_type
            FROM user_objects
            WHERE object_name IN (
                'FN_CAN_ENROLL',
                'FN_GPA',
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
            AND object_type IN ('FUNCTION', 'PROCEDURE')
            ORDER BY object_type DESC
        ) LOOP

            EXECUTE IMMEDIATE
                'DROP ' || rec.object_type ||
                ' ' || rec.object_name;

            DBMS_OUTPUT.PUT_LINE(
                'Dropped: ' || rec.object_name
            );

        END LOOP;

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Cannot drop routines: dependencies still exist'
        );
    END IF;
END;
/

-- 6. Display remaining functions and procedures

PROMPT === REMAINING FUNCTIONS AND PROCEDURES ===

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- 7. Verify final package status

PROMPT === FINAL PACKAGE STATUS ===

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