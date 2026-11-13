-- phase 1: helper functions

-- function: fn_letter_grade
-- purpose : converts a score to a letter grade
-- params  : p_score in number
-- returns : varchar2 (a-f), or null when p_score is null
-- rules   : r6
-- author: IRADUKUNDA Pacifique | id: 29752

create or replace function fn_letter_grade (p_score in number) 
return varchar2 is
begin
    if p_score is null then return null;
    elsif p_score >= 90 then return 'a';
    elsif p_score >= 80 then return 'b';
    elsif p_score >= 70 then return 'c';
    elsif p_score >= 60 then return 'd';
    else return 'f';
    end if;
end fn_letter_grade;
/

------ function to return the student's full name or 'unknown student' if id does not exist
-- function: fn_student_name
-- purpose : returns the full name of a student given their id
-- params  : p_student_id in students.student_id%type
-- returns : varchar2 - first and last name; 'unknown student' if id does not exist
-- rules   : none

create or replace function fn_student_name (p_student_id in students.student_id%type) 
return varchar2 is
    v_name varchar2(100);
begin
    select first_name || ' ' || last_name into v_name
    from students where student_id = p_student_id;
    return v_name;
exception
    when no_data_found then return 'unknown student';
end fn_student_name;
/

----- function to calculate max students minus active enrollments, or null if course doesn't exist
-- function: fn_seats_left
-- purpose : calculates remaining capacity in a course
-- params  : p_course_id in courses.course_id%type
-- returns : number - max_students minus active enrollments; null if course missing
-- rules   : r3

create or replace function fn_seats_left (p_course_id in courses.course_id%type) 
return number is
    v_max   courses.max_students%type;
    v_active number;
begin
    select max_students into v_max from courses where course_id = p_course_id;
    select count(*) into v_active from enrollments where course_id = p_course_id and status = 'active';
    return v_max - v_active;
exception
    when no_data_found then return null;
end fn_seats_left;
/

-- function to calculate average of graded scores to 2 decimal places, or null if nothing graded
-- function: fn_student_average
-- purpose : computes the average of a student's graded scores rounded to 2 decimals
-- params  : p_student_id in students.student_id%type
-- returns : number - average score; null if nothing is graded
-- rules   : r7 (part)

create or replace function fn_student_average (p_student_id in students.student_id%type) 
return number is
    v_avg number;
begin
    select round(avg(score), 2) into v_avg
    from enrollments where student_id = p_student_id and score is not null;
    return v_avg;
end fn_student_average;
/

------ function to check enrollment rules and return 'ok' or the first failing rule message
-- function: fn_can_enroll
-- purpose : checks if a student is eligible to enroll in a course
-- params  : p_student_id in students.student_id%type,
--           p_course_id  in courses.course_id%type
-- returns : varchar2 - 'ok' or the first validation error code
-- rules   : r1, r2, r3, r4

create or replace function fn_can_enroll (
    p_student_id in students.student_id%type,
    p_course_id  in courses.course_id%type
) return varchar2 is
    v_status        students.status%type;
    v_dummy         number;
    v_course_code   courses.course_code%type;
    v_gpa           students.gpa%type;
    v_seats         number;
begin
    begin
        select status, gpa into v_status, v_gpa from students where student_id = p_student_id;
    exception
        when no_data_found then return 'student not found';
    end;

    if v_status != 'active' then return 'student not active'; end if;

    begin
        select course_code into v_course_code from courses where course_id = p_course_id;
    exception
        when no_data_found then return 'course not found';
    end;

    begin
        select 1 into v_dummy from enrollments where student_id = p_student_id and course_id = p_course_id;
        return 'already enrolled';
    exception
        when no_data_found then null;
    end;

    v_seats := fn_seats_left(p_course_id);
    if v_seats <= 0 then return 'course full'; end if;

    if substr(v_course_code, 3, 1) = '5' and nvl(v_gpa, 0) < 3.0 then
        return 'gpa too low';
    end if;

    return 'ok';
end fn_can_enroll;
/

-- select statement calling each helper function on real rows inside sql

select 
    c.course_code, 
    c.course_name, 
    fn_seats_left(c.course_id) as seats_remaining,
    fn_letter_grade(85) as sample_grade,
    fn_student_name(1001) as sample_student,
    fn_student_average(1001) as sample_average
from courses c
where rownum <= 5;