/*
  --Author:UMUTONIWASE Joyeuse | ID: 28817
    Assignment 5: Registrar Module 2.0
    Phase 1: Constants Package

    Purpose:
    Store shared business-rule values used by other packages.
*/

create or replace package reg_constants_pkg as

    -- Grade thresholds
    c_grade_a_min constant number := 90;
    c_grade_b_min constant number := 80;
    c_grade_c_min constant number := 70;
    c_grade_d_min constant number := 60;
    c_pass_mark constant number := 60;

    -- Score rules
    c_score_min constant number := 0;
    c_score_max constant number := 100;
    c_score_rounding_step constant number := 0.5;

    -- GPA rules
    c_gpa_divisor constant number := 25;
    c_gpa_max constant number := 4.0;
    c_min_gpa_500_level constant number := 3.0;

    -- Tuition
    c_tuition_per_credit constant number := 150000;

    -- Status values
    c_student_active_status constant varchar2(20) := 'Active';
    c_enrollment_active_status constant varchar2(20) := 'Active';

    -- Log action values
    c_log_enroll constant varchar2(30) := 'ENROLL';
    c_log_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
    c_log_score constant varchar2(30) := 'SCORE';
    c_log_score_rejected constant varchar2(30) := 'SCORE_REJECTED';
    c_log_gpa_update constant varchar2(30) := 'GPA_UPDATE';

end reg_constants_pkg;
/