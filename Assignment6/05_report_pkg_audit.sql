-- =========================================
-- Phase 4: Audit Report
-- Student: Ikaze Regis | ID: 28757
-- =========================================
set serveroutput on;

-- Re-create the report_pkg specification with the new procedure
create or replace package report_pkg is
 -- 4.1 Tuition functions
 function tuition_for_student(p_student_id number) return number;
 function tuition_for_credits(p_credits number) return number;

 -- 4.2 Student Transcript
 procedure student_transcript(p_student_id number);

 -- 4.3 Course Report
 procedure course_report(p_department varchar2 default null);

 -- 4.4 Audit Report (NEW)
 procedure audit_report(p_since in timestamp default trunc(systimestamp));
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
  cursor c_courses is
   select course_id, course_code, course_name, instructor
   from courses
   where (p_department is null or department = p_department)
   order by course_code;
   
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
   
   v_graded := 0; v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
   v_seats := reg_util_pkg.seats_left(v_course.course_id);
   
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

 -- 4.4 Audit Report (NEW)
 procedure audit_report(p_since in timestamp default trunc(systimestamp)) is
  cursor c_enrollments is
   select distinct enrollment_id
   from enrollment_audit
   where changed_at >= p_since
   order by enrollment_id;
   
  cursor c_audit(p_enrollment_id number) is
   select a.*, s.first_name || ' ' || s.last_name as student_name, c.course_code
   from enrollment_audit a
   join enrollments e on a.enrollment_id = e.enrollment_id
   join students s on e.student_id = s.student_id
   join courses c on e.course_id = c.course_id
   where a.enrollment_id = p_enrollment_id
   and a.changed_at >= p_since
   order by a.changed_at;
   
  v_enrollment_id number;
  v_count_i number := 0;
  v_count_u number := 0;
  v_count_d number := 0;
  v_action varchar2(20);
  v_details varchar2(400);
 begin
  dbms_output.put_line('=========================================');
  dbms_output.put_line('Audit Report since ' || to_char(p_since, 'YYYY-MM-DD HH24:MI:SS'));
  dbms_output.put_line('=========================================');
  
  open c_enrollments;
  loop
   fetch c_enrollments into v_enrollment_id;
   exit when c_enrollments%notfound;
   
   for r in c_audit(v_enrollment_id) loop
    -- Determine action
    if r.action = 'I' then
     v_action := 'I';
     v_count_i := v_count_i + 1;
     v_details := 'status ' || nvl(r.new_status, 'NULL') || ' | score ' || nvl(to_char(r.new_score), 'NULL') || ' | grade ' || nvl(r.new_grade, 'NULL');
    elsif r.action = 'U' then
     v_action := 'U';
     v_count_u := v_count_u + 1;
     v_details := 'score ' || nvl(to_char(r.old_score), 'NULL') || ' -> ' || nvl(to_char(r.new_score), 'NULL') || 
                  ' | grade ' || nvl(r.old_grade, 'NULL') || ' -> ' || nvl(r.new_grade, 'NULL');
    else
     v_action := 'D';
     v_count_d := v_count_d + 1;
     v_details := 'status ' || nvl(r.old_status, 'NULL');
    end if;
    
    dbms_output.put_line('Enrollment ' || v_enrollment_id || ' | ' || r.student_name || ' | ' || r.course_code);
    dbms_output.put_line(v_action || ' | ' || v_details || ' | by ' || r.changed_by || ' at ' || to_char(r.changed_at, 'HH24:MI:SS'));
    dbms_output.put_line('-----------------------------------------');
   end loop;
  end loop;
  close c_enrollments;
  
  dbms_output.put_line('Summary: ' || v_count_i || ' inserts, ' || v_count_u || ' updates, ' || v_count_d || ' deletes');
  dbms_output.put_line('=========================================');
 end audit_report;

end report_pkg;
/