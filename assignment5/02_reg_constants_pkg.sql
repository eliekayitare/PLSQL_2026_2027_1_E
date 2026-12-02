-- ===================================================
-- PACKAGE : 02_reg_constants_pkg
-- Purpose : Holds all fixed values, grade boundaries, score limits, 
-- GPA settings, tuition rates, statuses, and log actions (Rules R4-R10)
-- Public  : All constant variables starting with $c_
-- Author  : BYIRINGIRO FRED   ID: 20251IMA024
-- ===================================================
-- phase 1: reg_constants_pkg specification
create or replace package reg_constants_pkg is

  -- grade lower bounds (rule r6)

  c_grade_a_min constant number := 90;
  c_grade_b_min constant number := 80;
  c_grade_c_min constant number := 70;
  c_grade_d_min constant number := 60;
  
  -- pass mark & score range (rule r5)

  c_pass_mark   constant number := 60;
  c_score_min   constant number := 0;
  c_score_max   constant number := 100;
  c_round_step  constant number := 0.5;
  
  -- gpa settings (rule r4, r7)

  c_gpa_divisor constant number := 25;
  c_gpa_max     constant number := 4.00;
  c_gpa_min_500 constant number := 3.0;
  
  -- tuition rate (rule r10)

  c_tuition_per_credit constant number := 150000;
  
  -- status values

  c_status_active      constant varchar2(20) := 'Active';
  
  -- log action names (rule r8)

  c_log_enroll         constant varchar2(30) := 'ENROLL';
  c_log_enroll_rej     constant varchar2(30) := 'ENROLL_REJECTED';
  c_log_score          constant varchar2(30) := 'SCORE';
  c_log_score_rej      constant varchar2(30) := 'SCORE_REJECTED';
  c_log_gpa_update     constant varchar2(30) := 'GPA_UPDATE';
end reg_constants_pkg;
/
