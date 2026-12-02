-- =====================================================================
-- FILE   : 02_trg_support_pkg.sql
-- PHASE  : 1 - trg_support_pkg (15 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Central error-code catalogue and maintenance-mode flag used by every
-- trigger in Assignment 6.  No trigger ever hard-codes an error number;
-- every RAISE goes through raise_error(code, detail).
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ----------------------------------------------------------------
-- SPECIFICATION
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE trg_support_pkg AS
    -- ==========================================================
    -- PACKAGE : trg_support_pkg
    -- Purpose : Error codes (c_err_*), uniform raise_error, and
    --           maintenance-mode flag (R10) used by every trigger.
    -- Public  : c_err_* constants, raise_error,
    --           set_maintenance_mode, is_maintenance_mode
    -- Author  : Hornella Murerwa | ID: 28229
    -- ==========================================================

    ---------------- Error-code catalogue (R1-R11) --------------
    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;  -- R1
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;  -- R3
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;  -- R4
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;  -- R5
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;  -- R6
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;  -- R9
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;  -- R9
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;  -- R10
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;  -- R11

    ---------------- Public API ---------------------------------
    PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                           p_detail IN VARCHAR2 DEFAULT NULL);

    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/
SHOW ERRORS

-- ----------------------------------------------------------------
-- BODY
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private: maintenance flag.  FALSE on load, changed only through
    -- set_maintenance_mode so no trigger or query can flip it directly.
    g_maintenance BOOLEAN := FALSE;

    ------------------------------------------------------------
    -- PRIVATE : standard message text for each error code
    ------------------------------------------------------------
    FUNCTION error_text (p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
            WHEN c_err_invalid_student    THEN 'Invalid student data'
            WHEN c_err_student_not_active THEN 'Student is not Active'
            WHEN c_err_course_full        THEN 'Course is full'
            WHEN c_err_invalid_score      THEN 'Invalid score (must be 0-100)'
            WHEN c_err_grade_change       THEN 'Grade cannot be changed without changing the score'
            WHEN c_err_course_in_use      THEN 'Course is still in use'
            WHEN c_err_capacity_too_low   THEN 'max_students cannot be below current Active enrollments'
            WHEN c_err_maintenance_mode   THEN 'Enrollments are closed (maintenance mode)'
            WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
            ELSE                               'Unknown error'
        END;
    END error_text;

    ------------------------------------------------------------
    -- PUBLIC : raise_error - every trigger funnels through this
    ------------------------------------------------------------
    PROCEDURE raise_error (p_code   IN PLS_INTEGER,
                           p_detail IN VARCHAR2 DEFAULT NULL) IS
        v_msg VARCHAR2(400);
    BEGIN
        v_msg := error_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END raise_error;

    ------------------------------------------------------------
    -- PUBLIC : set_maintenance_mode / is_maintenance_mode (R10)
    ------------------------------------------------------------
    PROCEDURE set_maintenance_mode (p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance := NVL(p_on, FALSE);
        DBMS_OUTPUT.PUT_LINE('Maintenance mode is now '
                             || CASE WHEN g_maintenance THEN 'ON' ELSE 'OFF' END);
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance;
    END is_maintenance_mode;

END trg_support_pkg;
/
SHOW ERRORS

PROMPT ==========================================================
PROMPT  trg_support_pkg compiled.  Status check:
PROMPT ==========================================================
COLUMN object_name FORMAT A22
COLUMN object_type FORMAT A14
COLUMN status      FORMAT A10
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER  BY object_type;

PROMPT ==========================================================
PROMPT  Smoke test 1 : raise_error with two different codes
PROMPT ==========================================================

DECLARE
BEGIN
    -- Inner block 1 : GPA too low (R11)
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'student 1016 in CS501');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 1 : SQLCODE=' || SQLCODE
                                 || '  SQLERRM=' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('  -> code matches c_err_gpa_too_low : PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('  -> code mismatch : FAIL');
            END IF;
    END;

    -- Inner block 2 : course full (R4)
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 2 : SQLCODE=' || SQLCODE
                                 || '  SQLERRM=' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('  -> code matches c_err_course_full : PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('  -> code mismatch : FAIL');
            END IF;
    END;
END;
/

PROMPT ==========================================================
PROMPT  Smoke test 2 : maintenance-mode flag
PROMPT ==========================================================

DECLARE
BEGIN
    DBMS_OUTPUT.PUT_LINE('Initial  is_maintenance_mode = '
        || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);

    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After ON is_maintenance_mode = '
        || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);

    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After OFF is_maintenance_mode = '
        || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);
END;
/

PROMPT ==========================================================
PROMPT  Smoke test 3 : Assignment 5 helpers still work
PROMPT ==========================================================

DECLARE
BEGIN
    DBMS_OUTPUT.PUT_LINE('letter_grade(87.5)   = ' || reg_util_pkg.letter_grade(87.5));
    DBMS_OUTPUT.PUT_LINE('letter_grade(45)     = ' || reg_util_pkg.letter_grade(45));
    DBMS_OUTPUT.PUT_LINE('round_score(87.3)    = ' || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('round_score(72.49)   = ' || reg_util_pkg.round_score(72.49));
END;
/
