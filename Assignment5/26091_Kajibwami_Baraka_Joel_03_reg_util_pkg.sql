set serveroutput on;


-- ===========================================
-- package: reg_util_pkg
-- purpose: shared registrar utility functions
-- public: letter_grade, round_score, student_name (2 versions), seats_left (2 versions), format_rwf
-- ===========================================

create or replace package reg_util_pkg as
function letter_grade(p_score in number) return varchar2;

function round_score(p_score in number) return number;

function student_name(p_student_id in number) return varchar2;

function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2;

function seats_left(p_course_id in number) return number;

function seats_left(p_course_code in varchar2) return number;

function format_rwf(p_amount in number) return varchar2;
end reg_util_pkg;
/

-- Create the package body

create or replace package body reg_util_pkg as

    -- returns the letter grade for a score
function letter_grade(p_score in number) return varchar2
is
begin
if p_score is null then
return null;
elsif p_score >= reg_constants_pkg.c_grade_a then
return 'A';
elsif p_score >= reg_constants_pkg.c_grade_b then
return 'B';
elsif p_score >= reg_constants_pkg.c_grade_c then
return 'C';
elsif p_score >= reg_constants_pkg.c_grade_d then
return 'D';
else
return 'F';
end if;
end letter_grade;


    -- rounds a score to the nearest 0.5
function round_score(p_score in number) return number
is
begin
if p_score is null then
return null;
end if;

return round(p_score / reg_constants_pkg.c_rounding_step) * reg_constants_pkg.c_rounding_step;
end round_score;


    -- returns a student's full name using student id
function student_name(p_student_id in number) return varchar2
is v_name varchar2(250);
begin
select trim(first_name || ' ' || last_name) into v_name
from students where student_id = p_student_id;

return v_name;

exception
when no_data_found then
return 'Unknown student';
end student_name;


    -- returns a full name using first and last names
function student_name(p_first_name in varchar2, p_last_name in varchar2) return varchar2
is
begin
return initcap(trim(p_first_name || ' ' || p_last_name));
end student_name;


    -- calculates available seats using course id
function seats_left(p_course_id in number) return number
is v_max number; v_active number;
begin
select max_students into v_max
from courses where course_id = p_course_id;

select count(*) into v_active
from enrollments where course_id = p_course_id
and status = reg_constants_pkg.c_active_status;

return v_max - v_active;
exception
when no_data_found then
return null;
end seats_left;


    -- calculates available seats using course code
function seats_left(p_course_code in varchar2) return number
is v_course_id number;
begin
select course_id into v_course_id
from courses where upper(course_code) = upper(trim(p_course_code));

return seats_left(v_course_id);

exception
when no_data_found then
return null;
end seats_left;


    -- formats an amount in Rwandan francs
function format_rwf(p_amount in number) return varchar2
is
begin
if p_amount is null then
return 'RWF 0';
end if;

return 'RWF ' || to_char(p_amount, 'FM999G999G999G999G990');
end format_rwf;
end reg_util_pkg;
/


-- Test The Package
select object_name, object_type, status
from user_objects
where object_name = 'REG_UTIL_PKG';

-- Test the function individually 
select
reg_util_pkg.letter_grade(95) as grade_a,
reg_util_pkg.letter_grade(85) as grade_b,
reg_util_pkg.round_score(87.3) as rounded_score,
reg_util_pkg.student_name(1001) as student_name,
reg_util_pkg.student_name('john', 'doe') as full_name,
reg_util_pkg.seats_left(103) as seats_by_id,
reg_util_pkg.seats_left('CS202') as seats_by_code,
reg_util_pkg.format_rwf(1500000) as tuition
from dual;

-- Test functions on real database records
select s.student_id,
reg_util_pkg.student_name(s.student_id) as student_name,
reg_util_pkg.letter_grade(e.score) as calculated_grade,
reg_util_pkg.round_score(e.score) as rounded_score,
reg_util_pkg.seats_left(c.course_id) as available_seats
from students s
join enrollments e on s.student_id = e.student_id
join courses c on e.course_id = c.course_id
where rownum <= 10;
