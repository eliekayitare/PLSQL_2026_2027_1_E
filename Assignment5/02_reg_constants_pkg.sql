-- ===========================================
-- PACKAGE : reg_constants_pkg
-- Purpose : every fixed value of the Registrar Module, defined once (R1 to R10)
-- Public  : c_grade_a_min, c_grade_b_min, c_grade_c_min, c_grade_d_min, c_pass_mark,
--           c_min_score, c_max_score, c_score_step, c_gpa_divisor, c_gpa_max,
--           c_min_gpa_level5, c_advanced_level_digit, c_tuition_per_credit,
--           c_student_active, c_enrollment_active,
--           c_act_enroll, c_act_enroll_rejected, c_act_score,
--           c_act_score_rejected, c_act_gpa_update
-- Note    : specification only, so there is no package body
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace package reg_constants_pkg
as
    -- letter grade lower bounds (R6) and the pass mark
    c_grade_a_min          constant number := 90;
    c_grade_b_min          constant number := 80;
    c_grade_c_min          constant number := 70;
    c_grade_d_min          constant number := 60;
    c_pass_mark            constant number := 60;

    -- score range and rounding step (R5)
    c_min_score            constant number := 0;
    c_max_score            constant number := 100;
    c_score_step           constant number := 0.5;

    -- GPA (R7) and the 500-level rule (R4)
    c_gpa_divisor          constant number := 25;
    c_gpa_max              constant number := 4;
    c_min_gpa_level5       constant number := 3.0;
    c_advanced_level_digit constant varchar2(1) := '5';

    -- tuition per credit in RWF (R10)
    c_tuition_per_credit   constant number := 150000;

    -- status values used by the module (R1, R3, R10)
    c_student_active       constant students.status%type    := 'Active';
    c_enrollment_active    constant enrollments.status%type := 'Active';

    -- the five log action names (R8)
    c_act_enroll           constant registrar_log.action%type := 'ENROLL';
    c_act_enroll_rejected  constant registrar_log.action%type := 'ENROLL_REJECTED';
    c_act_score            constant registrar_log.action%type := 'SCORE';
    c_act_score_rejected   constant registrar_log.action%type := 'SCORE_REJECTED';
    c_act_gpa_update       constant registrar_log.action%type := 'GPA_UPDATE';
end reg_constants_pkg;
/

set serveroutput on
begin
    dbms_output.put_line('Grade bounds A/B/C/D: ' || reg_constants_pkg.c_grade_a_min || '/' ||
        reg_constants_pkg.c_grade_b_min || '/' || reg_constants_pkg.c_grade_c_min || '/' ||
        reg_constants_pkg.c_grade_d_min);
    dbms_output.put_line('Pass mark: ' || reg_constants_pkg.c_pass_mark);
    dbms_output.put_line('Score range: ' || reg_constants_pkg.c_min_score || ' to ' || reg_constants_pkg.c_max_score ||
        ', step ' || to_char(reg_constants_pkg.c_score_step, 'FM0.0'));
    dbms_output.put_line('GPA divisor/max: ' || reg_constants_pkg.c_gpa_divisor || '/' || reg_constants_pkg.c_gpa_max);
    dbms_output.put_line('Min GPA for 500-level: ' || to_char(reg_constants_pkg.c_min_gpa_level5, 'FM0.0'));
    dbms_output.put_line('Tuition per credit: ' || reg_constants_pkg.c_tuition_per_credit);
    dbms_output.put_line('Statuses: ' || reg_constants_pkg.c_student_active || ', ' || reg_constants_pkg.c_enrollment_active);
    dbms_output.put_line('Actions: ' || reg_constants_pkg.c_act_enroll || ', ' || reg_constants_pkg.c_act_enroll_rejected || ', ' ||
        reg_constants_pkg.c_act_score || ', ' || reg_constants_pkg.c_act_score_rejected || ', ' || reg_constants_pkg.c_act_gpa_update);
end;
/
select object_name, object_type, status
from   user_objects
where  object_name = 'REG_CONSTANTS_PKG';