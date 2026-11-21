-- =========================================
-- PACKAGE: trg_support_pkg
-- Purpose: Shared logic for triggers (errors and maintenance mode)
-- Public: Error constants, raise_error, set_maintenance_mode, is_maintenance_mode
-- Author: Ikaze Regis | ID: 28757
-- =========================================
create or replace package trg_support_pkg is
 -- Error code constants
 c_err_invalid_student constant pls_integer := -20101;
 c_err_student_not_active constant pls_integer := -20102;
 c_err_course_full constant pls_integer := -20103;
 c_err_invalid_score constant pls_integer := -20104;
 c_err_grade_change constant pls_integer := -20105;
 c_err_course_in_use constant pls_integer := -20106;
 c_err_capacity_too_low constant pls_integer := -20107;
 c_err_maintenance_mode constant pls_integer := -20108;
 c_err_gpa_too_low constant pls_integer := -20109;

 -- Public procedures and functions
 procedure raise_error(p_code in pls_integer, p_detail in varchar2 default null);
 procedure set_maintenance_mode(p_on in boolean);
 function is_maintenance_mode return boolean;
end trg_support_pkg;
/

create or replace package body trg_support_pkg is
 -- Private variable for maintenance mode
 v_maintenance_mode boolean := false;

 -- Private function to get the standard error message
 function get_error_message(p_code pls_integer) return varchar2 is
 begin
  case p_code
   when c_err_invalid_student then return 'Invalid student data';
   when c_err_student_not_active then return 'Student is not active';
   when c_err_course_full then return 'Course is full';
   when c_err_invalid_score then return 'Invalid score';
   when c_err_grade_change then return 'Grade can only be changed by changing the score';
   when c_err_course_in_use then return 'Course is in use by enrollments';
   when c_err_capacity_too_low then return 'Capacity cannot be lower than current enrollment';
   when c_err_maintenance_mode then return 'System is in maintenance mode';
   when c_err_gpa_too_low then return 'GPA is too low for this course';
   else return 'Unknown error';
  end case;
 end get_error_message;

 procedure raise_error(p_code in pls_integer, p_detail in varchar2 default null) is
  v_msg varchar2(400);
 begin
  v_msg := get_error_message(p_code);
  if p_detail is not null then
   v_msg := v_msg || ': ' || p_detail;
  end if;
  raise_application_error(p_code, v_msg);
 end raise_error;

 procedure set_maintenance_mode(p_on in boolean) is
 begin
  v_maintenance_mode := p_on;
 end set_maintenance_mode;

 function is_maintenance_mode return boolean is
 begin
  return v_maintenance_mode;
 end is_maintenance_mode;
end trg_support_pkg;
/




-- Test block for Phase 1 (Combined into a single script output)
set serveroutput on;

declare
 v_grade varchar2(2);
 v_rounded number;
begin
 dbms_output.put_line('--- Testing Error Codes ---');
 
 -- Test Code 1
 begin
  trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
 exception
  when others then
   dbms_output.put_line('Caught Error: SQLCODE=' || sqlcode || ' | SQLERRM=' || sqlerrm);
 end;

 -- Test Code 2
 begin
  trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'Student 1016 has GPA 2.9');
 exception
  when others then
   dbms_output.put_line('Caught Error: SQLCODE=' || sqlcode || ' | SQLERRM=' || sqlerrm);
 end;

 dbms_output.put_line('--- Testing reg_util_pkg ---');
 -- Fetch the utility functions into variables so they print in the Script Output
 select reg_util_pkg.letter_grade(92.3) into v_grade from dual;
 select reg_util_pkg.round_score(87.3) into v_rounded from dual;
 
 dbms_output.put_line('Letter Grade for 92.3: ' || v_grade);
 dbms_output.put_line('Rounded Score for 87.3: ' || v_rounded);
end;
/