-- =========================================
-- FUNCTION: fn_letter_grade
-- Purpose: converts a score to a letter grade
-- Params: p_score IN NUMBER
-- Returns: VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules: R6
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace function fn_letter_grade(p_score in number)
return varchar2 is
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

-- =========================================
-- FUNCTION: fn_student_name
-- Purpose: returns first and last name of a student
-- Params: p_student_id IN students.student_id%type
-- Returns: VARCHAR2, or 'Unknown student' if not found
-- Rules: None
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace function fn_student_name(p_student_id in students.student_id%type)
return varchar2 is
 v_name varchar2(100);
begin
 select first_name || ' ' || last_name
 into v_name
 from students
 where student_id = p_student_id;
 
 return v_name;
exception
 when no_data_found then
  return 'Unknown student';
end;
/

-- =========================================
-- FUNCTION: fn_seats_left
-- Purpose: returns max_students minus the number of Active enrollments
-- Params: p_course_id IN courses.course_id%type
-- Returns: NUMBER, or NULL if course does not exist
-- Rules: R3
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace function fn_seats_left(p_course_id in courses.course_id%type)
return number is
 v_max_students number;
 v_enrolled number;
begin
 select max_students
 into v_max_students
 from courses
 where course_id = p_course_id;
 
 select count(*)
 into v_enrolled
 from enrollments
 where course_id = p_course_id and status = 'Active';
 
 return v_max_students - v_enrolled;
exception
 when no_data_found then
  return null;
end;
/

-- =========================================
-- FUNCTION: fn_avg_score
-- Purpose: returns the average score of an enrollment
-- Params: p_student_id IN enrollments.student_id%type, p_course_id IN enrollments.course_id%type
-- Returns: NUMBER, or NULL if no score
-- Rules: R7
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace function fn_avg_score(p_student_id in enrollments.student_id%type, p_course_id in enrollments.course_id%type)
return number is
 v_avg number;
begin
 select avg(score)
 into v_avg
 from enrollments
 where student_id = p_student_id and course_id = p_course_id;
 
 return v_avg;
exception
 when others then
  return null;
end;
/

-- =========================================
-- FUNCTION: fn_calc_gpa
-- Purpose: calculates GPA from average score / 25
-- Params: p_student_id IN students.student_id%type
-- Returns: NUMBER, or NULL if no scores
-- Rules: R7
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace function fn_calc_gpa(p_student_id in students.student_id%type)
return number is
 v_avg_score number;
begin
 select avg(score)
 into v_avg_score
 from enrollments
 where student_id = p_student_id and score is not null;
 
 if v_avg_score is null then
  return null;
 else
  return round(v_avg_score / 25, 2);
 end if;
end;
/

-- =========================================
-- Test Block: Run all functions in one SELECT
-- =========================================
select course_code, 
       course_name, 
       fn_seats_left(course_id) as seats_left 
from courses 
where course_id in (101, 102, 103);

select fn_letter_grade(92.5) as grade_a,
       fn_letter_grade(87.3) as grade_b,
       fn_letter_grade(91.2) as grade_c,
       fn_letter_grade(105) as grade_invalid,
       fn_letter_grade(null) as grade_null
from dual;