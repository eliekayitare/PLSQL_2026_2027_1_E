--------------------------------------------------------------------------------
-- SCRIPT: 02_reg_constants_pkg.sql
-- PURPOSE: Phase 1 - Global constants package specification.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
-- Grade boundaries (R6)
c_grade_a_min CONSTANT NUMBER := 90;
c_grade_b_min CONSTANT NUMBER := 80;
c_grade_c_min CONSTANT NUMBER := 70;
c_grade_d_min CONSTANT NUMBER := 60;

-- Score rules (R5)
c_score_min   CONSTANT NUMBER := 0;
c_score_max   CONSTANT NUMBER := 100;
c_round_step  CONSTANT NUMBER := 0.5;

-- GPA rules (R7)
c_gpa_divisor CONSTANT NUMBER := 25;
c_gpa_max     CONSTANT NUMBER := 4.00;
c_min_gpa_500 CONSTANT NUMBER := 3.0;

-- Tuition rate per credit (R10)
c_tuition_per_credit CONSTANT NUMBER := 150000;

-- Status values
c_status_active CONSTANT VARCHAR2(20) := 'Active';

-- Log action names
c_action_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
c_action_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
c_action_score           CONSTANT VARCHAR2(30) := 'SCORE';
c_action_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
c_action_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/