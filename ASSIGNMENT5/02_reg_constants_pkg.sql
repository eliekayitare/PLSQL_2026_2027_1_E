-- =====================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 1: CONSTANTS PACKAGE
-- Package: REG_CONSTANTS_PKG
-- Purpose: Store fixed values used by the registrar module
-- Author: [UMUTONIWASE Sonia]
-- Student ID: [20251IMA013]
-- =====================================================

1,REG_CONSTANTS_PKG

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Grade boundaries
    c_grade_a CONSTANT NUMBER := 90;
    c_grade_b CONSTANT NUMBER := 80;
    c_grade_c CONSTANT NUMBER := 70;
    c_grade_d CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;

    -- Score values
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_round_step CONSTANT NUMBER := 0.5;

    -- GPA values
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4;
    c_min_gpa_500 CONSTANT NUMBER := 3.0;

    -- Tuition
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Status values
    c_student_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- Log action names
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/ 

-- This package stores fixed values used in the Registrar Module.
-- It includes grade boundaries, score limits, GPA values,
-- tuition fees, student statuses and log action names.
-- Other packages can reuse these constants instead of
-- declaring the same values again.
-- No package body is needed because this package only
-- contains constant declarations and no executable code. 

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_CONSTANTS_PKG';
 -- Question Summary:
-- This package stores fixed values used in the Registrar Module.
-- It includes grade boundaries, score limits, GPA values,
-- tuition fees, student statuses and log action names.
-- Other packages can reuse these constants instead of
-- declaring the same values again.
-- No package body is needed because this package only
-- contains constant declarations and no executable code.

