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
-- Return a student full name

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