-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Phase 1: trg_support_pkg (error codes + maintenance mode)
-- Author: Jarwin Worquie Monboe | ID: 26233
-- =========================================================

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Author: Jarwin Worquie Monboe | ID: 26233

    -- Error codes (one constant per rule error)
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    -- Extra status values used by the triggers (so no literals are typed there)
    c_status_suspended CONSTANT VARCHAR2(20) := 'Suspended';
    c_status_graduated CONSTANT VARCHAR2(20) := 'Graduated';
    c_status_dropped   CONSTANT VARCHAR2(20) := 'Dropped';

    -- Raise an application error with the standard text for the code
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Maintenance mode (rule R10)
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private flag: can only be changed through set_maintenance_mode
    g_maintenance BOOLEAN := FALSE;

    -- Private: standard text for each error code
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
            WHEN c_err_invalid_student    THEN 'Invalid student data'
            WHEN c_err_student_not_active THEN 'Student is not active'
            WHEN c_err_course_full        THEN 'Course is full'
            WHEN c_err_invalid_score      THEN 'Invalid score'
            WHEN c_err_grade_change       THEN 'Grade cannot be changed directly; change the score instead'
            WHEN c_err_course_in_use      THEN 'Course still has enrollments'
            WHEN c_err_capacity_too_low   THEN 'Capacity is lower than the current Active enrollments'
            WHEN c_err_maintenance_mode   THEN 'Enrollments are locked: maintenance mode is on'
            WHEN c_err_gpa_too_low        THEN 'GPA too low for a 500-level course'
            ELSE 'Registrar error'
        END;
    END error_text;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
    BEGIN
        -- RAISE_APPLICATION_ERROR adds the 'ORA-20xxx: ' prefix itself
        RAISE_APPLICATION_ERROR(
            p_code,
            error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END
        );
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance := NVL(p_on, FALSE);
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance;
    END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg
SHOW ERRORS PACKAGE BODY trg_support_pkg

-- ---------------------------------------------------------
-- Package test (before any trigger exists)
-- ---------------------------------------------------------

BEGIN
    -- Test 1: course full
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('Test 1: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 1: FAIL');
            END IF;
    END;

    -- Test 2: invalid score, no detail
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('Test 2: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 2: FAIL');
            END IF;
    END;

    -- Maintenance flag: default FALSE, can be switched on and off
    DBMS_OUTPUT.PUT_LINE('Default maintenance mode on? ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After set TRUE:             ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After set FALSE:            ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);

    -- Assignment 5 helpers still work
    DBMS_OUTPUT.PUT_LINE('letter_grade(95)    = ' || reg_util_pkg.letter_grade(95));
    DBMS_OUTPUT.PUT_LINE('letter_grade(89.5)  = ' || reg_util_pkg.letter_grade(89.5));
    DBMS_OUTPUT.PUT_LINE('letter_grade(59.5)  = ' || reg_util_pkg.letter_grade(59.5));
    DBMS_OUTPUT.PUT_LINE('round_score(87.3)   = ' || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('round_score(87.2)   = ' || reg_util_pkg.round_score(87.2));
END;
/
