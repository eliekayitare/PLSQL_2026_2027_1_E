set serveroutput on;

-- ===========================================
-- package: reg_constants_pkg
-- purpose: stores all fixed registrar values
-- public: constants for grades, scores, gpa, tuition, statuses and log actions
-- author: Kajibwami Baraka Joel  id: 26091
-- ===========================================


create or replace package reg_constants_pkg as
c_grade_a constant number := 90;
c_grade_b constant number := 80;
c_grade_c constant number := 70;
c_grade_d constant number := 60;

c_pass_mark constant number := 60;

c_min_score constant number := 0;
c_max_score constant number := 100;
c_rounding_step constant number := 0.5;

c_gpa_divisor constant number := 25;
c_max_gpa constant number := 4;
c_min_gpa_500 constant number := 3.0;

c_tuition_per_credit constant number := 150000;

c_active_status constant varchar2(20) := 'Active';

c_log_enroll constant varchar2(30) := 'ENROLL';
c_log_enroll_rejected constant varchar2(30) := 'ENROLL_REJECTED';
c_log_score constant varchar2(30) := 'SCORE';
c_log_score_rejected constant varchar2(30) := 'SCORE_REJECTED';
c_log_gpa_update constant varchar2(30) := 'GPA_UPDATE';
end reg_constants_pkg;
/

-- Verify the package
select object_name, object_type, status
from user_objects
where object_name = 'REG_CONSTANTS_PKG';

