

-- ===========================================
-- Phase 1
-- Package : reg_constants_pkg
-- Purpose : Store all fixed Registrar Module values
-- Public  : Grade boundaries, pass mark, score
--           limits, rounding step, GPA rules,
--           tuition rate, status values and
--           log action names
--  Author: MANZI KEVIN | ID: 28242
-- ===========================================

CREATE OR REPLACE PACKAGE reg_constants_pkg AS

    -- Grade boundaries
    c_grade_a       CONSTANT NUMBER := 90;
    c_grade_b       CONSTANT NUMBER := 80;
    c_grade_c       CONSTANT NUMBER := 70;
    c_grade_d       CONSTANT NUMBER := 60;
    c_pass_mark     CONSTANT NUMBER := 60;

    -- Score rules
    c_score_min     CONSTANT NUMBER := 0;
    c_score_max     CONSTANT NUMBER := 100;
    c_round_step    CONSTANT NUMBER := 0.5;

    -- GPA rules
    c_gpa_divisor   CONSTANT NUMBER := 25;
    c_gpa_max       CONSTANT NUMBER := 4;
    c_gpa_500_min   CONSTANT NUMBER := 3.0;

    -- Tuition
    c_tuition_rate  CONSTANT NUMBER := 150000;

    -- Status values
    c_student_active    CONSTANT VARCHAR2(20) := 'Active';
    c_enrollment_active CONSTANT VARCHAR2(20) := 'Active';

    -- Log action names
    c_log_enroll         CONSTANT VARCHAR2(30) := 'ENROLL';
    c_log_enroll_rejected CONSTANT VARCHAR2(30) := 'ENROLL_REJECTED';
    c_log_score          CONSTANT VARCHAR2(30) := 'SCORE';
    c_log_score_rejected CONSTANT VARCHAR2(30) := 'SCORE_REJECTED';
    c_log_gpa_update     CONSTANT VARCHAR2(30) := 'GPA_UPDATE';

END reg_constants_pkg;
/
