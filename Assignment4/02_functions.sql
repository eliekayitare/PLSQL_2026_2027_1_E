
--Phase 1: Helper Functions

-- ===========================================
-- FUNCTION: fn_letter_grade 
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace function fn_letter_grade (p_score in number)
return varchar2 is

begin

if p_score is NULL then return NULL;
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
-- Purpose : first and last name or unknown student
-- Params : p_student_id in students.student_id%type
-- Returns : Varchar2 , 'Unknown student' if p_student_id does not exist.
-- Rules : 
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace function fn_student_name
(p_student_id in students.student_id%type) return varchar2 is
  
v_first students.first_name%type;
v_last  students.last_name%type;

begin

select first_name, last_name into v_first, v_last
from students
where student_id = p_student_id;
return v_first || ' ' || v_last;

exception
when no_data_found then 
return 'Unknown student';
end;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : max_students - count of active enrollments
-- Params :p_course_id in courses.course_id%type
-- Returns : number, Null if course does not exist
-- Rules : R3
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on
create or replace function fn_seats_left (p_course_id in courses.course_id%type) 
return number is

v_max courses.max_students%type;
v_cnt number;

begin

select max_students into v_max
from courses
where course_id = p_course_id;

select count(*) into v_cnt
from enrollments
where course_id = p_course_id and status = 'Active';
return v_max - v_cnt;
exception
  when no_data_found then return NULL;
end;
/


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : avg of graded scores (to 2 decimal places), null otherwise
-- Params : p_student_id in students.student_id%type
-- Returns : number
-- Rules : R7
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace function fn_student_average
(p_student_id in students.student_id%type) 
return number is

v_avg number;

begin

select avg(score) into v_avg
from enrollments
where student_id = p_student_id and score is not NULL;
return round(v_avg, 2);
end;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : 'OK', or the first rule that fails, checked in this order: 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE' (R1), 'COURSE NOT FOUND', 'ALREADY ENROLLED' (R2), 'COURSE FULL' (R3, use fn_seats_left), 'GPA TOO LOW' (R4).
-- Params : p_student_id in students.student_id%type, p_course_id in courses.course_id%type
-- Returns : varchar2
-- Rules : R1, R2, R3, R4
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace function fn_can_enroll
(p_student_id in students.student_id%type, p_course_id  in courses.course_id%type) return varchar2 is

v_status students.status%type;
v_gpa    students.gpa%type;
v_dummy  number;
v_level  number;
v_cnt    number;
v_course_code courses.course_code%type;

begin

  begin
    select status, gpa into v_status, v_gpa
    from students
    where student_id = p_student_id;
    
  exception
    when no_data_found then 
    return 'STUDENT NOT FOUND';
  end;

  if v_status <> 'Active' then 
return 'STUDENT NOT ACTIVE'; 
end if;

  begin
    select course_code into v_course_code
     from courses
     where course_id = p_course_id;
    
  exception
    when no_data_found then return 'COURSE NOT FOUND';
  end;

 select count(*) into v_cnt
   from enrollments
   where student_id = p_student_id and course_id  = p_course_id;
  
  if v_cnt > 0 then 
  return 'ALREADY ENROLLED'; 
  end if;

  if fn_seats_left(p_course_id) <= 0 then 
  return 'COURSE FULL'; 
  end if;

v_level := to_number(regexp_substr(v_course_code, '[0-9]'));

  if v_level = 5 and nvl(v_gpa,0) < 3.0 then 
  return 'GPA TOO LOW'; 
  end if;
  
  return 'OK';
end;
/

--one select statement that calls each function at least once on real rows.
set serveroutput on

select c.course_code, fn_seats_left(c.course_id) as seats_left, fn_student_name(1001) as s1001_name, fn_student_average(1001) as s1001_avg, fn_letter_grade(87.3) as grade_87_3,
fn_can_enroll(1010, 103) as can_1010_103

from courses c
where ROWNUM <= 5;

