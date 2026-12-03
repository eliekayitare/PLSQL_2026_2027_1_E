SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- PACKAGE : reg_constants_pkg
-- Phase   : 1 - Shared Business Rule Constants (Assignment 5)
-- Schema  : lecturer (XEPDB1)
-- Author  : [Your Name] | ID: [Your ID]
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Student statuses
    c_status_active     CONSTANT VARCHAR2(20) := 'Active';
    c_status_inactive   CONSTANT VARCHAR2(20) := 'Inactive';
    c_status_suspended  CONSTANT VARCHAR2(20) := 'Suspended';
    c_status_graduated  CONSTANT VARCHAR2(20) := 'Graduated';

    -- Grade boundaries
    c_grade_a           CONSTANT NUMBER := 90;
    c_grade_b           CONSTANT NUMBER := 80;
    c_grade_c           CONSTANT NUMBER := 70;
    c_grade_d           CONSTANT NUMBER := 60;

    -- GPA and rounding rules
    c_max_gpa           CONSTANT NUMBER := 4.00;
    c_gpa_divisor       CONSTANT NUMBER := 25;
    c_min_gpa_500       CONSTANT NUMBER := 3.00;

    -- Tuition rate
    c_tuition_per_credit CONSTANT NUMBER := 150000;
END reg_constants_pkg;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('Grade A boundary: ' || reg_constants_pkg.c_grade_a);
    DBMS_OUTPUT.PUT_LINE('Tuition per credit: ' || reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE('Active Status: ' || reg_constants_pkg.c_status_active);
END;
/