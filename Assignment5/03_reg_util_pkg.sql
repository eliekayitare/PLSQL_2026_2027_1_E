-- =========================================
-- PACKAGE: reg_util_pkg
-- Purpose: Shared utility functions and overloading
-- Public: letter_grade, round_score, student_name (2 versions), seats_left (2 versions), format_rwf
-- Author: Ikaze Regis | ID: 28757
-- =========================================
create or replace package reg_util_pkg is
 -- 1. Convert score to letter grade
 function letter_grade(p_score number) return varchar2;
 
 -- 2. Round score to nearest 0.5
 function round_score(p_score number) return number;
 
 -- 3. Get student name by ID (Version 1)
 function student_name(p_student_id number) return varchar2;
 
 -- 4. Get student name from parts (Version 2)
 function student_name(p_first_name varchar2, p_last_name varchar2) return varchar2;
 
 -- 5. Get seats left by course ID (Version 1)
 function seats_left(p_course_id number) return number;
 
 -- 6. Get seats left by course code (Version 2)
 function seats_left(p_course_code varchar2) return number;
 
 -- 7. Format an amount as RWF text
 function format_rwf(p_amount number) return varchar2;
end reg_util_pkg;
/

create or replace package body reg_util_pkg is

 function letter_grade(p_score number) return varchar2 is
 begin
  if p_score is null then return null; end if;
  if p_score >= reg_constants_pkg.c_grade_a_min then return 'A';
  elsif p_score >= reg_constants_pkg.c_grade_b_min then return 'B';
  elsif p_score >= reg_constants_pkg.c_grade_c_min then return 'C';
  elsif p_score >= reg_constants_pkg.c_grade_d_min then return 'D';
  else return 'F'; end if;
 end;

 function round_score(p_score number) return number is
 begin
  if p_score is null then return null; end if;
  return round(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
 end;

 function student_name(p_student_id number) return varchar2 is
  v_name varchar2(100);
 begin
  select first_name || ' ' || last_name into v_name from students where student_id = p_student_id;
  return v_name;
 exception
  when no_data_found then return 'Unknown student';
 end;

 function student_name(p_first_name varchar2, p_last_name varchar2) return varchar2 is
 begin
  return initcap(trim(p_first_name)) || ' ' || initcap(trim(p_last_name));
 end;

 function seats_left(p_course_id number) return number is
  v_max number;
  v_enrolled number;
 begin
  select max_students into v_max from courses where course_id = p_course_id;
  select count(*) into v_enrolled from enrollments where course_id = p_course_id and status = reg_constants_pkg.c_status_active;
  return v_max - v_enrolled;
 exception
  when no_data_found then return null;
 end;

 function seats_left(p_course_code varchar2) return number is
  v_course_id courses.course_id%type;
 begin
  begin
   select course_id into v_course_id from courses where upper(course_code) = upper(p_course_code);
  exception
   when no_data_found then return null;
  end;
  -- Call version 1 (the NUMBER version) instead of repeating the calculation
  return seats_left(v_course_id); 
 end;

 function format_rwf(p_amount number) return varchar2 is
 begin
  return 'RWF ' || to_char(p_amount, '999,999,999');
 end;

end reg_util_pkg;
/





-- Test block for Phase 2
select reg_util_pkg.letter_grade(92.3) as grade,
       reg_util_pkg.round_score(87.3) as rounded,
       reg_util_pkg.student_name(1001) as student_by_id,
       reg_util_pkg.student_name(' alice ', ' SMITH ') as student_by_parts,
       reg_util_pkg.seats_left(101) as seats_by_id,
       reg_util_pkg.seats_left('CS101') as seats_by_code,
       reg_util_pkg.format_rwf(1500000) as formatted_tuition
from dual;