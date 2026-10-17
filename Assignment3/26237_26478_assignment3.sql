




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