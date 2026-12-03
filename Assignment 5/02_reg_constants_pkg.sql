
SET SERVEROUTPUT ON;

PROMPT =====================================================
PROMPT ASSIGNMENT 5 - PHASE 1
PROMPT REG_CONSTANTS_PKG
PROMPT =====================================================

-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Centralize Registrar Module fixed values
-- Public : Grade, score, GPA, tuition, status and log constants
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Grade thresholds (R6)
    c_grade_a CONSTANT NUMBER := 90;
    c_grade_b CONSTANT NUMBER := 80;
    c_grade_c CONSTANT NUMBER := 70;
    c_grade_d CONSTANT NUMBER := 60;
    c_pass_mark CONSTANT NUMBER := 60;

    -- Score range and rounding (R5)
    c_min_score CONSTANT NUMBER := 0;
    c_max_score CONSTANT NUMBER := 100;
    c_round_step CONSTANT NUMBER := 0.5;

    -- GPA calculation (R7)
    c_gpa_divisor CONSTANT NUMBER := 25;
    c_max_gpa CONSTANT NUMBER := 4;
    c_min_gpa_500 CONSTANT NUMBER := 3;

    -- Tuition (R10)
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Status values (R1, R3)
    c_student_active CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- Registrar log actions (R8)
    c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/

PROMPT
PROMPT --- PACKAGE STATUS ---

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_CONSTANTS_PKG'
ORDER BY object_type;

PROMPT
PROMPT --- COMPILATION ERRORS ---

SELECT line, position, text
FROM user_errors
WHERE name = 'REG_CONSTANTS_PKG'
ORDER BY sequence;

PROMPT
PROMPT --- PACKAGE SPECIFICATION SOURCE ---

SELECT line, text
FROM user_source
WHERE name = 'REG_CONSTANTS_PKG'
AND type = 'PACKAGE'
ORDER BY line;

PROMPT
PROMPT =====================================================
PROMPT PHASE 1 FINISHED
PROMPT =====================================================
