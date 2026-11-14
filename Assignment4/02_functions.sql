set serveroutput on;
set define off;

-- =========================================================================
-- PHASE 1: HELPER FUNCTIONS (`02_functions.sql`)
-- Author : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================

-- =========================================================================
-- FUNCTION: fn_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params  : p_score IN NUMBER
-- Returns : NUMBER, or NULL when p_score is NULL
-- Rules   : R5
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace function fn_round_score (
    p_score in number
) return number is
begin
    if p_score is null then
        return null;
    end if;

    return round(p_score * 2) / 2;
end fn_round_score;
/


-- =========================================================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace function fn_letter_grade (
    p_score in number
) return varchar2 is
    v_rounded number;
begin
    if p_score is null then
        return null;
    end if;
    
    v_rounded := fn_round_score(p_score);
    
    if v_rounded >= 90 then
        return 'A';
    elsif v_rounded >= 80 then
        return 'B';
    elsif v_rounded >= 70 then
        return 'C';
    elsif v_rounded >= 60 then
        return 'D';
    else
        return 'F';
    end if;
end fn_letter_grade;
/


-- =========================================================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the number of remaining active seats in a course
-- Params  : p_course_id IN NUMBER
-- Returns : NUMBER (seats left), or NULL if course does not exist
-- Rules   : R3
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace function fn_seats_left (
    p_course_id in number
) return number is
    v_max_students number;
    v_active_count number;
begin
    select max_students into v_max_students
    from courses
    where course_id = p_course_id;

    select count(*) into v_active_count
    from enrollments
    where course_id = p_course_id
      and status = 'Active';

    return v_max_students - v_active_count;
exception
    when no_data_found then
        return null;
end fn_seats_left;
/


-- =========================================================================
-- FUNCTION: fn_student_name
-- Purpose : Returns student's first and last name; 'Unknown student' if not found
-- Params  : p_student_id IN NUMBER
-- Returns : VARCHAR2
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace function fn_student_name (
    p_student_id in number
) return varchar2 is
    v_name varchar2(200);
begin
    select first_name || ' ' || last_name into v_name
    from students
    where student_id = p_student_id;
    
    return v_name;
exception
    when no_data_found then
        return 'Unknown student';
end fn_student_name;
/


-- =========================================================================
-- FUNCTION: fn_student_average
-- Purpose : Average of the student's graded scores, 2 decimal places; NULL if ungraded
-- Params  : p_student_id IN NUMBER
-- Returns : NUMBER
-- Rules   : R7
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace function fn_student_average (
    p_student_id in number
) return number is
    v_avg_score    number;
    v_graded_count number;
begin
    select count(*), avg(score) 
    into v_graded_count, v_avg_score
    from enrollments
    where student_id = p_student_id
      and score is not null;

    if v_graded_count = 0 or v_avg_score is null then
        return null;
    end if;

    return round(v_avg_score, 2);
exception
    when no_data_found then
        return null;
end fn_student_average;
/


-- =========================================================================
-- FUNCTION: fn_can_enroll
-- Purpose : Validates if student can enroll based on business rules R1 - R4
-- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2 ('OK' or failure reason)
-- Rules   : R1, R2, R3, R4
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace function fn_can_enroll (
    p_student_id in number,
    p_course_id  in number
) return varchar2 is
    v_status      students.status%type;
    v_stu_exists  number;
    v_crs_exists  number;
    v_dup_count   number;
    v_gpa         students.gpa%type;
    v_course_code courses.course_code%type;
begin
    -- 1. student existence check
    select count(*) into v_stu_exists from students where student_id = p_student_id;
    if v_stu_exists = 0 then
        return 'STUDENT NOT FOUND';
    end if;

    -- 2. student Active status check (Rule R1)
    select status, gpa into v_status, v_gpa from students where student_id = p_student_id;
    if v_status <> 'Active' then
        return 'STUDENT NOT ACTIVE';
    end if;

    -- 3. course existence check
    select count(*), max(course_code) into v_crs_exists, v_course_code from courses where course_id = p_course_id;
    if v_crs_exists = 0 then
        return 'COURSE NOT FOUND';
    end if;

    -- 4. duplicate enrollment check (Rule R2)
    select count(*) into v_dup_count from enrollments where student_id = p_student_id and course_id = p_course_id;
    if v_dup_count > 0 then
        return 'ALREADY ENROLLED';
    end if;

    -- 5. course capacity check (Rule R3, using fn_seats_left)
    if fn_seats_left(p_course_id) <= 0 then
        return 'COURSE FULL';
    end if;

    -- 6. gpa check for 500-level courses (Rule R4)
    if upper(v_course_code) like 'CS5%' or upper(v_course_code) like '%505%' then
        if nvl(v_gpa, 0) < 3.0 then
            return 'GPA TOO LOW';
        end if;
    end if;

    return 'OK';
end fn_can_enroll;
/