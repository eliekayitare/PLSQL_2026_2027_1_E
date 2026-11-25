
-- ============================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 1: REG_CONSTANTS_PKG
--
-- PACKAGE: REG_CONSTANTS_PKG
-- PURPOSE:
-- Stores all shared fixed values used by the Registrar Module.
--
-- PUBLIC ELEMENTS:
-- 1. Grade lower boundaries (A, B, C, D)
-- 2. Passing mark
-- 3. Minimum and maximum score
-- 4. Score rounding step
-- 5. GPA divisor and maximum GPA
-- 6. Minimum GPA for 500-level courses
-- 7. Tuition per credit
-- 8. Active student and enrollment statuses
-- 9. Five registrar log action names
--
-- AUTHOR: Emerance Himbazwe
-- STUDENT ID: 28769
-- ============================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Grade lower boundaries
    c_grade_a_min CONSTANT NUMBER := 90;
    c_grade_b_min CONSTANT NUMBER := 80;
    c_grade_c_min CONSTANT NUMBER := 70;
    c_grade_d_min CONSTANT NUMBER := 60;

    -- Passing mark
    c_pass_mark CONSTANT NUMBER := 60;

    -- Score range and rounding step
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
    c_score_rounding CONSTANT NUMBER := 0.5;

    -- GPA calculation
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_gpa_max CONSTANT NUMBER := 4.00;

    -- Minimum GPA for 500-level courses
    c_500_level_min_gpa CONSTANT NUMBER := 3.00;

    -- Tuition per credit in RWF
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Student and enrollment statuses
    c_student_status_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_status_active CONSTANT VARCHAR2(20) := 'Active';

    -- Registrar log actions
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_CONSTANTS_PKG';