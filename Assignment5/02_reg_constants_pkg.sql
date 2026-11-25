-- ============================================================================
-- File: 02_reg_constants_pkg.sql
-- Phase 1: reg_constants_pkg Specification Only (INSY 8311 - Assignment 5)
--
-- PACKAGE: reg_constants_pkg
-- Purpose: Centralize all fixed business rule constants for the Registrar Module
-- Public:  c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min,
--          c_pass_mark, c_score_min, c_score_max, c_score_step,
--          c_gpa_divisor, c_gpa_max, c_min_gpa_500_level, c_tuition_per_credit,
--          c_status_active, c_action_enroll, c_action_enroll_rejected,
--          c_action_score, c_action_score_rejected, c_action_gpa_update
-- Author:  Diamant Anthony Ondo Abessolo | ID: 26237
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS
    -- Letter grade lower bounds (Rule R6)
    c_grade_a_min        CONSTANT NUMBER       := 90;
    c_grade_b_min        CONSTANT NUMBER       := 80;
    c_grade_c_min        CONSTANT NUMBER       := 70;
    c_grade_d_min        CONSTANT NUMBER       := 60;

    -- Pass mark and score validation/rounding constants (Rule R5, R6)
    c_pass_mark          CONSTANT NUMBER       := 60;
    c_score_min          CONSTANT NUMBER       := 0;
    c_score_max          CONSTANT NUMBER       := 100;
    c_score_step         CONSTANT NUMBER       := 0.5;

    -- GPA calculation and 500-level course eligibility constants (Rules R4, R7)
    c_gpa_divisor        CONSTANT NUMBER       := 25;
    c_gpa_max            CONSTANT NUMBER       := 4;
    c_min_gpa_500_level  CONSTANT NUMBER       := 3.0;

    -- Tuition rate constant (Rule R10)
    c_tuition_per_credit CONSTANT NUMBER       := 150000;

    -- Status constant (Rules R1, R3, R10)
    c_status_active      CONSTANT VARCHAR2(20) := 'Active';

    -- Registrar log action constants (Rule R8)
    c_action_enroll          CONSTANT VARCHAR2(30) := 'ENROLL';
    c_action_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_action_score           CONSTANT VARCHAR2(30) := 'SCORE';
    c_action_score_rejected  CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_action_gpa_update      CONSTANT VARCHAR2(30) := 'GPA_UPDATE';
END reg_constants_pkg;
/