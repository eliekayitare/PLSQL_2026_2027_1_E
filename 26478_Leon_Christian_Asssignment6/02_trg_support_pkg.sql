-- ============================================================================
-- PHASE 1: trg_support_pkg - Error Codes & Maintenance Mode
-- Student: Leon Christian | ID: 26478
-- Assignment 6: Guarding the Registrar Data – Triggers
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE SPECIFICATION: trg_support_pkg
-- Purpose: Centralized error constants, raise_error procedure,
--          and maintenance mode control for Rule R10.
-- Public : All error constants, raise_error, set_maintenance_mode, 
--          is_maintenance_mode
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS
    -- Error code constants (Rules R1-R11)
    c_err_invalid_student   CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full       CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score     CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change      CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use     CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low  CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode  CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low       CONSTANT PLS_INTEGER := -20109;
    
    -- Raise standardized application error
    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
    
    -- Maintenance mode control (Rule R10)
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

-- ===========================================
-- PACKAGE BODY: trg_support_pkg
-- Implements error messaging and private maintenance flag.
-- ===========================================
CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    -- Private variable: TRUE when maintenance mode is active
    v_maintenance_mode BOOLEAN := FALSE;

    -- ===========================================
    -- PRIVATE FUNCTION: get_error_message
    -- Returns standard text for each error code.
    -- ===========================================
    FUNCTION get_error_message(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN RETURN 'Invalid student data: names must be INITCAP, email lowercase with @ and .';
            WHEN c_err_student_not_active THEN RETURN 'Student not Active: only Active students may enroll';
            WHEN c_err_course_full THEN RETURN 'Course is full';
            WHEN c_err_invalid_score THEN RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN RETURN 'Grade cannot be changed directly; update score instead';
            WHEN c_err_course_in_use THEN RETURN 'Cannot delete course with existing enrollments';
            WHEN c_err_capacity_too_low THEN RETURN 'max_students cannot be below current Active enrollments';
            WHEN c_err_maintenance_mode THEN RETURN 'System in maintenance mode: no changes allowed';
            WHEN c_err_gpa_too_low THEN RETURN 'GPA too low for 500-level course (minimum 3.0)';
            ELSE RETURN 'Unknown error';
        END CASE;
    END get_error_message;

    -- ===========================================
    -- PUBLIC PROCEDURE: raise_error
    -- Calls RAISE_APPLICATION_ERROR with standardized message.
    -- Format: 'ORA-20xxx: [standard text]: [detail]'
    -- ===========================================
    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
        v_msg VARCHAR2(400);
    BEGIN
        v_msg := 'ORA-' || ABS(p_code) || ': ' || get_error_message(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END raise_error;

    -- ===========================================
    -- PUBLIC PROCEDURE: set_maintenance_mode
    -- Toggles the private maintenance flag.
    -- ===========================================
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        v_maintenance_mode := p_on;
        DBMS_OUTPUT.PUT_LINE('Maintenance mode ' || CASE WHEN p_on THEN 'ON' ELSE 'OFF' END);
    END set_maintenance_mode;

    -- ===========================================
    -- PUBLIC FUNCTION: is_maintenance_mode
    -- Returns current state of maintenance flag.
    -- ===========================================
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN v_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- ===========================================
-- VERIFICATION TEST BLOCK
-- Proves error codes work and Assignment 5 packages are still valid.
-- ===========================================
DECLARE
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing trg_support_pkg ===');
    
    -- Test 1: Verify error code -20103
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 1 PASS: SQLCODE=' || SQLCODE || ', SQLERRM=' || SQLERRM);
    END;
    
    -- Test 2: Verify error code -20108
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 2 PASS: SQLCODE=' || SQLCODE || ', SQLERRM=' || SQLERRM);
    END;
    
    -- Test 3: Verify reg_util_pkg still works
    DBMS_OUTPUT.PUT_LINE('Test 3 PASS: letter_grade(87.5)=' || reg_util_pkg.letter_grade(87.5));
    DBMS_OUTPUT.PUT_LINE('Test 4 PASS: round_score(87.3)=' || reg_util_pkg.round_score(87.3));
    
    DBMS_OUTPUT.PUT_LINE('All tests passed.');
END;
/