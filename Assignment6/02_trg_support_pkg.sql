--------------------------------------------------------------------------------
-- SCRIPT: 02_trg_support_pkg.sql
-- PURPOSE: Phase 1 - Error constants, standardized error raising, maintenance mode.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE trg_support_pkg AS
-- Error-code constants[cite: 21, 22]
c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
c_err_course_full        CONSTANT PLS_INTEGER := -20103;
c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

-- Public procedures and functions
PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
FUNCTION  is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
-- Private maintenance flag initialized to FALSE[cite: 22]
g_maintenance_mode BOOLEAN := FALSE;
-- Private function returning standard text for each error code[cite: 22]
FUNCTION get_error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
BEGIN
CASE p_code
WHEN c_err_invalid_student    THEN RETURN 'Invalid student data';
WHEN c_err_student_not_active THEN RETURN 'Student is not Active';
WHEN c_err_course_full        THEN RETURN 'Course is full';
WHEN c_err_invalid_score      THEN RETURN 'Invalid score value';
WHEN c_err_grade_change       THEN RETURN 'Direct grade modification is not allowed';
WHEN c_err_course_in_use      THEN RETURN 'Cannot delete course with existing enrollments';
WHEN c_err_capacity_too_low   THEN RETURN 'New capacity is below active enrollments';
WHEN c_err_maintenance_mode   THEN RETURN 'Registrar maintenance mode is active';
WHEN c_err_gpa_too_low        THEN RETURN 'Student GPA is too low for 500-level course';
ELSE RETURN 'Unknown registrar trigger error';
END CASE;
END get_error_text;

PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
v_msg VARCHAR2(2000);
BEGIN
v_msg := get_error_text(p_code);
IF p_detail IS NOT NULL THEN
v_msg := v_msg || ': ' || p_detail;
END IF;
RAISE_APPLICATION_ERROR(p_code, v_msg);
END raise_error;

PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
BEGIN
g_maintenance_mode := NVL(p_on, FALSE);
END set_maintenance_mode;

FUNCTION is_maintenance_mode RETURN BOOLEAN IS
BEGIN
RETURN g_maintenance_mode;
END is_maintenance_mode;
END trg_support_pkg;
/

-- Phase 1 Verification Block[cite: 22]
BEGIN
DBMS_OUTPUT.PUT_LINE('--- Testing trg_support_pkg.raise_error ---');
BEGIN
trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('Test 1 -> SQLCODE: ' || SQLCODE || ' | SQLERRM: ' || SQLERRM);
END;

BEGIN
trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'GPA 2.8 < 3.0');
EXCEPTION
WHEN OTHERS THEN
DBMS_OUTPUT.PUT_LINE('Test 2 -> SQLCODE: ' || SQLCODE || ' | SQLERRM: ' || SQLERRM);
END;

DBMS_OUTPUT.PUT_LINE('--- Verifying Assignment 5 reg_util_pkg ---');
DBMS_OUTPUT.PUT_LINE('Round 87.3 -> ' || reg_util_pkg.round_score(87.3));
DBMS_OUTPUT.PUT_LINE('Letter 87.5 -> ' || reg_util_pkg.letter_grade(87.5));
END;
/