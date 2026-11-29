-- ============================================================================
-- File:   02_trg_support_pkg.sql
-- Phase:  Phase 1 - trg_support_pkg, Error Codes and Maintenance Mode
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Dukuze Hubert Tobi| ID: 29673
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Package Specification
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error-code constants mapped to Rules R1 - R11
    c_err_invalid_student   CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full       CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score     CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change      CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use     CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low  CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode  CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low       CONSTANT PLS_INTEGER := -20109;

    -- Standard error-raising procedure used by all triggers
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Maintenance mode controls (Rule R10)
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

-- ----------------------------------------------------------------------------
-- Package Body
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private state variable for maintenance mode, initialized to FALSE
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private function returning standard error text for each code
    FUNCTION get_error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student    THEN RETURN 'Invalid student data';
            WHEN c_err_student_not_active THEN RETURN 'Student is not active';
            WHEN c_err_course_full        THEN RETURN 'Course is full';
            WHEN c_err_invalid_score      THEN RETURN 'Invalid score';
            WHEN c_err_grade_change       THEN RETURN 'Direct grade modification not allowed';
            WHEN c_err_course_in_use      THEN RETURN 'Course has existing enrollments';
            WHEN c_err_capacity_too_low   THEN RETURN 'Capacity cannot be lower than active enrollments';
            WHEN c_err_maintenance_mode   THEN RETURN 'System is in maintenance mode';
            WHEN c_err_gpa_too_low        THEN RETURN 'GPA too low for 500-level course';
            ELSE RETURN 'Registrar rule violation';
        END CASE;
    END get_error_text;

    -- Raises formatted application error with optional detail
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_msg VARCHAR2(512);
    BEGIN
        v_msg := get_error_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END raise_error;

    -- Toggles maintenance mode on or off
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    -- Returns current maintenance mode status
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- ----------------------------------------------------------------------------
-- Verification Test Block (Phase 1 Requirement)
-- ----------------------------------------------------------------------------
SET SERVEROUTPUT ON;

DECLARE
    v_rounded NUMBER;
    v_grade   VARCHAR2(2);
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Testing trg_support_pkg.raise_error ---');

    -- Test 1: c_err_course_full (-20103)
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLCODE: ' || SQLCODE || ' (Expected: ' || trg_support_pkg.c_err_course_full || ')');
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLERRM: ' || SQLERRM);
    END;

    -- Test 2: c_err_gpa_too_low (-20109)
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA 2.75 is below required 3.00'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLCODE: ' || SQLCODE || ' (Expected: ' || trg_support_pkg.c_err_gpa_too_low || ')');
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLERRM: ' || SQLERRM);
    END;

    -- Test 3: Maintenance mode toggle
    DBMS_OUTPUT.PUT_LINE('--- Testing Maintenance Mode ---');
    DBMS_OUTPUT.PUT_LINE('Initial mode: ' || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After ON:     ' || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After OFF:    ' || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);

    -- Test 4: Verify Assignment 5 reg_util_pkg functions
    DBMS_OUTPUT.PUT_LINE('--- Testing Assignment 5 reg_util_pkg ---');
    v_rounded := reg_util_pkg.round_score(87.3);
    v_grade   := reg_util_pkg.letter_grade(v_rounded);
    DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || v_rounded || ' -> letter_grade = ' || v_grade);

    v_rounded := reg_util_pkg.round_score(59.6);
    v_grade   := reg_util_pkg.letter_grade(v_rounded);
    DBMS_OUTPUT.PUT_LINE('round_score(59.6) = ' || v_rounded || ' -> letter_grade = ' || v_grade);
END;
/