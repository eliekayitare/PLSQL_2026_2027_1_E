-- ============================================================================
-- PACKAGE: reg_constants_pkg
-- Purpose: Central constants for grading, GPA, tuition, statuses, and audit logging (R1-R10)
-- Public : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--          c_pass_mark, c_min_score, c_max_score, c_score_step,
--          c_gpa_divisor, c_max_gpa, c_min_gpa_500, c_level_500_min,
--          c_tuition_per_credit, c_status_active,
--          c_log_enroll, c_log_enroll_rejected, c_log_score,
--          c_log_score_rejected, c_log_gpa_update
-- Author : Izere Umwali Christa | ID: 28285
-- ============================================================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Letter grade boundaries & pass mark (Rule R6)
    c_grade_a_min         CONSTANT NUMBER       := 90;
    c_grade_b_min         CONSTANT NUMBER       := 80;
    c_grade_c_min         CONSTANT NUMBER       := 70;
    c_grade_d_min         CONSTANT NUMBER       := 60;
    c_pass_mark           CONSTANT NUMBER       := 60;

    -- Score validation & rounding (Rule R5)
    c_min_score           CONSTANT NUMBER       := 0;
    c_max_score           CONSTANT NUMBER       := 100;
    c_score_step          CONSTANT NUMBER       := 0.5;

    -- GPA calculation & 500-level eligibility (Rules R4, R7)
    c_gpa_divisor         CONSTANT NUMBER       := 25;
    c_max_gpa             CONSTANT NUMBER       := 4;
    c_min_gpa_500         CONSTANT NUMBER       := 3.0;
    c_level_500_min       CONSTANT NUMBER       := 500;

    -- Tuition rate per credit (Rule R10)
    c_tuition_per_credit  CONSTANT NUMBER       := 150000;

    -- Active status value (Rules R1, R3, R10)
    c_status_active       CONSTANT VARCHAR2(20) := 'Active';

    -- Registrar log actions (Rule R8)
    c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/