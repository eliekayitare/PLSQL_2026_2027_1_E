




set serveroutput on;

-- ===========================================
-- TASK A1: Plain SQL Graded Student Rankings
-- Student: Anthony Ondo & Christian Waston | ID: 26237 & 26478
-- ===========================================

select 
   s.first_name || ' ' || s.last_name as student_name,
   count(e.course_id) as graded_courses_count,
   round(avg(e.score), 1) as average_score,
   max(e.score) as highest_score,
   rank() over (order by avg(e.score) desc) as score_rank
from students s
join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85
order by score_rank;


-- ===========================================
-- TASK A2: PL/SQL Fundamentals Course Fill Rates (No Cursors)
-- Student: Anthony Ondo & Christian Waston | ID: 26237 & 26478
-- ===========================================

declare
   v_code courses.course_code%type;
   v_credits courses.credits%type;
   v_max courses.max_students%type;
   v_enrolled number;
   v_fill_rate number;
   v_label varchar2(30);
   
   v_low_count number := 0;
   v_mod_count number := 0;
   v_high_count number := 0;
begin
   dbms_output.put_line(rpad('Course Code', 15) || rpad('Credits', 10) || rpad('Enrolled', 12) || rpad('Fill Rate', 12) || 'Demand Label');
   dbms_output.put_line(rpad('-', 65, '-'));

   for v_course_id in 101 .. 115 loop
      begin
         -- Fetch course details using SELECT INTO and %TYPE variables
         select course_code, credits, max_students
         into v_code, v_credits, v_max
         from courses
         where course_id = v_course_id;

         
         select count(*)
         into v_enrolled
         from enrollments
         where course_id = v_course_id;

         
         if v_max > 0 then
            v_fill_rate := round((v_enrolled / v_max) * 100, 1);
         else
            v_fill_rate := 0;
         end if;

         
         v_label := case 
            when v_fill_rate < 20 then 'Low Demand'
            when v_fill_rate >= 20 and v_fill_rate < 50 then 'Moderate Demand'
            else 'High Demand'
         end;

         
         if v_label = 'Low Demand' then
            v_low_count := v_low_count + 1;
         elsif v_label = 'Moderate Demand' then
            v_mod_count := v_mod_count + 1;
         else
            v_high_count := v_high_count + 1;
         end if;

         
         dbms_output.put_line(
            rpad(v_code, 15) || 
            rpad(to_char(v_credits), 10) || 
            rpad(to_char(v_enrolled), 12) || 
            rpad(to_char(v_fill_rate) || '%', 12) || 
            v_label
         );

      exception
         when no_data_found then
            
            null;
      end;
   end loop;

   dbms_output.put_line(rpad('-', 65, '-'));
   dbms_output.put_line('Summary Counts:');
   dbms_output.put_line('- Low Demand (< 20%): ' || v_low_count);
   dbms_output.put_line('- Moderate Demand (20% to < 50%): ' || v_mod_count);
   dbms_output.put_line('- High Demand (>= 50%): ' || v_high_count);
end;
/



-- ===========================================
-- TASK B1: Implicit Cursor with UPDATE, SQL%FOUND, and SQL%ROWCOUNT
-- Student: Anthony Ondo & Christian Waston | ID: 26237 & 26478
-- ===========================================


declare
begin

   update enrollments
   set status = 'Completed'
   where score is not null
     and course_id in (
        select course_id 
        from courses 
        where department = 'Mathematics'
     );

   if sql%found then
      dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
   else
      dbms_output.put_line('No enrollments updated');
   end if;

   rollback;
   dbms_output.put_line('Changes rolled back');
end;
/


-- ===========================================
-- TASK B2: Implicit Cursor with DELETE and SQL%NOTFOUND
-- Student: Anthony Ondo & Christian Waston | ID: 26237 & 26478
-- ===========================================

declare
   v_student_id number := 1050; -- Change to test: 1050 for run 1, then 1050 for run 2
   v_course_id  number := 999;  -- Change to test: 999 first (non-existent), then 105 (existent)
begin

   delete from enrollments
   where student_id = v_student_id
     and course_id = v_course_id;

   if sql%notfound then
      dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
   else
      dbms_output.put_line('Enrollment removed');
   end if;

   rollback;
   dbms_output.put_line('Changes rolled back');
end;
/

/* 
   Explanation for SQL%ISOPEN:
   =================================================
   SQL%ISOPEN always returns FALSE for implicit cursors because Oracle automatically 
   manages the entire steps (Open, Fetch, and Close) behind the scenes in a single 
   server execution step. By the time control returns to the PL/SQL block after a DML 
   statement (like UPDATE or DELETE), the implicit cursor has already been automatically 
   closed by the database engine, meaning it is never left open
*/






-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE and %ROWTYPE
-- Student: Anthony Ondo & Christian Waston | ID: 26237 & 26478
-- ===========================================


declare
   cursor c_cohort_students is
      select student_id, first_name, last_name, email, gpa
      from students
      where enrollment_date = date '2024-09-01'
      order by gpa desc;
      
   v_student c_cohort_students%rowtype;
   v_count number := 0;
   v_total_gpa number := 0;
   v_avg_gpa number := 0;
begin

   open c_cohort_students;
   
   loop
      fetch c_cohort_students into v_student;
      exit when c_cohort_students%notfound;
      
      v_count := v_count + 1;
      v_total_gpa := v_total_gpa + coalesce(v_student.gpa, 0);
      
      dbms_output.put_line(
         v_count || '. ' || 
         v_student.first_name || ' ' || v_student.last_name || 
         ' (' || v_student.student_id || ') | ' || 
         v_student.email || ' | GPA ' || 
         to_char(v_student.gpa, '99.9')
      );
   end loop;
   
   --close explicit cursor
   close c_cohort_students;
   
   --calculate average GPA inside the code (not using SQL AVG function)
   if v_count > 0 then
      v_avg_gpa := round(v_total_gpa / v_count, 2);
   else
      v_avg_gpa := 0;
   end if;
   
   dbms_output.put_line(rpad('-', 50, '-'));
   dbms_output.put_line('Total Students in Cohort: ' || v_count);
   dbms_output.put_line('Cohort Average GPA: ' || v_avg_gpa);

exception
   when others then
      --safety rule: Close cursor in exception block if it remains open
      if c_cohort_students%isopen then
         close c_cohort_students;
      end if;
      raise;
end;
/


-- ===========================================
-- TASK C2: Cursor Attributes (%ISOPEN and %ROWCOUNT)
-- Student: Anthony Ondo & Christian Waston | ID: 26237 & 26478
-- ===========================================

declare
   cursor c_cohort_students is
      select student_id, first_name, last_name, email, gpa
      from students
      where enrollment_date = date '2024-09-01'
      order by gpa desc;
      
   v_student c_cohort_students%rowtype;
   v_count number := 0;
   v_total_gpa number := 0;
   v_avg_gpa number := 0;
begin

   open c_cohort_students;
   
   loop
      fetch c_cohort_students into v_student;
      exit when c_cohort_students%notfound;
      
      v_count := v_count + 1;
      v_total_gpa := v_total_gpa + coalesce(v_student.gpa, 0);
      
      dbms_output.put_line(
         v_count || '. ' || 
         v_student.first_name || ' ' || v_student.last_name || 
         ' (' || v_student.student_id || ') | ' || 
         v_student.email || ' | GPA ' || 
         to_char(v_student.gpa, '99.9')
      );
   end loop;
   
   --close explicit cursor
   close c_cohort_students;
   
   --calculate average GPA inside the code (not using SQL AVG function)
   if v_count > 0 then
      v_avg_gpa := round(v_total_gpa / v_count, 2);
   else
      v_avg_gpa := 0;
   end if;
   
   dbms_output.put_line(rpad('-', 50, '-'));
   dbms_output.put_line('Total Students in Cohort: ' || v_count);
   dbms_output.put_line('Cohort Average GPA: ' || v_avg_gpa);

exception
   when others then
      --safety rule: Close cursor in exception block if it remains open
      if c_cohort_students%isopen then
         close c_cohort_students;
      end if;
      raise;
end;
/






















