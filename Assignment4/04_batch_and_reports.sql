
-- Phase 3: batch + cursor reports

-- ===========================================
-- PROCEDURE : pr_recalculate_all_gpas
-- Purpose : loop Active students with >= p_min_graded graded courses
-- Params : p_min_graded IN NUMBER DEFAULT 1, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Rules : R7, R8
-- Author : Uwimpuhwe Luce Clemence | ID: 20251IMA036
-- ===========================================

set serveroutput on

create or replace procedure pr_recalculate_all_gpas
(p_min_graded in number default 1, p_changed    out number, p_unchanged  out number) is

v_old number;
v_new number;
v_cnt number;
  
begin
  p_changed   := 0;
  p_unchanged := 0;

  for r in (select student_id from students where status = 'Active') loop
    select count(*) into v_cnt
    from enrollments
    where student_id = r.student_id and score is not NULL;
    continue when v_cnt < p_min_graded;
    
    pr_recalculate_gpa(r.student_id, v_old, v_new);
    
    if v_new <> v_old then
      p_changed := p_changed + 1;
    else
      p_unchanged := p_unchanged + 1;
    end if;
  end loop;
end;
/


--testing pr_recalculate_all_gpas twice

--once with the default 
set serveroutput on

declare 
a number; 
b number;

begin
  pr_recalculate_all_gpas(p_changed=>a, p_unchanged=>b);
  dbms_output.put_line('changed='||a||'  unchanged='||b);
end;
/

--once with named notation(p_min_graded=>3)
set serveroutput on

declare 
a number; 
b number;

begin
  pr_recalculate_all_gpas(p_min_graded=>3, p_changed=>a, p_unchanged=>b);
  dbms_output.put_line('changed='||a||'  unchanged='||b);
end;
/




-- ============================================
-- PROCEDURE: pr_course_report
-- Purpose : explicit outer + parameterized inner cursor report
-- Params  : p_department IN varchar2 DEFAULT NULL (NULL = all)
-- Rules   : R3, R6
-- ============================================

set serveroutput on

create or replace procedure pr_course_report
  (p_department in varchar2 default NULL) is
  cursor c_course is
    select c.course_id, c.course_code, c.course_name,
           c.instructor  -- Directly using the instructor column from courses
      from courses c
     where (p_department is NULL or c.department = p_department)
     order by c.course_code;

  cursor c_enr (p_course_id number) is
    select score
      from enrollments
     where course_id = p_course_id
       and status = 'Active';

  v_c       c_course%ROWTYPE;
  v_score   enrollments.score%TYPE;
  n_graded  number;
  sum_s     number;
  nA number; nB number; nC number; nD number; nF number;
  d_courses number := 0;
  d_graded  number := 0;
  d_sum     number := 0;
begin
  open c_course;
  loop
    fetch c_course into v_c;
    exit when c_course%NOTFOUND;

    d_courses := d_courses + 1;
    n_graded := 0; sum_s := 0;
    nA := 0; nB := 0; nC := 0; nD := 0; nF := 0;

    open c_enr(v_c.course_id);
    loop
      fetch c_enr into v_score;
      exit when c_enr%NOTFOUND;
      if v_score is not NULL then
        n_graded := n_graded + 1;
        sum_s    := sum_s + v_score;
        case fn_letter_grade(v_score)
          when 'A' then nA := nA + 1;
          when 'B' then nB := nB + 1;
          when 'C' then nC := nC + 1;
          when 'D' then nD := nD + 1;
          when 'F' then nF := nF + 1;
        end case;
      end if;
    end loop;
    close c_enr;

    dbms_output.put_line(
      rpad(v_c.course_code || ' - ' || v_c.course_name, 45) ||
      ' | Instr: ' || rpad(nvl(replace(v_c.instructor, chr(10), ' '),'(none)'),25) || ' | Seats: ' || fn_seats_left(v_c.course_id) || ' | Graded: ' || n_graded || ' | Avg: ' || case when n_graded > 0
                         then to_char(round(sum_s/n_graded,2),'FM990.99')
                         else '--' end ||
      ' | A:'||nA||' B:'||nB||' C:'||nC||' D:'||nD||' F:'||nF);

    d_graded := d_graded + n_graded;
    d_sum    := d_sum + sum_s;
  end loop;
  close c_course;

  dbms_output.put_line(rpad('-',120,'-'));
  dbms_output.put_line('Department total: courses='||d_courses||
    '  graded='||d_graded||
    '  avg='||case when d_graded > 0
                  then to_char(round(d_sum/d_graded,2),'FM990.99')
                  else '--' end);
end;
/

--testing pr_course_report
--once with positional notation for 'Computer Science' 
set serveroutput on

begin 
pr_course_report('Computer Science'); 
end;
/

--once with named notation for 'English'
set serveroutput on

begin 
pr_course_report(p_department=>'English'); 
end;
/

--once with no argument
set serveroutput on

begin 
pr_course_report; 
end;
/


