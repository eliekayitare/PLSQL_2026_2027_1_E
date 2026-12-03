-- =========================================================================
-- PACKAGE: reg_constants_pkg
-- Purpose: Central repository of fixed constants for the Registrar Module
-- Public : Grade boundaries, pass mark, score range/step, GPA parameters,
--          500-level min GPA, tuition rate, statuses, and log actions
-- Author : Patrick NIYONKURU | ID: 2051SEN018
-- =========================================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg IS
    -- Letter Grade Lower Bounds (Rule R6)
c_grade_a_min  CONSTANT NUMBER := 90;
c_grade_b_min  CONSTANT NUMBER := 80;
c_grade_c_min  CONSTANT NUMBER := 70;
c_grade_d_min  CONSTANT NUMBER := 60;
c_pass_mark  CONSTANT NUMBER := 60;

-- Score Range and Rounding Step (Rule R5)
c_score_min  CONSTANT NUMBER := 0;
c_score_max  CONSTANT NUMBER := 100;
c_score_round_step CONSTANT NUMBER := 0.5;

-- GPA Parameters (Rules R4, R7)
c_gpa_divisor  CONSTANT NUMBER := 25;
c_gpa_max  CONSTANT NUMBER := 4.00;
c_min_gpa_500_level CONSTANT NUMBER := 3.00;

-- Tuition Rate (Rule R10)
c_tuition_per_credit CONSTANT NUMBER := 150000;

-- Status Values (Rules R1, R3, R10)
c_status_active  CONSTANT VARCHAR2(20) := 'Active';

-- Log Action Names (Rule R8)
c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/