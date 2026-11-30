-- Assignment 5 
-- Phase 1: reg_constants_pkg (specification only)
-- =====================================================================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module, defined once(R4,R5,R6,R7,R8,R10)
-- Public  : grade bounds, pass mark, score range and step, GPA divisor
--           and maximum, minimum GPA for 500-level courses, tuition per
--           credit, status values, log action names
-- Author  : [kayitesi costah] | ID: [20251SEN112]
-- =====================================================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE PACKAGE reg_constants_pkg AS
  c_grade_a_min        CONSTANT NUMBER := 90;
  c_grade_b_min        CONSTANT NUMBER := 80;
  c_grade_c_min        CONSTANT NUMBER := 70;
  c_grade_d_min        CONSTANT NUMBER := 60;
  c_pass_mark          CONSTANT NUMBER := 60;
  c_score_min          CONSTANT NUMBER := 0;
  c_score_max          CONSTANT NUMBER := 100;
  c_score_step         CONSTANT NUMBER := 0.5;
  c_gpa_divisor        CONSTANT NUMBER := 25;
  c_gpa_max            CONSTANT NUMBER := 4;
  c_gpa_decimals       CONSTANT PLS_INTEGER := 2;
  c_min_gpa_advanced   CONSTANT NUMBER := 3.0;
  c_advanced_level     CONSTANT PLS_INTEGER := 500;
  c_tuition_per_credit CONSTANT NUMBER := 150000;
  c_student_active     CONSTANT VARCHAR2(10) := 'Active';
  c_enrollment_active  CONSTANT VARCHAR2(10) := 'Active';
  c_log_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
  c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
  c_log_score           CONSTANT VARCHAR2(30) := 'SCORE';
  c_log_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
  c_log_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/

SHOW ERRORS