
SET SERVEROUTPUT ON;
SET LINESIZE 180;
SET PAGESIZE 100;

PROMPT ==================================================
PROMPT ASSIGNMENT 5 - PHASE 5.2 PACKAGE MANAGEMENT
PROMPT ==================================================

PROMPT
PROMPT 1. CURRENT PACKAGE STATUS
PROMPT

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

PROMPT
PROMPT 2. PACKAGE SOURCE LINE COUNTS
PROMPT

SELECT
    name AS package_name,
    type AS source_type,
    COUNT(*) AS total_lines
FROM user_source
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
GROUP BY name, type
ORDER BY name, type;

PROMPT
PROMPT 3. PACKAGE DEPENDENCIES
PROMPT

SELECT
    name AS dependent_object,
    type AS dependent_type,
    referenced_name,
    referenced_type
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_type IN ('PACKAGE', 'FUNCTION', 'PROCEDURE')
ORDER BY name, referenced_name;

PROMPT
PROMPT 4. RECOMPILE REGISTRAR PACKAGE BODY
PROMPT

ALTER PACKAGE registrar_pkg COMPILE BODY;

PROMPT
PROMPT 5. VERIFY REGISTRAR PACKAGE
PROMPT

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

PROMPT
PROMPT 6. REMOVE OLD STANDALONE ROUTINES
PROMPT

DECLARE
    v_count NUMBER;
BEGIN
    FOR r IN (
        SELECT 'PR_COURSE_REPORT' AS object_name, 'PROCEDURE' AS object_type FROM dual
        UNION ALL
        SELECT 'PR_ENROLL_STUDENT', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_LOG_ACTION', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_RECALCULATE_ALL_GPAs', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_RECALCULATE_GPA', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_RECORD_SCORE', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'PR_ROUND_SCORE', 'PROCEDURE' FROM dual
        UNION ALL
        SELECT 'FN_CAN_ENROLL', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FN_LETTER_GRADE', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FN_SEATS_LEFT', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FN_STUDENT_AVERAGE', 'FUNCTION' FROM dual
        UNION ALL
        SELECT 'FN_STUDENT_NAME', 'FUNCTION' FROM dual
    )
    LOOP
        SELECT COUNT(*)
        INTO v_count
        FROM user_objects
        WHERE object_name = UPPER(r.object_name)
          AND object_type = r.object_type;

        IF v_count > 0 THEN
            EXECUTE IMMEDIATE
                'DROP ' || r.object_type || ' ' || r.object_name;

            DBMS_OUTPUT.PUT_LINE(
                'Dropped: ' || r.object_type || ' ' || r.object_name
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Already absent: ' || r.object_type || ' ' || r.object_name
            );
        END IF;
    END LOOP;
END;
/

PROMPT
PROMPT 7. VERIFY OLD STANDALONE ROUTINES
PROMPT

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

PROMPT
PROMPT 8. FINAL PACKAGE STATUS
PROMPT

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;

PROMPT
PROMPT ==================================================
PROMPT PHASE 5.2 PACKAGE MANAGEMENT COMPLETED
PROMPT ==================================================
