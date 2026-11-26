
-- =========================================================
-- PL/SQL ASSIGNMENT 5
-- Phase 5: Package Management
-- File: 07_package_management.sql
-- Author: Manzi Kevin | ID: 28242
-- =========================================================

SET SERVEROUTPUT ON;

-- P1: List Four Packages, Status and Source Lines

SELECT
    o.OBJECT_NAME,
    o.OBJECT_TYPE,
    o.STATUS,
    COUNT(s.LINE) AS SOURCE_LINES
FROM USER_OBJECTS o
LEFT JOIN USER_SOURCE s
    ON o.OBJECT_NAME = s.NAME
    AND o.OBJECT_TYPE = s.TYPE
WHERE o.OBJECT_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND o.OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY
    o.OBJECT_NAME,
    o.OBJECT_TYPE,
    o.STATUS
ORDER BY
    o.OBJECT_NAME,
    o.OBJECT_TYPE;


-- P2: Show Package Dependencies

SELECT
    NAME AS DEPENDENT_OBJECT,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
AND TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY
    REFERENCED_NAME,
    NAME;


-- P3: Recompile REGISTRAR_PKG Body

ALTER PACKAGE REGISTRAR_PKG COMPILE BODY;

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_TYPE;


-- P4: Check Dependencies of Old Standalone Objects
-- Before Dropping Assignment 4 Functions and Procedures

SELECT
    NAME AS DEPENDENT_OBJECT,
    TYPE AS DEPENDENT_TYPE,
    REFERENCED_NAME,
    REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME IN (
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
AND TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY
    REFERENCED_NAME,
    NAME;


-- P5: Drop Old Standalone Assignment 4 Objects
-- Only when no package depends on them

BEGIN
    FOR r IN (
        SELECT 'PR_COURSE_REPORT' OBJECT_NAME,
               'PROCEDURE' OBJECT_TYPE, 1 DROP_ORDER FROM DUAL
        UNION ALL
        SELECT 'PR_RECALCULATE_ALL_GPAS',
               'PROCEDURE', 2 FROM DUAL
        UNION ALL
        SELECT 'PR_RECORD_SCORE',
               'PROCEDURE', 3 FROM DUAL
        UNION ALL
        SELECT 'PR_ENROLL_STUDENT',
               'PROCEDURE', 4 FROM DUAL
        UNION ALL
        SELECT 'PR_RECALCULATE_GPA',
               'PROCEDURE', 5 FROM DUAL
        UNION ALL
        SELECT 'PR_ROUND_SCORE',
               'PROCEDURE', 6 FROM DUAL
        UNION ALL
        SELECT 'PR_LOG_ACTION',
               'PROCEDURE', 7 FROM DUAL
        UNION ALL
        SELECT 'FN_CAN_ENROLL',
               'FUNCTION', 8 FROM DUAL
        UNION ALL
        SELECT 'FN_STUDENT_AVERAGE',
               'FUNCTION', 9 FROM DUAL
        UNION ALL
        SELECT 'FN_SEATS_LEFT',
               'FUNCTION', 10 FROM DUAL
        UNION ALL
        SELECT 'FN_STUDENT_NAME',
               'FUNCTION', 11 FROM DUAL
        UNION ALL
        SELECT 'FN_LETTER_GRADE',
               'FUNCTION', 12 FROM DUAL
        ORDER BY 3
    )
    LOOP
        DECLARE
            v_object_count NUMBER;
            v_dependency_count NUMBER;
        BEGIN
            SELECT COUNT(*)
            INTO v_object_count
            FROM USER_OBJECTS
            WHERE OBJECT_NAME = r.OBJECT_NAME
            AND OBJECT_TYPE = r.OBJECT_TYPE;

            IF v_object_count > 0 THEN

                SELECT COUNT(*)
                INTO v_dependency_count
                FROM USER_DEPENDENCIES
                WHERE REFERENCED_NAME = r.OBJECT_NAME
                AND TYPE IN ('PACKAGE', 'PACKAGE BODY');

                IF v_dependency_count = 0 THEN

                    EXECUTE IMMEDIATE
                        'DROP ' || r.OBJECT_TYPE || ' ' || r.OBJECT_NAME;

                    DBMS_OUTPUT.PUT_LINE(
                        'DROPPED: ' || r.OBJECT_NAME
                    );

                ELSE

                    DBMS_OUTPUT.PUT_LINE(
                        'SKIPPED: ' || r.OBJECT_NAME ||
                        ' - A package still depends on it.'
                    );

                END IF;

            ELSE

                DBMS_OUTPUT.PUT_LINE(
                    'NOT FOUND: ' || r.OBJECT_NAME
                );

            END IF;
        END;
    END LOOP;
END;
/


-- P6: Final USER_OBJECTS Verification

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN (
    'PACKAGE',
    'PACKAGE BODY',
    'FUNCTION',
    'PROCEDURE'
)
ORDER BY
    OBJECT_TYPE,
    OBJECT_NAME;


