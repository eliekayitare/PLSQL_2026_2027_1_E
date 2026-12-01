-- PACKAGE: reg_constants_pkg
-- Purpose: Central fixed values for Registrar Module 2.0.
-- Public: grade bounds, score rules, GPA rules, tuition, statuses, log actions.
-- Author: Mugabe Alexis | ID: 20251SEN154
CREATE OR REPLACE PACKAGE reg_constants_pkg IS
  c_grade_a NUMBER CONSTANT := 90;
  c_grade_b NUMBER CONSTANT := 80;
  c_grade_c NUMBER CONSTANT := 70;
  c_grade_d NUMBER CONSTANT := 60;
  c_pass_mark NUMBER CONSTANT := 60;
  c_score_min NUMBER CONSTANT := 0;
  c_score_max NUMBER CONSTANT := 100;
  c_round_step NUMBER CONSTANT := 0.5;
  c_gpa_divisor NUMBER CONSTANT := 25;
  c_gpa_max NUMBER CONSTANT := 4;
  c_500_level_min_gpa NUMBER CONSTANT := 3.0;
  c_tuition_per_credit NUMBER CONSTANT := 150000;
  c_student_active VARCHAR2(20) CONSTANT := 'Active';
  c_enrollment_active VARCHAR2(20) CONSTANT := 'Active';
  c_log_enroll VARCHAR2(30) CONSTANT := 'ENROLL';
  c_log_enroll_rejected VARCHAR2(30) CONSTANT := 'ENROLL_REJECTED';
  c_log_score VARCHAR2(30) CONSTANT := 'SCORE';
  c_log_score_rejected VARCHAR2(30) CONSTANT := 'SCORE_REJECTED';
  c_log_gpa_update VARCHAR2(30) CONSTANT := 'GPA_UPDATE';
END reg_constants_pkg;
/
-- Specification-only package: changing a constant requires recompilation of dependent code.
