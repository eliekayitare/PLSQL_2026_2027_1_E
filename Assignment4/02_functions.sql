set serveroutput on;

-- =========================================================================
-- PHASE 1: HELPER FUNCTIONS (`02_functions.sql`)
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
-- Returns : NUMBER (seats left)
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
        return 0;
end fn_seats_left;
/


-- =========================================================================
-- FUNCTION: fn_calculate_gpa
-- Purpose : Calculates a student's GPA based on their graded scores
-- Params  : p_student_id IN NUMBER
-- Returns : NUMBER (GPA rounded to 2 decimals, max 4.00, or NULL)
-- Rules   : R7
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace function fn_calculate_gpa (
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

    --gpa = average graded score / 25, rounded to 2 decimals, max 4.00
    return round(least(v_avg_score / 25, 4.00), 2);
exception
    when no_data_found then
        return null;
end fn_calculate_gpa;
/