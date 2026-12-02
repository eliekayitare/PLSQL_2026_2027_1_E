-- ==========================================
-- FILE: 02_reg_constants_pkg.sql
-- ==========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg IS
  -- Grade boundaries (R6)
  c_grade_a CONSTANT NUMBER := 90;
  c_grade_b CONSTANT NUMBER := 80;
  c_grade_c CONSTANT NUMBER := 70;
  c_grade_d CONSTANT NUMBER := 60;
  c_pass_mark CONSTANT NUMBER := 60;
  
  -- Score rules (R5)
  c_score_min CONSTANT NUMBER := 0;
  c_score_max CONSTANT NUMBER := 100;
  c_score_round_step CONSTANT NUMBER := 0.5;
  
  -- GPA rules (R7)
  c_gpa_divisor CONSTANT NUMBER := 25;
  c_gpa_max CONSTANT NUMBER := 4.00;
  
  -- 500-level rule (R4)
  c_gpa_min_500 CONSTANT NUMBER := 3.0;
  
  -- Tuition (R10)
  c_tuition_per_credit CONSTANT NUMBER := 150000;
  
  -- Statuses
  c_status_active CONSTANT VARCHAR2(20) := 'Active';
  
  -- Log actions (R8)
  c_log_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
  c_log_enroll_rej CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_log_score CONSTANT VARCHAR2(30) := 'SCORE';
  c_log_score_rej CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_log_gpa CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/
SHOW ERRORS