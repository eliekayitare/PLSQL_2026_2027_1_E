set serveroutput on
-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace function fn_letter_grade (
    p_score in enrollments.score%type
) return varchar2
is
begin
    return case
        when p_score is null then null
        when p_score >= 90   then 'A'
        when p_score >= 80   then 'B'
        when p_score >= 70   then 'C'
        when p_score >= 60   then 'D'
        else 'F'
    end;
end fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's first and last name
-- Params  : p_student_id IN students.student_id%type
-- Returns : VARCHAR2, or 'Unknown student' if the ID does not exist
-- Rules   : none (helper used by pr_enroll_student)
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace function fn_student_name (
    p_student_id in students.student_id%type
) return varchar2
is
    v_name varchar2(101);
begin
    select first_name || ' ' || last_name
    into   v_name
    from   students
    where  student_id = p_student_id;

    return v_name;
exception
    when no_data_found then
        return 'Unknown student';
end fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still free in a course
-- Params  : p_course_id IN courses.course_id%type
-- Returns : NUMBER (max_students minus Active enrollments),
--           or NULL if the course does not exist
-- Rules   : R3
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace function fn_seats_left (
    p_course_id in courses.course_id%type
) return number
is
    v_max_students courses.max_students%type;
    v_active       number;
begin
    select max_students
    into   v_max_students
    from   courses
    where  course_id = p_course_id;

    select count(*)
    into   v_active
    from   enrollments
    where  course_id = p_course_id
    and    status = 'Active';

    return v_max_students - v_active;
exception
    when no_data_found then
        return null;
end fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%type
-- Returns : NUMBER (2 decimal places), or NULL if nothing is graded
-- Rules   : R7 (input to the GPA calculation)
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
create or replace function fn_student_average (
    p_student_id in students.student_id%type
) return number
is
    v_average number;
begin
    -- avg() ignores NULL scores and returns NULL when no row has a score
    select round(avg(score), 2)
    into   v_average
    from   enrollments
    where  student_id = p_student_id
    and    score is not null;

    return v_average;
end fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks the enrollment rules and returns the first one that fails
-- Params  : p_student_id IN students.student_id%type,
--           p_course_id  IN courses.course_id%type
-- Returns : VARCHAR2: 'OK', 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE',
--           'COURSE NOT FOUND', 'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace function fn_can_enroll (
    p_student_id in students.student_id%type,
    p_course_id  in courses.course_id%type
) return varchar2
is
    v_status students.status%type;
    v_gpa    students.gpa%type;
    v_code   courses.course_code%type;
    v_exists number;
begin
    -- 1. student must exist
    begin
        select status, gpa
        into   v_status, v_gpa
        from   students
        where  student_id = p_student_id;
    exception
        when no_data_found then
            return 'STUDENT NOT FOUND';
    end;

    -- 2. R1: student must be Active
    if v_status is null or v_status <> 'Active' then
        return 'STUDENT NOT ACTIVE';
    end if;

    -- 3. course must exist
    begin
        select course_code
        into   v_code
        from   courses
        where  course_id = p_course_id;
    exception
        when no_data_found then
            return 'COURSE NOT FOUND';
    end;

    -- 4. R2: no double enrollment
    select count(*)
    into   v_exists
    from   enrollments
    where  student_id = p_student_id
    and    course_id  = p_course_id;

    if v_exists > 0 then
        return 'ALREADY ENROLLED';
    end if;

    -- 5. R3: a seat must be free (reuses fn_seats_left)
    if fn_seats_left(p_course_id) <= 0 then
        return 'COURSE FULL';
    end if;

    -- 6. R4: 500-level courses need a GPA of at least 3.0
    --    (first digit found in the course code, e.g. CS501 gives 5)
    if regexp_substr(v_code, '[0-9]') = '5' and v_gpa < 3.0 then
        return 'GPA TOO LOW';
    end if;

    return 'OK';
end fn_can_enroll;
/
-- Phase 1 test 1: all five functions in one query
select s.student_id,
       fn_student_name(s.student_id)                         as student_name,
       fn_student_average(s.student_id)                      as avg_score,
       fn_letter_grade(fn_student_average(s.student_id))     as avg_letter,
       c.course_code,
       fn_seats_left(c.course_id)                            as seats_left,
       fn_can_enroll(s.student_id, c.course_id)              as can_enroll
from   students s
cross join courses c
where  s.student_id in (1001, 1010, 1016)
and    c.course_id  in (101, 110)
order by s.student_id, c.course_id;

-- Phase 1 test 2: seats left for every course
select course_code, fn_seats_left(course_id) as seats_left
from   courses
order by course_code;

-- Phase 1 test 3: the edge cases
select fn_letter_grade(null)      as null_score,
       fn_letter_grade(89.99)     as just_below_90,
       fn_letter_grade(90)        as exactly_90,
       fn_student_name(9999)      as missing_student,
       fn_seats_left(999)         as missing_course,
       fn_can_enroll(9999, 101)   as t6_style,
       fn_can_enroll(1030, 999)   as t7_style
from dual;