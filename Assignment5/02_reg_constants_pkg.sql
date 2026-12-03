-- ============================================================================
-- PACKAGE : reg_constants_pkg (Specification Only)
-- PURPOSE : Centralized business rule constants for Registrar Module 2.0 (R1-R10)
-- PUBLIC  : c_grade_a, c_grade_b, c_grade_c, c_grade_d, c_pass_mark,
--           c_min_score, c_max_score, c_score_step,
--           c_gpa_divisor, c_max_gpa, c_min_500_gpa, c_tuition_per_credit,
--           c_status_active, c_act_enroll, c_act_enroll_rej,
--           c_act_score, c_act_score_rej, c_act_gpa_upd
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg IS

    -- Letter grade lower boundaries (Rule R6)
    c_grade_a            CONSTANT NUMBER := 90;
    c_grade_b            CONSTANT NUMBER := 80;
    c_grade_c            CONSTANT NUMBER := 70;
    c_grade_d            CONSTANT NUMBER := 60;
    c_pass_mark          CONSTANT NUMBER := 60;

    -- Score validation and rounding parameters (Rule R5)
    c_min_score          CONSTANT NUMBER := 0;
    c_max_score          CONSTANT NUMBER := 100;
    c_score_step         CONSTANT NUMBER := 0.5;

    -- GPA calculation and 500-level prerequisite constants (Rules R4, R7)
    c_gpa_divisor        CONSTANT NUMBER := 25;
    c_max_gpa            CONSTANT NUMBER := 4.00;
    c_min_500_gpa        CONSTANT NUMBER := 3.0;

    -- Tuition billing rate in RWF per credit (Rule R10)
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Student and enrollment status values (Rules R1, R3, R10)
    c_status_active      CONSTANT VARCHAR2(20) := 'Active';

    -- Audit log action codes (Rule R8)
    c_act_enroll         CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rej     CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score          CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rej      CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_upd        CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/