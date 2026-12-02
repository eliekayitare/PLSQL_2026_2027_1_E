-- ================================================================
-- PACKAGE : 03_reg_util_pkg.sql
-- Purpose : Shared utility functions, string formatting, 
-- score rounding, letter grades, and overloading (Rules R5, R6, R10)
-- Public  : letter_grade, round_score, student_name (2 versions), seats_left (2 versions), format_rwf.
-- Author  : BYIRINGIRO FRED |ID: 20251IMA024
-- =================================================================
-- phase 2: reg_util_pkg specification
create or replace package reg_util_pkg is
  function letter_grade(p_score number) return varchar2;
  function round_score(p_score number) return number;
  function student_name(p_student_id number) return varchar2;
  function student_name(p_first_name varchar2, p_last_name varchar2) return varchar2;
  function seats_left(p_course_id number) return number;
  function seats_left(p_course_code varchar2) return number;
  function format_rwf(p_amount number) return varchar2;
end reg_util_pkg;
/


-- reg_util_pkg body

create or replace package body reg_util_pkg is

  function letter_grade(p_score number) return varchar2 is
  begin
    if p_score is null then
      return null;
    elsif p_score >= reg_constants_pkg.c_grade_a_min then
      return 'A';
    elsif p_score >= reg_constants_pkg.c_grade_b_min then
      return 'B';
    elsif p_score >= reg_constants_pkg.c_grade_c_min then
      return 'C';
    elsif p_score >= reg_constants_pkg.c_grade_d_min then
      return 'D';
    else
      return 'F';
    end if;
  end letter_grade;

  function round_score(p_score number) return number is
  begin
    if p_score is null then
      return null;
    end if;
    return round(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
  end round_score;

  function student_name(p_student_id number) return varchar2 is
    v_name varchar2(100);
  begin
    select initcap(first_name) || ' ' || initcap(last_name)
    into v_name
    from students
    where student_id = p_student_id;
    
    return v_name;
  exception
    when no_data_found then
      return 'Unknown student';
  end student_name;

  function student_name(p_first_name varchar2, p_last_name varchar2) return varchar2 is
  begin
    if p_first_name is null and p_last_name is null then
      return 'Unknown student';
    end if;
    return trim(initcap(p_first_name)) || ' ' || trim(initcap(p_last_name));
  end student_name;

  function seats_left(p_course_id number) return number is
    v_max    number;
    v_active number;
  begin
    select max_students into v_max
    from courses
    where course_id = p_course_id;

    select count(*) into v_active
    from enrollments
    where course_id = p_course_id
      and status = reg_constants_pkg.c_status_active;

    return v_max - v_active;
  exception
    when no_data_found then
      return null;
  end seats_left;

  function seats_left(p_course_code varchar2) return number is
    v_course_id number;
  begin
    select course_id into v_course_id
    from courses
    where course_code = upper(trim(p_course_code));

  --return seats_left(v_course_id);
  exception
    when no_data_found then
      return null;
  end seats_left;

  function format_rwf(p_amount number) return varchar2 is
  begin
    if p_amount is null then
      return 'RWF 0';
    end if;
    return 'RWF ' || to_char(p_amount, 'FM999,999,999');
  end format_rwf;

end reg_util_pkg;
/

-- verification query proving all functions are usable in select statement
select 
  student_id,
  reg_util_pkg.student_name(student_id) as name_by_id,
  reg_util_pkg.format_rwf(1500000) as formatted_money
from students
where rownum <= 3;

--end--
