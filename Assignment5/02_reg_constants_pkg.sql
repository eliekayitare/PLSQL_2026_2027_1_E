

--Phase 1: reg_constants_pkg

-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : all fixed business rules
-- Public : constants list
-- Rules : R6, R5, R7, R10
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================
set serveroutput on

create or replace package reg_constants_pkg is 

--letter grades boundaries
c_grade_a_boundary constant number:= 90;
c_grade_b_boundary constant number := 80;
c_grade_c_boundary constant number :=70;
c_grade_d_boundary constant number := 60;
c_pass_mark constant number := 60;

--score range and rounding
c_min_score constant number := 0;
c_max_score constant number := 100;
c_rounding_step constant number := 0.5;

--GPA calculations
c_gpa_divisor constant number := 25;
c_gpa_max constant number := 4.00;
c_min_gpa_500 constant number := 3.0; 

-- Tuition
c_tuition_rate constant number := 150000;
    
-- Status and Log Actions
c_status_active constant varchar2(20) := 'Active';   
c_log_enroll constant varchar2(30) := 'ENROLL';
c_log_enroll_reject constant varchar2(30) := 'ENROLL_REJECTED';
c_log_score constant varchar2(30) := 'SCORE';
c_log_score_reject constant varchar2(30) := 'SCORE_REJECTED';
c_log_gpa_update constant varchar2(30) := 'GPA_UPDATE';

end reg_constants_pkg;
/ 

