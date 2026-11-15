-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a detailed report of courses and enrollments
-- Params : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : None
-- Rules : R3 (uses fn_seats_left), R6
-- ===========================================
create or replace procedure pr_course_report (p_department in varchar2 default null) is
 cursor c_courses is
  select course_id, course_code, course_name, instructor
  from courses
  where p_department is null or department = p_department
  order by course_code;
  
 cursor c_enrollments (p_c_id number) is
  select score, grade from enrollments where course_id = p_c_id;
  
 v_grade enrollments.grade%type;
 v_score enrollments.score%type;
 v_count_graded number;
 v_sum_score number;
 v_avg_score number;
 v_a number; v_b number; v_c number; v_d number; v_f number;
 v_dept_total number := 0;
begin
 -- loop through the outer cursor (courses)
 for r_course in c_courses loop
  v_count_graded := 0; v_sum_score := 0;
  v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
  
  -- loop through the inner cursor (enrollments for this course)
  open c_enrollments(r_course.course_id);
  loop
   fetch c_enrollments into v_score, v_grade;
   exit when c_enrollments%notfound;
   
   -- count the grade distribution
   if v_grade = 'A' then v_a := v_a + 1;
   elsif v_grade = 'B' then v_b := v_b + 1;
   elsif v_grade = 'C' then v_c := v_c + 1;
   elsif v_grade = 'D' then v_d := v_d + 1;
   elsif v_grade = 'F' then v_f := v_f + 1;
   end if;
   
   -- calculate average if there is a score
   if v_score is not null then
    v_count_graded := v_count_graded + 1;
    v_sum_score := v_sum_score + v_score;
   end if;
  end loop;
  close c_enrollments;
  
  -- calculate the average for this course
  if v_count_graded > 0 then v_avg_score := round(v_sum_score / v_count_graded, 2);
  else v_avg_score := null; end if;
  
  -- print the course row
  dbms_output.put_line('Course: ' || r_course.course_code || ' - ' || r_course.course_name);
  dbms_output.put_line('  Instructor: ' || r_course.instructor || ' | Seats Left: ' || fn_seats_left(r_course.course_id));
  dbms_output.put_line('  Graded: ' || v_count_graded || ' | Avg Score: ' || nvl(to_char(v_avg_score), 'N/A'));
  dbms_output.put_line('  Grades -> A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f);
  dbms_output.put_line('-------------------------------------------');
  
  v_dept_total := v_dept_total + v_count_graded;
 end loop;
 
 -- print the department total
 dbms_output.put_line('Department Total Graded Enrollments: ' || v_dept_total);
end;
/


set serveroutput on;

begin
 pr_course_report('Computer Science');
end;
/