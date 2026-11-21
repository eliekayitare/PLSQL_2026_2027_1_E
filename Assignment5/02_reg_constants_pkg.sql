-- =========================================
-- PACKAGE: reg_constants_pkg
-- Purpose: Holds all constant values used by the module
-- Public: All constants
-- Author: Ikaze Regis | ID: 28757
-- =========================================
create or replace package reg_constants_pkg is
 -- Grade boundaries (Rule R6)
 c_grade_a_min constant number := 90;
 c_grade_b_min constant number := 80;
 c_grade_c_min constant number := 70;
 c_grade_d_min constant number := 60;
 
 -- Score rules (Rule R5)
 c_score_min constant number := 0;
 c_score_max constant number := 100;
 c_score_step constant number := 0.5;

 -- GPA rules (Rule R7)
 c_gpa_divisor constant number := 25;
 c_gpa_max constant number := 4.00;
 c_gpa_500_min constant number := 3.0;

 -- Tuition (Rule R10)
 c_tuition_per_credit constant number := 150000;

 -- Status values
 c_status_active constant varchar2(20) := 'Active';

 -- Log actions (Rule R8)
 c_log_enroll constant varchar2(30) := 'ENROLL';
 c_log_enroll_rej constant varchar2(30) := 'ENROLL_REJECTED';
 c_log_score constant varchar2(30) := 'SCORE';
 c_log_score_rej constant varchar2(30) := 'SCORE_REJECTED';
 c_log_gpa_update constant varchar2(30) := 'GPA_UPDATE';
end reg_constants_pkg;
/


