
-- =========================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : Central constants for Registrar Module 2.0
-- Public  : Grade boundaries, score rules, GPA rules,
--           tuition rate, status and log action constants
-- Author  : Muhirwa Cyusa Brillant | ID: 29609
-- =========================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    c_grade_a          CONSTANT NUMBER := 90;
    c_grade_b          CONSTANT NUMBER := 80;
    c_grade_c          CONSTANT NUMBER := 70;
    c_grade_d          CONSTANT NUMBER := 60;
    c_pass_mark        CONSTANT NUMBER := 60;

    c_score_min        CONSTANT NUMBER := 0;
    c_score_max        CONSTANT NUMBER := 100;
    c_rounding_step    CONSTANT NUMBER := 0.5;

    c_gpa_divisor      CONSTANT NUMBER := 25;
    c_gpa_max          CONSTANT NUMBER := 4.00;
    c_min_gpa_500      CONSTANT NUMBER := 3.0;

   
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    c_active_status    CONSTANT VARCHAR2(10) := 'Active';

    
    c_action_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_action_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_action_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_action_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_action_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/
