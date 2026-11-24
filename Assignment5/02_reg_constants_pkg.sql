
CREATE OR REPLACE PACKAGE reg_constants_pkg AS

-- Author: Jarwin Worquie Monboe
-- Student ID: 26233
-- Assignment 5: Registrar Module 2.0

-- Grade boundaries
c_grade_a_min CONSTANT NUMBER := 90;
c_grade_b_min CONSTANT NUMBER := 80;
c_grade_c_min CONSTANT NUMBER := 70;
c_grade_d_min CONSTANT NUMBER := 60;

-- Score rules
c_pass_mark CONSTANT NUMBER := 60;
c_min_score CONSTANT NUMBER := 0;
c_max_score CONSTANT NUMBER := 100;
c_rounding_step CONSTANT NUMBER := 0.5;

-- GPA rules
c_gpa_divisor CONSTANT NUMBER := 25;
c_max_gpa CONSTANT NUMBER := 4;
c_level_500_min_gpa CONSTANT NUMBER := 3;

-- Tuition
c_tuition_per_credit CONSTANT NUMBER := 150000;

-- Status values
c_status_active CONSTANT VARCHAR2(20) := 'Active';
c_status_inactive CONSTANT VARCHAR2(20) := 'Inactive';

-- Five log action names
c_action_enroll CONSTANT VARCHAR2(30) := 'ENROLL';
c_action_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
c_action_score CONSTANT VARCHAR2(30) := 'SCORE';
c_action_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
c_action_gpa CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/
