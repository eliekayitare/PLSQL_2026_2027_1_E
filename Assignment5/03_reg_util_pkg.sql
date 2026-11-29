

--Phase 2: reg_util_pkg, Shared Functions and Overloading

-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : functions that will not change any data and must be reusable inside a select statement.
-- Public : public functions (letter_grade, round_score, student_name(version 1), student_name(version2), seats_left(version 1), seats_left(version 2), format_rwf)
-- Rules : R6, R5, R7, R10
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

--explanation on overloading : oracle resolves overloading by looking at the number of parameters and their datatypes since for example seats_left(103) uses number as datatype while seats_left('CS202') uses varchar2.

set serveroutput on

create or replace package reg_util_pkg is

function letter_grade(p_score number) 
return varchar2;
function round_score(p_score number) 
return number;

-- Overloaded student_name functions
function student_name(p_student_id number) 
return varchar2;
function student_name(p_first_name varchar2, p_last_name varchar2) 
return varchar2;

-- Overloaded seats_left functions
    function seats_left(p_course_id number) return number;
    function seats_left(p_course_code varchar2) return number;
    
    function format_rwf(p_amount number) return varchar2;

end reg_util_pkg;
/

set serveroutput on
create or replace package body reg_util_pkg is

-- ---------------------------------------------------------
-- Function: letter_grade
-- Purpose : Returns the letter grade based on score (R6)
-- ---------------------------------------------------------
function letter_grade(p_score number) return varchar2 is
begin
    if p_score is null then
    return null;
    elsif p_score >= reg_constants_pkg.c_grade_a_boundary then
    return 'A';
            
    elsif p_score >= reg_constants_pkg.c_grade_b_boundary then
    return 'B';
    elsif p_score >= reg_constants_pkg.c_grade_c_boundary then
    return 'C';
    elsif p_score >= reg_constants_pkg.c_grade_d_boundary then
      return 'D';
    else
        return 'F';
    end if;
    
    end letter_grade;
    
-- ---------------------------------------------------------
-- Function: round_score
-- Purpose : Rounds a score to the nearest 0.5 (R5)
-- ---------------------------------------------------------
function round_score(p_score number) return number is
begin
 if p_score is null then
 return null;
 end if;
        
-- Divide by 0.5, round to nearest whole number, multiply by 0.5
 return round(p_score / reg_constants_pkg.c_rounding_step) * reg_constants_pkg.c_rounding_step;
end round_score;
    
-- ---------------------------------------------------------
-- Function: student_name (Version 1 - by ID)
-- Purpose : Returns full name or 'Unknown student'
-- ---------------------------------------------------------
function student_name(p_student_id number) return varchar2 is
        
v_name varchar2(100);
begin
select initcap(nvl(first_name, '') || ' ' ||nvl(last_name, '')) into v_name
from students
where student_id = p_student_id;
return v_name;

exception
when no_data_found then
return 'Unknown student';
end student_name;

-- ---------------------------------------------------------
-- Function: student_name (Version 2 - by Name Parts)
-- Purpose : Returns trimmed, proper-cased name from two parts
-- ---------------------------------------------------------
function student_name(p_first_name varchar2, p_last_name varchar2) return varchar2 is
begin
 return initcap(trim(p_first_name) || ' ' || trim(p_last_name));
end student_name;

-- ---------------------------------------------------------
-- Function: seats_left (Version 1 - by ID)
-- Purpose : max_students minus Active enrollments. NULL if not found.
-- ---------------------------------------------------------
function seats_left(p_course_id number) return number is

v_max_students number;
v_active_enrolls number;
    
begin
    select max_students into v_max_students
    from courses
    where course_id = p_course_id;

    select count(*) into v_active_enrolls
    from enrollments
    where course_id = p_course_id and status = reg_constants_pkg.c_status_active;
return v_max_students - v_active_enrolls;
    
exception
 when no_data_found then
 return null;
end seats_left;

-- ---------------------------------------------------------
-- Function: seats_left (Version 2 - by Code)
-- Purpose : Finds ID by code, then calls Version 1.
-- ---------------------------------------------------------
function seats_left(p_course_code varchar2) return number is
v_course_id number;

begin
    begin
        select course_id into v_course_id
        from courses
        where course_code = p_course_code;
        
        exception
            when no_data_found then
            return null;
    end;
        
-- MUST call version 1 instead of repeating the calculation
return seats_left(v_course_id);
end seats_left;

-- ---------------------------------------------------------
-- Function: format_rwf
-- Purpose : Formats a number as text (e.g., RWF 1,500,000)
-- ---------------------------------------------------------
function format_rwf(p_amount number) return varchar2 is
begin
return 'RWF ' || to_char(p_amount, 'FM999,999,999,999');
end format_rwf;

end reg_util_pkg;
/


--one query that calls each function on real rows

set serveroutput on
select s.student_id, reg_util_pkg.student_name(s.student_id) as name_v1,
reg_util_pkg.student_name(s.first_name, s.last_name) as name_v2, reg_util_pkg.seats_left(103) as seats_v1,
reg_util_pkg.seats_left('CS202') as seats_v2, reg_util_pkg.letter_grade(87.5) as grade,
reg_util_pkg.round_score(87.3) as rounded, reg_util_pkg.format_rwf(1500000) as formatted_rwf
from students s
where s.student_id = 1001;

