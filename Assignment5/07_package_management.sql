
-- =========================================================
-- Packages   : REG_CONSTANTS_PKG
--              REG_UTIL_PKG
--              REGISTRAR_PKG
--              REPORT_PKG
-- Purpose    : Inspect, validate, recompile and manage
--              the four Assignment 5 packages.
-- Author     : Umuhoza Chanisse | ID: 27769
-- =========================================================

SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;


-- =========================================================
-- SECTION 1: LIST THE FOUR PACKAGES
-- USER_OBJECTS + USER_SOURCE
-- =========================================================

PROMPT
PROMPT =====================================================
PROMPT SECTION 1: PACKAGE STATUS AND SOURCE LINE COUNTS
PROMPT =====================================================

SELECT
    o.object_name,
    o.object_type,
    o.status,
    NVL(s.source_lines, 0) AS source_lines
FROM user_objects o
LEFT JOIN (
    SELECT
        name,
        type,
        COUNT(*) AS source_lines
    FROM user_source
    WHERE name IN (
        'REG_CONSTANTS_PKG',
        'REG_UTIL_PKG',
        'REGISTRAR_PKG',
        'REPORT_PKG'
    )
    GROUP BY name, type
) s
    ON s.name = o.object_name
   AND s.type = o.object_type
WHERE o.object_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND o.object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY o.object_name, o.object_type;


-- =========================================================
-- SECTION 2: PACKAGE DEPENDENCIES
-- USER_DEPENDENCIES
-- =========================================================

PROMPT
PROMPT =====================================================
PROMPT SECTION 2: PACKAGE DEPENDENCIES
PROMPT =====================================================

SELECT
    name AS dependent_package,
    type AS dependent_type,
    referenced_name AS referenced_package,
    referenced_type
FROM user_dependencies
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND referenced_name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG'
)
ORDER BY referenced_name, name;


-- =========================================================
-- SECTION 3: RECOMPILE REGISTRAR_PKG BODY
-- =========================================================

PROMPT
PROMPT =====================================================
PROMPT SECTION 3: RECOMPILE REGISTRAR_PKG BODY
PROMPT =====================================================

ALTER PACKAGE registrar_pkg COMPILE BODY;

PROMPT
PROMPT REGISTRAR_PKG STATUS AFTER RECOMPILATION:

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;


-- =========================================================
-- SECTION 4: CHECK OLD ASSIGNMENT 4 ROUTINES
-- BEFORE DROPPING, CHECK PACKAGE DEPENDENCIES
-- =====================================================

PROMPT
PROMPT =====================================================
PROMPT SECTION 4: OLD ASSIGNMENT 4 ROUTINE DEPENDENCIES
PROMPT =====================================================

SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name AS old_routine,
    referenced_type
FROM user_dependencies
WHERE name IN (
    'REG_CONSTANTS_PKG',
    'REG_UTIL_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND referenced_name IN (
    'FN_CAN_ENROLL',
    'FN_LETTER_GRADE',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_STUDENT_NAME',
    'FUNC_GREETINGS',
    'GET_SALARY_CATEGORY',
    'PROC_EMPLOYEE_CATEGORY',
    'PROC_EVEN_ODD',
    'PROC_GREETING',
    'PR_COURSE_REPORT',
    'PR_ENROLL_STUDENT',
    'PR_LOG_ACTION',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_RECALCULATE_GPA',
    'PR_RECORD_SCORE',
    'PR_ROUND_SCORE'
)
ORDER BY referenced_name, name;


-- =========================================================
-- SECTION 5: DROP OLD STANDALONE ROUTINES
-- Only drop routines that are not used by the four packages.
-- =========================================================

PROMPT
PROMPT =====================================================
PROMPT SECTION 5: RETIRE OLD STANDALONE ROUTINES
PROMPT =====================================================

DECLARE
    v_dependency_count NUMBER;
    v_object_count     NUMBER;

BEGIN

    FOR r IN (
        SELECT 'FN_CAN_ENROLL' AS object_name,
               'FUNCTION' AS object_type FROM dual
        UNION ALL
        SELECT 'FN_LETTER_GRADE', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FN_SEATS_LEFT', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FN_STUDENT_AVERAGE', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FN_STUDENT_NAME', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FUNC_GREETINGS', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'GET_SALARY_CATEGORY', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'PROC_EMPLOYEE_CATEGORY', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PROC_EVEN_ODD', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PROC_GREETING', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_COURSE_REPORT', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_ENROLL_STUDENT', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_LOG_ACTION', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_RECALCULATE_ALL_GPAS', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_RECALCULATE_GPA', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_RECORD_SCORE', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_ROUND_SCORE', 'PROCEDURE' FROM dual
    )
    LOOP

        -- Check whether the old routine exists.

        SELECT COUNT(*)
        INTO v_object_count
        FROM user_objects
        WHERE object_name = r.object_name
          AND object_type = r.object_type;

        IF v_object_count = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                r.object_name || ': NOT FOUND - SKIPPED'
            );

        ELSE

            -- Check whether any of the four packages
            -- still depends on this standalone routine.

            SELECT COUNT(*)
            INTO v_dependency_count
            FROM user_dependencies
            WHERE name IN (
                'REG_CONSTANTS_PKG',
                'REG_UTIL_PKG',
                'REGISTRAR_PKG',
                'REPORT_PKG'
            )
            AND referenced_name = r.object_name
            AND referenced_type = r.object_type;

            IF v_dependency_count > 0 THEN

                DBMS_OUTPUT.PUT_LINE(
                    r.object_name ||
                    ': NOT DROPPED - PACKAGE DEPENDENCY EXISTS'
                );

            ELSE

                BEGIN

                    EXECUTE IMMEDIATE
                        'DROP ' || r.object_type || ' ' ||
                        r.object_name;

                    DBMS_OUTPUT.PUT_LINE(
                        r.object_name || ': DROPPED SUCCESSFULLY'
                    );

                EXCEPTION
                    WHEN OTHERS THEN

                        DBMS_OUTPUT.PUT_LINE(
                            r.object_name ||
                            ': DROP FAILED - ' || SQLERRM
                        );

                END;

            END IF;

        END IF;

    END LOOP;

END;
/


-- =========================================================
-- SECTION 6: FINAL DATABASE OBJECT LIST
-- =========================================================

PROMPT
PROMPT =====================================================
PROMPT SECTION 6: FINAL USER_OBJECTS LIST
PROMPT =====================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
ORDER BY object_type, object_name;


-- =========================================================
-- END OF PACKAGE MANAGEMENT SCRIPT
-- =========================================================

PROMPT
PROMPT =====================================================
PROMPT PACKAGE MANAGEMENT SCRIPT COMPLETED
PROMPT =====================================================

 