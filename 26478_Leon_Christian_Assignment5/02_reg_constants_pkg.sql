-- ============================================================================
-- PHASE 1: Constants Package
-- Student: Leon Christian | ID: 26478
-- Assignment 5: Registrar Module 2.0 – Packages
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE SPECIFICATION: reg_constants_pkg
-- Purpose: Central repository for all fixed values used by the registrar module.
-- Public : All constants listed below (c_ prefix convention).
-- Note   : This package has NO BODY because it contains only constant declarations.
--          Oracle does not require a body for packages with no executable code.
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg IS
    -- Grade boundaries (Rule R6)
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_grade_d_min CONSTANT NUMBER := 60;
    
    -- Pass mark and score range (Rule R5)
    c_pass_mark     CONSTANT NUMBER := 50;
    c_score_min     CONSTANT NUMBER := 0;
    c_score_max     CONSTANT NUMBER := 100;
    c_round_step    CONSTANT NUMBER := 0.5;
    
    -- GPA formula (Rule R7)
    c_gpa_divisor   CONSTANT NUMBER := 25;
    c_gpa_max       CONSTANT NUMBER := 4.00;
    
    -- 500-level course requirement (Rule R4)
    c_min_gpa_500   CONSTANT NUMBER := 3.0;
    
    -- Tuition rate (Rule R10)
    c_tuition_per_credit CONSTANT NUMBER := 150000;
    
    -- Status values (Rules R1, R2)
    c_status_active      CONSTANT VARCHAR2(10) := 'Active';
    c_status_inactive    CONSTANT VARCHAR2(10) := 'Inactive';
    c_status_suspended   CONSTANT VARCHAR2(10) := 'Suspended';
    c_status_graduated   CONSTANT VARCHAR2(10) := 'Graduated';
    c_status_dropped     CONSTANT VARCHAR2(10) := 'Dropped';
    
    -- Log action names (Rule R8)
    c_action_enroll         CONSTANT VARCHAR2(20) := 'ENROLL';
    c_action_enroll_rej     CONSTANT VARCHAR2(20) := 'ENROLL_REJECTED';
    c_action_score          CONSTANT VARCHAR2(20) := 'SCORE';
    c_action_score_rej      CONSTANT VARCHAR2(20) := 'SCORE_REJECTED';
    c_action_gpa_update     CONSTANT VARCHAR2(20) := 'GPA_UPDATE';
END reg_constants_pkg;
/

-- ===========================================
-- VERIFICATION QUERY
-- Proves public constants are accessible from PL/SQL.
-- ===========================================
BEGIN
    DBMS_OUTPUT.PUT_LINE('grade_a_min=' || reg_constants_pkg.c_grade_a_min);
    DBMS_OUTPUT.PUT_LINE('gpa_divisor=' || reg_constants_pkg.c_gpa_divisor);
    DBMS_OUTPUT.PUT_LINE('tuition_rate=' || reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE('active_status=' || reg_constants_pkg.c_status_active);
    DBMS_OUTPUT.PUT_LINE('enroll_action=' || reg_constants_pkg.c_action_enroll);
END;
/