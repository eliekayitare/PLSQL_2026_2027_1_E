-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : Shared support for the Registrar triggers:
--           standard error codes and messages, and the
--           maintenance-mode switch (R10)
-- Public  : c_err_invalid_student, c_err_student_not_active,
--           c_err_course_full, c_err_invalid_score,
--           c_err_grade_change, c_err_course_in_use,
--           c_err_capacity_too_low, c_err_maintenance_mode,
--           c_err_gpa_too_low,
--           raise_error, set_maintenance_mode,
--           is_maintenance_mode
-- Private : error_text (standard text per code),
--           g_maintenance_mode (flag, starts FALSE)
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 160;

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error codes, one per error in the rules table
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;  -- R1
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;  -- R3
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;  -- R4
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;  -- R5
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;  -- R6
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;  -- R9
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;  -- R9
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;  -- R10
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;  -- R11

    -- Raises p_code with the standard text for that code,
    -- followed by p_detail (if given)
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- R10: switch maintenance mode on or off
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    -- R10: TRUE while maintenance mode is on
    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private flag: can only be changed through set_maintenance_mode
    g_maintenance_mode BOOLEAN := FALSE;

    -- ========================================================================
    -- Private function: error_text
    -- Purpose : Returns the standard message for an error code
    -- ========================================================================
    FUNCTION error_text(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
            WHEN c_err_invalid_student    THEN 'Invalid student data'
            WHEN c_err_student_not_active THEN 'Student is not active'
            WHEN c_err_course_full        THEN 'Course is full'
            WHEN c_err_invalid_score      THEN 'Invalid score'
            WHEN c_err_grade_change       THEN 'Grade cannot be changed without changing the score'
            WHEN c_err_course_in_use      THEN 'Course is in use'
            WHEN c_err_capacity_too_low   THEN 'Capacity too low'
            WHEN c_err_maintenance_mode   THEN 'Enrollments are locked: maintenance mode is on'
            WHEN c_err_gpa_too_low        THEN 'GPA too low'
            ELSE 'Registrar error'
        END;
    END error_text;

    -- ========================================================================
    -- Public procedure: raise_error
    -- ========================================================================
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_message VARCHAR2(2000);
    BEGIN
        v_message := error_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;

    -- ========================================================================
    -- Public procedure: set_maintenance_mode
    -- ========================================================================
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    ) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    -- ========================================================================
    -- Public function: is_maintenance_mode
    -- ========================================================================
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- Check that the package compiled
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'TRG_SUPPORT_PKG'
 ORDER BY object_type;

-- ============================================================================
-- PHASE 1 TEST: run before any trigger exists
-- ============================================================================
DECLARE
    PROCEDURE check_score(p_score IN NUMBER, p_round IN NUMBER, p_grade IN VARCHAR2) IS
        v_round NUMBER       := reg_util_pkg.round_score(p_score);
        v_grade VARCHAR2(2)  := reg_util_pkg.letter_grade(v_round);
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            RPAD(NVL(TO_CHAR(p_score), 'NULL'), 6) ||
            ' -> round ' || RPAD(NVL(TO_CHAR(v_round), 'NULL'), 6) ||
            ' grade ' || RPAD(NVL(v_grade, 'NULL'), 4) ||
            CASE WHEN NVL(v_round, -1) = NVL(p_round, -1)
                  AND NVL(v_grade, '-') = NVL(p_grade, '-')
                 THEN 'PASS' ELSE 'FAIL' END);
    END check_score;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Test 1: raise_error with c_err_course_full ---');
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'CS202 has 25 of 25 seats taken');
        DBMS_OUTPUT.PUT_LINE('FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_course_full');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('--- Test 2: raise_error with c_err_gpa_too_low ---');
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'CS501 needs GPA 3.0, student has 2.8');
        DBMS_OUTPUT.PUT_LINE('FAIL: no error raised');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_gpa_too_low');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('--- Test 3: maintenance mode ---');
    DBMS_OUTPUT.PUT_LINE('Start     : ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After TRUE : ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After FALSE: ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

    DBMS_OUTPUT.PUT_LINE('--- Test 4: reg_util_pkg from Assignment 5 ---');
    check_score(87.3, 87.5, 'B');
    check_score(89.7, 89.5, 'B');
    check_score(89.8, 90,   'A');
    check_score(78.5, 78.5, 'C');
    check_score(59.9, 60,   'D');
    check_score(42,   42,   'F');
    check_score(NULL, NULL, NULL);
END;
/
