-- ===========================================
-- PACKAGE: reg_constants_pkg
-- Purpose: Store fixed values
-- Public: All constants below
-- Author: Joshua Hirwa
-- ID: 28324
-- ===========================================

SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Grade boundaries
    c_grade_a CONSTANT NUMBER := 90;
    c_grade_b CONSTANT NUMBER := 80;
    c_grade_c CONSTANT NUMBER := 70;
    c_grade_d CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;

    -- Score rules
    c_min_score CONSTANT NUMBER := 0;
    c_max_score CONSTANT NUMBER := 100;
    c_rounding_step CONSTANT NUMBER := 0.5;

    -- GPA rules
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_max_gpa CONSTANT NUMBER := 4;
    c_min_gpa_500 CONSTANT NUMBER := 3.0;
    c_advanced_level CONSTANT NUMBER := 500;

    -- Tuition fee
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Status values
    c_student_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- Log actions
    c_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

SHOW ERRORS PACKAGE reg_constants_pkg;



-- Test the constants package
BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade A: ' ||
        reg_constants_pkg.c_grade_a);

    DBMS_OUTPUT.PUT_LINE('Pass mark: ' ||
        reg_constants_pkg.c_pass_mark);

    DBMS_OUTPUT.PUT_LINE('Maximum GPA: ' ||
        reg_constants_pkg.c_max_gpa);

    DBMS_OUTPUT.PUT_LINE('Minimum GPA for 500-level: ' ||
        reg_constants_pkg.c_min_gpa_500);

    DBMS_OUTPUT.PUT_LINE('Tuition per credit: ' ||
        reg_constants_pkg.c_tuition_per_credit);

    DBMS_OUTPUT.PUT_LINE('Student status: ' ||
        reg_constants_pkg.c_student_active);

    DBMS_OUTPUT.PUT_LINE('Log action: ' ||
        reg_constants_pkg.c_enroll);
END;
/