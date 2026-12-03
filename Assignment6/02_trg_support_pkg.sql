

-- ===========================================
-- package : trg_support_pkg
-- purpose : shared error codes and maintenance mode for triggers
-- author  : Uwimpuhwe Luce Clemence | id: 20251IMA036
-- ===========================================
set serveroutput on

--specification
create or replace package trg_support_pkg as

c_err_invalid_student  constant pls_integer := -20101;
c_err_student_not_active constant pls_integer := -20102;
c_err_course_full constant pls_integer := -20103;
c_err_invalid_score constant pls_integer := -20104;
c_err_grade_change constant pls_integer := -20105;
c_err_course_in_use constant pls_integer := -20106;
c_err_capacity_too_low constant pls_integer := -20107;
c_err_maintenance_mode constant pls_integer := -20108;
c_err_gpa_too_low  constant pls_integer := -20109;

procedure raise_error(p_code   in pls_integer, p_detail in varchar2 default null);
procedure set_maintenance_mode(p_on in boolean);
function  is_maintenance_mode return boolean;

end trg_support_pkg;
/

--Body
create or replace package body trg_support_pkg as

-- private flag: only changeable through set_maintenance_mode
g_maintenance_mode boolean := false;

-- private function: standard message per code
function msg_for(p_code pls_integer) return varchar2 is

begin

case p_code
    when c_err_invalid_student then 
    return 'Invalid student data';
    when c_err_student_not_active then 
    return 'Student is not active';
    when c_err_course_full then 
    return 'Course is full';
    when c_err_invalid_score then 
    return 'Invalid score';
    when c_err_grade_change then 
    return 'Grade cannot be changed directly';
    when c_err_course_in_use then 
    return 'Course still has enrollments';
    when c_err_capacity_too_low then 
    return 'Capacity too low for current enrollments';
    when c_err_maintenance_mode then 
    return 'Maintenance mode is on';
    when c_err_gpa_too_low then 
    return 'GPA too low for 500-level course';
    else 
    return 'Unknown error';
end case;

end msg_for;

procedure raise_error(p_code in pls_integer, p_detail in varchar2 default null) is
        v_msg varchar2(4000);
 begin
    v_msg := msg_for(p_code);
        
if p_detail is not null then
    v_msg := v_msg || ': ' || p_detail;
end if;
        
    raise_application_error(p_code, v_msg);
    
end raise_error;

 procedure set_maintenance_mode(p_on in boolean) is
begin
    g_maintenance_mode := p_on;
    
end set_maintenance_mode;

function is_maintenance_mode return boolean is
begin
    return g_maintenance_mode;
    end is_maintenance_mode;

end trg_support_pkg;
/


--testing the package with a short block before creating any trigger.
set serveroutput on;

begin

-- Testing error code 1 (Course Full)
begin
trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats');
    
exception when others then
dbms_output.put_line('code=' || sqlcode || ' msg=' || sqlerrm);
        
if sqlcode = trg_support_pkg.c_err_course_full then
dbms_output.put_line('PASS: code matches');
end if;
end;

-- Testing error code 2 (GPA too low)
begin
trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'GPA 2.5');
    
exception when others then
dbms_output.put_line('code=' || sqlcode || ' msg=' || sqlerrm);
        
if sqlcode = trg_support_pkg.c_err_gpa_too_low then
dbms_output.put_line('PASS: code matches');
end if;
end;

-- Testing Assignment 5 packages
dbms_output.put_line('letter_grade(87.5)=' || reg_util_pkg.letter_grade(87.5));
dbms_output.put_line('round_score(87.3)='   || reg_util_pkg.round_score(87.3));
end;
/

