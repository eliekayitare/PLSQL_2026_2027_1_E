-- =========================================
-- PACKAGE: report_pkg
-- Purpose: Reports and tuition calculations
-- Public: tuition_for_student, tuition_for_credits, student_transcript, course_report
-- Author: Ikaze Regis | ID: 28757
-- =========================================
create or replace package report_pkg is
 -- 4.1 Tuition functions
 function tuition_for_student(p_student_id number) return number;
 function tuition_for_credits(p_credits number) return number;

 -- 4.2 Student Transcript
 procedure student_transcript(p_student_id number);

 -- 4.3 Course Report
 procedure course_report(p_department varchar2 default null);
end report_pkg;
/

create or replace package body report_pkg is

 -- 4.1 Tuition functions
 function tuition_for_credits(p_credits number) return number is
 begin
  return p_credits * reg_constants_pkg.c_tuition_per_credit;
 end tuition_for_credits;

 function tuition_for_student(p_student_id number) return number is
  v_credits number;
 begin
  select nvl(sum(c.credits), 0)
  into v_credits
  from enrollments e
  join courses c on e.course_id = c.course_id
  where e.student_id = p_student_id and e.status = reg_constants_pkg.c_status_active;
  
  -- Call tuition_for_credits instead of repeating the calculation
  return tuition_for_credits(v_credits);
 end tuition_for_student;

 -- 4.2 Student Transcript
 procedure student_transcript(p_student_id number) is
  v_student_name varchar2(100);
  v_gpa number;
  v_total_credits number := 0;
 begin
  v_student_name := reg_util_pkg.student_name(p_student_id);
  select gpa into v_gpa from students where student_id = p_student_id;

  dbms_output.put_line('=========================================');
  dbms_output.put_line('Transcript for: ' || v_student_name);
  dbms_output.put_line('=========================================');
  dbms_output.put_line(rpad('Code', 10) || rpad('Course Name', 30) || rpad('Credits', 8) || rpad('Score', 8) || 'Grade');
  dbms_output.put_line('--------------------------------------------------------------------------');

  -- Cursor FOR loop over enrollments
  for rec in (
   select c.course_code, c.course_name, c.credits, e.score
   from enrollments e
   join courses c on e.course_id = c.course_id
   where e.student_id = p_student_id and e.status = reg_constants_pkg.c_status_active
   order by c.course_code
  ) loop
   v_total_credits := v_total_credits + rec.credits;
   
   dbms_output.put_line(
    rpad(rec.course_code, 10) || 
    rpad(rec.course_name, 30) || 
    rpad(rec.credits, 8) || 
    rpad(nvl(to_char(rec.score), 'Not graded'), 8) || 
    nvl(reg_util_pkg.letter_grade(rec.score), '-')
   );
  end loop;

  dbms_output.put_line('--------------------------------------------------------------------------');
  dbms_output.put_line('GPA: ' || nvl(to_char(v_gpa), 'N/A'));
  dbms_output.put_line('Total Credits: ' || v_total_credits);
  dbms_output.put_line('Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  dbms_output.put_line('=========================================');
 end student_transcript;

 -- 4.3 Course Report
 procedure course_report(p_department varchar2 default null) is
  -- Outer cursor over courses
  cursor c_courses is
   select course_id, course_code, course_name, instructor
   from courses
   where (p_department is null or department = p_department)
   order by course_code;
   
  -- Inner cursor over enrollments (parameterized)
  cursor c_enrollments(p_course_id courses.course_id%type) is
   select score
   from enrollments
   where course_id = p_course_id and status = reg_constants_pkg.c_status_active;
   
  v_course c_courses%rowtype;
  v_seats number;
  v_graded number;
  v_a number; v_b number; v_c number; v_d number; v_f number;
  v_grade varchar2(2);
 begin
  dbms_output.put_line('=========================================');
  dbms_output.put_line('Course Report: ' || nvl(p_department, 'ALL DEPARTMENTS'));
  dbms_output.put_line('=========================================');
  
  open c_courses;
  loop
   fetch c_courses into v_course;
   exit when c_courses%notfound;
   
   -- Reset counters
   v_graded := 0; v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
   v_seats := reg_util_pkg.seats_left(v_course.course_id);
   
   -- Inner loop
   for enr in c_enrollments(v_course.course_id) loop
    if enr.score is not null then
     v_graded := v_graded + 1;
     v_grade := reg_util_pkg.letter_grade(enr.score);
     case v_grade
      when 'A' then v_a := v_a + 1;
      when 'B' then v_b := v_b + 1;
      when 'C' then v_c := v_c + 1;
      when 'D' then v_d := v_d + 1;
      else v_f := v_f + 1;
     end case;
    end if;
   end loop;
   
   dbms_output.put_line(v_course.course_code || ' - ' || v_course.course_name);
   dbms_output.put_line('  Instructor: ' || v_course.instructor);
   dbms_output.put_line('  Seats Left: ' || v_seats);
   dbms_output.put_line('  Graded: ' || v_graded);
   dbms_output.put_line('  Grades: A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);
   dbms_output.put_line('-----------------------------------------');
  end loop;
  close c_courses;
 end course_report;

end report_pkg;
/




set serveroutput on;

-- 4.1: Tuition for students 1001 to 1010
select s.student_id, 
       s.first_name || ' ' || s.last_name as student_name,
       report_pkg.tuition_for_student(s.student_id) as tuition
from students s
where s.student_id between 1001 and 1010
order by s.student_id;

-- 4.2: Transcript for student 1001
begin
 report_pkg.student_transcript(1001);
end;
/

-- 4.3: Course Report for Computer Science
begin
 report_pkg.course_report('Computer Science');
end;
/