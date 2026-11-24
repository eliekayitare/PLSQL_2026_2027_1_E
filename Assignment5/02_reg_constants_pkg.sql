-- 02_reg_constants_pkg.sql
-- PACKAGE: reg_constants_pkg
-- Purpose: Central constants for grading, GPA, tuition, statuses, and log actions
-- Public: All c_* constants
-- Author: Gisele Ihimbazwe  ID: 28390

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Letter grade lower bounds (Rule R6)
    c_grade_a_min        CONSTANT NUMBER := 90;
    c_grade_b_min        CONSTANT NUMBER := 80;
    c_grade_c_min        CONSTANT NUMBER := 70;
    c_grade_d_min        CONSTANT NUMBER := 60;
    c_pass_mark          CONSTANT NUMBER := 60;

    -- Score range and rounding (Rule R5)
    c_score_min          CONSTANT NUMBER := 0;
    c_score_max          CONSTANT NUMBER := 100;
    c_score_round_step   CONSTANT NUMBER := 0.5;

    -- GPA rules (Rule R4 & Rule R7)
    c_gpa_divisor        CONSTANT NUMBER := 25;
    c_gpa_max            CONSTANT NUMBER := 4.00;
    c_min_gpa_500_level  CONSTANT NUMBER := 3.0;

    -- Tuition rate (Rule R10)
    c_tuition_per_credit CONSTANT NUMBER := 150000;

    -- Status values
    c_status_active      CONSTANT VARCHAR2(20) := 'Active';

    -- Log action names (Phase 0.1 & Rule R8)
    c_act_enroll         CONSTANT VARCHAR2(30) := 'ENROLL';
    c_act_enroll_rej     CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_act_score          CONSTANT VARCHAR2(30) := 'SCORE';
    c_act_score_rej      CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_act_gpa_update     CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/