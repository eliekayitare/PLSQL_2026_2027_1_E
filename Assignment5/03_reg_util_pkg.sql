/*
    --Author:UMUTONIWASE Joyeuse | ID: 28817
    Assignment 5: Registrar Module 2.0
    Phase 2: Utility Package

    Purpose:
    Declare reusable functions for grades, scores,
    student names, available seats, and currency formatting.
*/

create or replace package reg_util_pkg as

function letter_grade(p_score in number) return varchar2;
function round_score(p_score in number) return number;
function sudent_name(p_student_id in number) return varchar2;
function student_name(p_first_name in varchar2,p_last_name in varchar2) return varchar2;
function seats_left(p_course_id in number) return number;
function seats_left(p_course_code in varchar2) return number;
function format_rwf(p_amount in number) return varchar2;

end reg_util_pkg;
/


create or replace package body reg_util_pkg as

function letter_grade(p_score in number) return varchar2
is
begin
if p_score is null then
return null;
elsif p_score >= reg_constants_pkg.c_grade_a_min then
return 'A';
elsif p_score >= reg_constants_pkg.c_grade_b_min then
return 'B';
elsif p_score >= reg_constants_pkg.c_grade_c_min then
return 'C';
elsif p_score >= reg_constants_pkg.c_grade_d_min then
return 'D';
else
return 'F';
end if;
end letter_grade;

function round_score(p_score in number) return number
is
begin
if p_score is null then
return null;
end if;

return round(p_score / reg_constants_pkg.c_score_rounding_step)
       * reg_constants_pkg.c_score_rounding_step;

end round_score;

function student_name(p_student_id in number) return varchar2
is
v_name varchar2(101);
begin
select first_name || ' ' || last_name
into v_name
from students
where student_id = p_student_id;

return v_name;

exception
when no_data_found then
return 'Unknown student';

end student_name;

function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2
is
begin
return initcap(trim(p_first_name) || ' ' || trim(p_last_name));
end student_name;

function seats_left(p_course_id in number) return number
is
v_max_students number;
v_active_students number;
begin
select max_students
into v_max_students
from courses
where course_id = p_course_id;

select count(*)
into v_active_students
from enrollments
where course_id = p_course_id
and status = reg_constants_pkg.c_enrollment_active_status;

return v_max_students - v_active_students;

exception
when no_data_found then
return null;

end seats_left;

function seats_left(p_course_code in varchar2) return number
is
v_course_id number;
begin
select course_id
into v_course_id
from courses
where course_code = p_course_code;

return seats_left(v_course_id);

exception
when no_data_found then
return null;

end seats_left;

function format_rwf(p_amount in number) return varchar2
is
begin
return 'RWF ' || to_char(p_amount, 'FM999G999G999G990');
end format_rwf;


end reg_util_pkg;
/


--test query

select s.student_id,
       c.course_code,
       reg_util_pkg.letter_grade(e.score) as letter_grade,
       reg_util_pkg.round_score(e.score) as rounded_score,
       reg_util_pkg.student_name(s.student_id) as name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name) as formatted_name,
       reg_util_pkg.seats_left(c.course_id) as seats_by_id,
       reg_util_pkg.seats_left(c.course_code) as seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000) as tuition
from students s
join enrollments e on s.student_id = e.student_id
join courses c on e.course_id = c.course_id
where e.score is not null
and rownum <= 5;

