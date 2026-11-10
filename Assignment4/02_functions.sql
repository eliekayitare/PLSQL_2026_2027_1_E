-- ===========================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 1: FUNCTIONS
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================


-- ===========================================
-- FUNCTION 1: FN_LETTER_GRADE
-- PURPOSE: CONVERT A NUMERIC SCORE INTO A LETTER GRADE
-- PARAMETER: P_SCORE - NUMERIC STUDENT SCORE
-- RETURN: LETTER GRADE (A, B, C, D, F) OR NULL
-- RULE: R6
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

create or replace function fn_letter_grade(
    p_score in number
)
return varchar2
is
begin
    if p_score is null then
        return null;
    elsif p_score >= 90 then
        return 'A';
    elsif p_score >= 80 then
        return 'B';
    elsif p_score >= 70 then
        return 'C';
    elsif p_score >= 60 then
        return 'D';
    else
        return 'F';
    end if;
end fn_letter_grade;
/
-- FUNCTION 2: FN_STUDENT_NAME
-- PURPOSE: RETURN A STUDENT'S FULL NAME
-- PARAMETER: P_STUDENT_ID - STUDENT ID
-- RETURN: FIRST NAME AND LAST NAME
--         OR 'Unknown student' IF NOT FOUND

create or replace function fn_student_name(
    p_student_id in students.student_id%type
)
return varchar2
is
    v_student_name varchar2(200);
begin
    select first_name || ' ' || last_name
    into v_student_name
    from students
    where student_id = p_student_id;

    return v_student_name;

exception
    when no_data_found then
        return 'Unknown student';
end fn_student_name;
/
-- test an existing student
select fn_student_name(1001) as student_name
from dual;

-- test a student who does not exist
select fn_student_name(9999) as student_name
from dual;


-- ===========================================
-- FUNCTION 3: FN_SEATS_LEFT
-- PURPOSE: CALCULATE THE NUMBER OF AVAILABLE SEATS
-- PARAMETER: P_COURSE_ID - COURSE ID
-- RETURN: REMAINING SEATS OR NULL IF COURSE NOT FOUND
-- RULE: R3

create or replace function fn_seats_left(
    p_course_id in courses.course_id%type
)
return number
is
    v_seats_left number;
begin
    select c.max_students - count(e.enrollment_id)
    into v_seats_left
    from courses c
    left join enrollments e
        on c.course_id = e.course_id
        and e.status = 'Active'
    where c.course_id = p_course_id
    group by c.max_students;

    return v_seats_left;

exception
    when no_data_found then
        return null;
end fn_seats_left;
/
-- test an existing course
select
    course_id,
    course_code,
    course_name,
    max_students,
    fn_seats_left(course_id) as seats_left
from courses
where course_id = 101;

-- test a course that does not exist
select fn_seats_left(9999) as seats_left
from dual;

-- FUNCTION 4: FN_STUDENT_AVERAGE
-- PURPOSE: CALCULATE THE AVERAGE OF A STUDENT'S GRADED SCORES
-- PARAMETER: P_STUDENT_ID - STUDENT ID
-- RETURN: AVERAGE SCORE ROUNDED TO 2 DECIMAL PLACES
--         OR NULL IF NO GRADED COURSES

create or replace function fn_student_average(
    p_student_id in students.student_id%type
)
return number
is
    v_average number;
begin
    select round(avg(score), 2)
    into v_average
    from enrollments
    where student_id = p_student_id
      and score is not null;

    return v_average;
end fn_student_average;
/
-- testing null
select fn_student_average(9999) as average_score
from dual;
