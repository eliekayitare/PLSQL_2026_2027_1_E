-- =====================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 5.2: PACKAGE MANAGEMENT
-- Purpose: Verify package status, dependencies,
-- compilation, and removal of old standalone routines.
--NAME [UMUTONIWASE Sonia]
--ID [20251IMA013]
-- =====================================================

--Test 1: List the four packages and their status
CODE:

SELECT NAME, TYPE, REFERENCED_NAME, REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY NAME; 
--This test checks whether the four required packages and their package bodies exist and are valid in the database.

--Test 2: Show package source lines
CODE:

SELECT NAME, TYPE, COUNT(*) AS SOURCE_LINES
FROM USER_SOURCE
WHERE NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
GROUP BY NAME, TYPE
ORDER BY NAME, TYPE;
--This test shows the number of source code lines stored for each package specification and body.

--Test 3: Show package dependencies 
CODE:

SELECT NAME, TYPE, REFERENCED_NAME, REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_NAME IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY NAME; 
--This test identifies packages that depend on REG_CONSTANTS_PKG and REG_UTIL_PKG. 

--Test 4: Recompile REGISTRAR_PKG
CODE:

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG';
--This test checks whether the package body can be recompiled successfully and remains valid.


--Test 5: Check old standalone functions and procedures
CODE:

SELECT NAME, TYPE, REFERENCED_NAME, REFERENCED_TYPE
FROM USER_DEPENDENCIES
WHERE REFERENCED_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY REFERENCED_NAME;
--his test checks whether any package depends on the old standalone functions and procedures from Assignment 4 before they are dropped.

--Test 6: Drop old standalone functions and procedures
CODE:

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;
--This test identifies the old standalone Assignment 4 functions and procedures that can be removed after confirming they are no longer needed.
-SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;

BEGIN
    -- Drop old standalone procedures and functions

    FOR r IN (
        SELECT 'PROCEDURE' AS object_type,
               'PR_RECALCULATE_ALL_GPAS' AS object_name FROM DUAL
        UNION ALL SELECT 'PROCEDURE', 'PR_COURSE_REPORT' FROM DUAL
        UNION ALL SELECT 'PROCEDURE', 'PR_ENROLL_STUDENT' FROM DUAL
        UNION ALL SELECT 'PROCEDURE', 'PR_RECORD_SCORE' FROM DUAL
        UNION ALL SELECT 'PROCEDURE', 'PR_RECALCULATE_GPA' FROM DUAL
        UNION ALL SELECT 'PROCEDURE', 'PR_LOG_ACTION' FROM DUAL
        UNION ALL SELECT 'PROCEDURE', 'PR_ROUND_SCORE' FROM DUAL
        UNION ALL SELECT 'FUNCTION', 'FN_CAN_ENROLL' FROM DUAL
        UNION ALL SELECT 'FUNCTION', 'FN_LETTER_GRADE' FROM DUAL
        UNION ALL SELECT 'FUNCTION', 'FN_SEATS_LEFT' FROM DUAL
        UNION ALL SELECT 'FUNCTION', 'FN_STUDENT_AVERAGE' FROM DUAL
        UNION ALL SELECT 'FUNCTION', 'FN_STUDENT_NAME' FROM DUAL
    )
    LOOP
        SELECT COUNT(*)
        INTO v_count
        FROM USER_OBJECTS
        WHERE OBJECT_NAME = r.object_name
          AND OBJECT_TYPE = r.object_type;

        IF v_count > 0 THEN
            EXECUTE IMMEDIATE
                'DROP ' || r.object_type || ' ' || r.object_name;

            DBMS_OUTPUT.PUT_LINE(
                r.object_name || ' dropped successfully.'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                r.object_name || ' already absent - skipped.'
            );
        END IF;
    END LOOP;
END;
/
--This test checks and removes the old standalone procedures and functions that were replaced by the new packages. Before dropping each object, the program checks whether it exists. If it exists, it is dropped; if it does not exist, it is skipped to avoid errors. In our results, all 12 routines were already absent, so they were skipped successfully.
--This test removes the old standalone Assignment 4 routines because their functionality is now managed by packages.


--Test 7: Verify remaining database objects
CODE:

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'FN_CAN_ENROLL',
    'FN_LETTER_GRADE',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_STUDENT_NAME',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE'
)
ORDER BY OBJECT_TYPE, OBJECT_NAME;
--This test confirms that the old standalone routines have been removed from the database.