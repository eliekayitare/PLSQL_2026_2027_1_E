-- ===========================================
-- PACKAGE : reg_constants_pkg (specification only)
-- Purpose : every fixed value of the Registrar Module, defined once
-- Public  : c_grade_a_min..c_grade_d_min, c_pass_mark, c_score_min,
--           c_score_max, c_round_step, c_gpa_divisor, c_gpa_max,
--           c_min_gpa_500, c_advanced_level, c_tuition_per_credit,
--           c_stu_active, c_enr_active, c_act_* (5 log actions)
-- Author  : Marwan Essameldin | ID: 28860
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
  -- Grade boundaries (R6)
  c_grade_a_min  CONSTANT NUMBER := 90;
  c_grade_b_min  CONSTANT NUMBER := 80;
  c_grade_c_min  CONSTANT NUMBER := 70;
  c_grade_d_min  CONSTANT NUMBER := 60;
  c_pass_mark    CONSTANT NUMBER := 60;
  -- Score range and rounding (R5)
  c_score_min    CONSTANT NUMBER := 0;
  c_score_max    CONSTANT NUMBER := 100;
  c_round_step   CONSTANT NUMBER := 0.5;
  -- GPA (R7, R4)
  c_gpa_divisor  CONSTANT NUMBER := 25;
  c_gpa_max      CONSTANT NUMBER := 4;
  c_min_gpa_500  CONSTANT NUMBER := 3.0;
  c_advanced_level CONSTANT NUMBER := 500;   -- course number from which R4 applies
  -- Tuition (R10)
  c_tuition_per_credit CONSTANT NUMBER := 150000;
  -- Status values (R1, R3)
  c_stu_active   CONSTANT VARCHAR2(20) := 'Active';
  c_enr_active   CONSTANT VARCHAR2(20) := 'Active';
  -- Log actions (R8)
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/
SHOW ERRORS
