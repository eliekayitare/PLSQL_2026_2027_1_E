-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module (R1-R10)
-- Public  : grade bounds, pass mark, score range and rounding step,
--           GPA divisor/max, min GPA for 500-level, restricted level,
--           tuition per credit, status value, log action names
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PACKAGE reg_constants_pkg IS
  -- R6 letter grade lower bounds
  c_grade_a   CONSTANT NUMBER := 90;
  c_grade_b   CONSTANT NUMBER := 80;
  c_grade_c   CONSTANT NUMBER := 70;
  c_grade_d   CONSTANT NUMBER := 60;
  c_pass_mark CONSTANT NUMBER := 60;

  -- R5 score range and rounding
  c_score_min  CONSTANT NUMBER := 0;
  c_score_max  CONSTANT NUMBER := 100;
  c_round_step CONSTANT NUMBER := 0.5;

  -- R7 GPA formula
  c_gpa_divisor CONSTANT NUMBER := 25;
  c_gpa_max     CONSTANT NUMBER := 4;

  -- R4 500-level courses
  c_min_gpa_500      CONSTANT NUMBER := 3.0;
  c_restricted_level CONSTANT PLS_INTEGER := 5;

  -- R10 tuition
  c_tuition_per_credit CONSTANT NUMBER := 150000;

  -- R1/R3 status value
  c_status_active CONSTANT VARCHAR2(20) := 'Active';

  -- R8 log action names
  c_act_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_act_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_act_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_act_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_act_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

SET SERVEROUTPUT ON
BEGIN
  DBMS_OUTPUT.PUT_LINE('Tuition per credit: ' || reg_constants_pkg.c_tuition_per_credit);
  DBMS_OUTPUT.PUT_LINE('Grade A from: '        || reg_constants_pkg.c_grade_a);
  DBMS_OUTPUT.PUT_LINE('Active status: '       || reg_constants_pkg.c_status_active);
END;
/