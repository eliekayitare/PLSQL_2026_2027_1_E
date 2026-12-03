-- =========================================================================
-- PACKAGE: trg_support_pkg
-- Purpose: Centralized error code constants, standardized error raising,
--          and maintenance mode state management (Rule R10)
-- Author : Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

CREATE OR REPLACE PACKAGE trg_support_pkg IS
-- Rule Error Code Constants
c_err_invalid_student CONSTANT PLS_INTEGER := -20101;
c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
c_err_course_full  CONSTANT PLS_INTEGER := -20103;
c_err_invalid_score CONSTANT PLS_INTEGER := -20104;
c_err_grade_change  CONSTANT PLS_INTEGER := -20105;
c_err_course_in_use CONSTANT PLS_INTEGER := -20106;
c_err_capacity_too_low CONSTANT PLS_INTEGER := -20107;
c_err_maintenance_mode CONSTANT PLS_INTEGER := -20108;
c_err_gpa_too_low  CONSTANT PLS_INTEGER := -20109;

PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS
g_maintenance_mode BOOLEAN := FALSE;

-- Private function returning standard message text for each error code
FUNCTION get_error_message(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
BEGIN
RETURN CASE p_code
WHEN c_err_invalid_student THEN 'Invalid student details or email format'
WHEN c_err_student_not_active THEN 'Student is not Active'
WHEN c_err_course_full THEN 'Course is full'
WHEN c_err_invalid_score THEN 'Score must be between 0 and 100'
WHEN c_err_grade_change THEN 'Grade cannot be changed directly without score change'
WHEN c_err_course_in_use THEN 'Course still has active enrollments and cannot be deleted'
WHEN c_err_capacity_too_low THEN 'Max students cannot be set below current active enrollments'
WHEN c_err_maintenance_mode THEN 'System is in maintenance mode; all enrollment modifications are blocked'
WHEN c_err_gpa_too_low THEN 'GPA too low for 500-level course (minimum 3.0 required)'
ELSE 'Unknown registrar error'
END;
END get_error_message;

-- Public procedure to raise application error with formatted detail
PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
v_msg VARCHAR2(500);
BEGIN
v_msg := get_error_message(p_code);
IF p_detail IS NOT NULL THEN
v_msg := v_msg || ': ' || p_detail;
END IF;
RAISE_APPLICATION_ERROR(p_code, v_msg);
END raise_error;

-- Public procedure to toggle maintenance mode
PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
BEGIN
g_maintenance_mode := p_on;
IF g_maintenance_mode THEN
DBMS_OUTPUT.PUT_LINE('*** SYSTEM MAINTENANCE MODE ENABLED ***');
ELSE
DBMS_OUTPUT.PUT_LINE('*** SYSTEM MAINTENANCE MODE DISABLED ***');
END IF;
END set_maintenance_mode;

-- Public function to query maintenance mode status
FUNCTION is_maintenance_mode RETURN BOOLEAN IS
BEGIN
RETURN g_maintenance_mode;
END is_maintenance_mode;

END trg_support_pkg;
/

-- Test block for trg_support_pkg
DECLARE
v_code NUMBER;
v_msg  VARCHAR2(200);
BEGIN
-- Test raise_error trapping
BEGIN
trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
EXCEPTION
WHEN OTHERS THEN
v_code := SQLCODE;
v_msg := SQLERRM;
DBMS_OUTPUT.PUT_LINE('Caught Expected Error -> SQLCODE: ' || v_code || ' | SQLERRM: ' || v_msg);
END;

-- Test Assignment 5 package functions integration
DBMS_OUTPUT.PUT_LINE('Test Round Score (87.3): ' || reg_util_pkg.round_score(87.3));
DBMS_OUTPUT.PUT_LINE('Test Letter Grade (87.3): ' || reg_util_pkg.letter_grade(87.3));
END;
/