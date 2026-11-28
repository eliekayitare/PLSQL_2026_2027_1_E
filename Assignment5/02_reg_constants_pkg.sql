-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Centralized module constants for grades, GPA, tuition, statuses, and audit actions (R1-R10)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--           c_pass_mark, c_min_score, c_max_score, c_score_step,
--           c_gpa_divisor, c_max_gpa, c_min_gpa_500, c_tuition_per_credit,
--           c_status_active, c_act_enroll, c_act_enroll_rejected,
--           c_act_score, c_act_score_rejected, c_act_gpa_update
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Grade boundaries and passing threshold (R5, R6)
    c_grade_a_min        CONSTANT NUMBER       := 90;
    c_grade_b_min        CONSTANT NUMBER       := 80;
    c_grade_c_min        CONSTANT NUMBER       := 70;
    c_grade_d_min        CONSTANT NUMBER       := 60;
    c_pass_mark          CONSTANT NUMBER       := 60;

    -- Score validation and rounding parameters (R5)
    c_min_score          CONSTANT NUMBER       := 0;
    c_max_score          CONSTANT NUMBER       := 100;
    c_score_step         CONSTANT NUMBER       := 0.5;

    -- GPA and course eligibility thresholds (R4, R7)
    c_gpa_divisor        CONSTANT NUMBER       := 25;
    c_max_gpa            CONSTANT NUMBER(3,2)  := 4.00;
    c_min_gpa_500        CONSTANT NUMBER(3,2)  := 3.00;

    -- Tuition rate (R10)
    c_tuition_per_credit CONSTANT NUMBER       := 150000;

    -- Active status value for students and enrollments (R1, R3, R10)
    c_status_active      CONSTANT VARCHAR2(20) := 'Active';

    -- Audit log action codes (R8)
    c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/