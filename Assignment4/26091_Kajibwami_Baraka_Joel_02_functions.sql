-- ===========================================
-- 02_functions.sql
-- PURPOSE: Create the five read-only helper functions
-- AUTHOR: KAJIBWAMI BARAKA Joel | ID: 26091
-- ===========================================

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a numerical score to a letter grade
-- Params  : p_score IN NUMBER
-- ===========================================
create or replace function fn_letter_grade (
    p_score in number
) return varchar2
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
end;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's full name
-- Params  : p_student_id IN students.student_id%TYPE
-- ===========================================
create or replace function fn_student_name (
    p_student_id in students.student_id%type
) return varchar2
is
    v_student_name varchar2(250);
begin
    select trim(first_name || ' ' || last_name)
    into v_student_name
    from students
    where student_id = p_student_id;

    return v_student_name;
exception
    when no_data_found then
        return 'Unknown student';
end;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : calculates remaining seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- ===========================================
create or replace function fn_seats_left (
    p_course_id in courses.course_id%type
) return number
is
    v_seats_left number;
begin
    select c.max_students - count(e.enrollment_id)
    into v_seats_left
    from courses c
    left join enrollments e
        on e.course_id = c.course_id
        and e.status = 'Active'
    where c.course_id = p_course_id
    group by c.max_students;

    return v_seats_left;
exception
    when no_data_found then
        return null;
end;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : calculates the average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- ===========================================
create or replace function fn_student_average (
    p_student_id in students.student_id%type
) return number
is
    v_average number;
begin
    select round(avg(score), 2)
    into v_average
    from enrollments
    where student_id = p_student_id
      and score is not null;

    return v_average;
end;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE
-- ===========================================
create or replace function fn_can_enroll (
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type
) return varchar2
is
    v_status students.status%type;
    v_gpa students.gpa%type;
    v_course_code courses.course_code%type;
    v_count number;
    v_seats_left number;
begin
    -- check whether the student exists
    begin
        select status, gpa
        into v_status, v_gpa
        from students
        where student_id = p_student_id;
    exception
        when no_data_found then
            return 'STUDENT NOT FOUND';
    end;

    -- rule r1: student must be active
    if v_status <> 'Active' or v_status is null then
        return 'STUDENT NOT ACTIVE';
    end if;

    -- check whether the course exists
    begin
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;
    exception
        when no_data_found then
            return 'COURSE NOT FOUND';
    end;

    -- rule r2: prevent duplicate enrollment
    select count(*)
    into v_count
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;

    if v_count > 0 then
        return 'ALREADY ENROLLED';
    end if;

    -- rule r3: use the required helper function
    v_seats_left := fn_seats_left(p_course_id);

    if v_seats_left is null then
        return 'COURSE NOT FOUND';
    elsif v_seats_left <= 0 then
        return 'COURSE FULL';
    end if;

    -- rule r4: 500-level courses require a gpa of at least 3.0
    if substr(v_course_code, 1, 1) = '5'
       and nvl(v_gpa, 0) < 3.0 then
        return 'GPA TOO LOW';
    end if;

    return 'OK';
end;
/

-- test all five functions on existing database rows
select
    score,
    fn_letter_grade(score) as letter_grade
from enrollments
where score is not null
fetch first 10 rows only;

select
    student_id,
    fn_student_name(student_id) as student_name
from students
fetch first 10 rows only;

select
    course_code,
    fn_seats_left(course_id) as seats_left
from courses;

select
    student_id,
    fn_student_average(student_id) as average_score
from students
fetch first 10 rows only;

select
    student_id,
    course_id,
    fn_can_enroll(student_id, course_id) as enrollment_check
from (
    select s.student_id, c.course_id
    from students s
    cross join courses c
    fetch first 10 rows only
);
