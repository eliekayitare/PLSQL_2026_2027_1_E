-- =========================================
-- TASK A1: SQL recap students with graded enrollments
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================
-- Inner subquery aggregates each student's graded enrollments
-- (score IS NOT NULL), then filters to only those whose average
-- score is 85 or above using HAVING.
-- Outer query ranks the surviving rows with RANK() ordered by
-- average score descending.

select full_name, graded_courses, avg_score, highest_score, rank() over (order by avg_score desc) as score_rank
from (
    -- inner query: aggregate each student's graded enrollments
    select s.first_name || ' ' || s.last_name as full_name,
           count(*) as graded_courses,
           round(avg(e.score), 1) as avg_score,
           max(e.score) as highest_score
    from students s
    join enrollments e on s.student_id = e.student_id
    where e.score is not null
    group by s.student_id, s.first_name, s.last_name
    having round(avg(e.score), 1) >= 85
)
order by score_rank;











-- =========================================
-- TASK A2: PL/SQL basics course fill rate report
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================
-- Uses a numeric FOR loop from course_id 101 to 115 (no cursors),
-- SELECT INTO to fetch each course, %TYPE variables, a CASE to label
-- fill rate, and IF counters to tally each label. Prints one line
-- per course, then the three totals.

set serveroutput on;

declare
    -- course columns, copied from the table's types via %TYPE
    v_course_code courses.course_code%type;
    v_credits courses.credits%type;
    v_max_students courses.max_students%type;

    -- computed values for each course
    v_enrolled number;
    v_fill_rate number;
    v_label varchar2(30);

    -- counters for each label
    v_low_count number := 0;
    v_mod_count number := 0;
    v_high_count number := 0;

begin
    -- loop over every course id from 101 to 115
    for i in 101 .. 115 loop

        -- fetch the course's code, credits and capacity
        select course_code, credits, max_students
        into   v_course_code, v_credits, v_max_students
        from   courses
        where  course_id = i;

        -- count how many students are enrolled in this course
        select count(*)
        into   v_enrolled
        from   enrollments
        where  course_id = i;

        -- fill rate as a percentage, rounded to 1 decimal place
        v_fill_rate := round(v_enrolled / v_max_students * 100, 1);

        -- CASE to label the course by fill rate
        v_label := case
                     when v_fill_rate < 20 then 'Low Demand'
                     when v_fill_rate < 50 then 'Moderate Demand'
                     else 'High Demand'
                   end;

        -- IF statements to increment the correct counter
        if v_label = 'Low Demand' then
            v_low_count := v_low_count + 1;
        elsif v_label = 'Moderate Demand' then
            v_mod_count := v_mod_count + 1;
        else
            v_high_count := v_high_count + 1;
        end if;

        -- print one line per course
        dbms_output.put_line('Course ' || v_course_code ||' | Credits: ' || v_credits ||' | Enrolled: ' || v_enrolled || '/' || v_max_students ||
            ' | Fill: ' || v_fill_rate || '%' ||' | ' || v_label
        );

    end loop;

    -- print the three counters after the loop
    dbms_output.put_line('Low Demand: ' || v_low_count);
    dbms_output.put_line('Moderate Demand: ' || v_mod_count);
    dbms_output.put_line('High Demand: ' || v_high_count);
end;
/












-- =========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================
-- Updates every graded enrollment in Mathematics department courses
-- to status 'Completed', using a subquery on COURSES.department to
-- find the course IDs (no hardcoded IDs). Then checks SQL%FOUND and
-- SQL%ROWCOUNT to confirm what happened. Ends with ROLLBACK so the
-- lab database stays identical COMMIT would have made the change
-- permanent for all database users.

set serveroutput on;

begin
  -- UPDATE: set status = 'Completed' for graded Mathematics enrollments
  update enrollments
  set status = 'Completed'
  where score is not null
    and course_id in (
           select course_id
           from courses
           where department = 'Mathematics'
         );

  -- use SQL%FOUND and SQL%ROWCOUNT to report the outcome
  if sql%found then
    dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
  else
    dbms_output.put_line('No enrollments updated');
  end if;

  -- ROLLBACK to keep database unchanged
  rollback;
  dbms_output.put_line('Changes rolled back');
end;
/










-- =========================================
-- TASK B2: SQL%NOTFOUND
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================

set serveroutput on;

declare
    v_student_id students.student_id%type := 1050;
    v_course_id courses.course_id%type := 105;   -- Change this to 105 for the second run!
begin
    -- Delete the specific enrollment
    delete from enrollments
    where student_id = v_student_id
      and course_id = v_course_id;

    -- Use SQL%NOTFOUND to report the result
    if sql%notfound then
        dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    else
        dbms_output.put_line('Enrollment removed');
    end if;

    -- Rollback so the database state is preserved
    rollback;
    dbms_output.put_line('Changes rolled back');
end;
/








-- =========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================
-- Declares an explicit cursor over the 2024-09-01 cohort, ordered by
-- GPA descending. Uses OPEN, FETCH, EXIT WHEN %NOTFOUND, and CLOSE.
-- A manual counter numbers each row. Handles the case where an error
-- occurs by closing the cursor in the EXCEPTION block.

declare
  cursor c_students is
    select student_id,
           first_name || ' ' || last_name as full_name,
           email,
           gpa
    from students
    where  enrollment_date = date '2024-09-01'
    order by gpa desc;
    
  v_student c_students%rowtype;
  v_counter number := 0;
begin
  open c_students;
  loop
    fetch c_students into v_student;
    exit when c_students%notfound;
    
    v_counter := v_counter + 1;
    dbms_output.put_line(v_counter || '. ' || v_student.full_name ||' (' || v_student.student_id || ') | ' ||
      v_student.email || ' | GPA ' || v_student.gpa);
  end loop;
  close c_students;
exception
  when others then
    if c_students%isopen then
      close c_students;
    end if;
    raise;
end;
/









-- =========================================
-- TASK C2: Cursor Attributes
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================

set serveroutput on;

declare
  cursor c_employees is
    select first_name, last_name, salary
    from employees
    order by salary desc;
    
  v_employee c_employees%rowtype;
begin
  -- Before OPEN
  if c_employees%isopen then
    dbms_output.put_line('Before OPEN, cursor is OPEN');
  else
    dbms_output.put_line('Before OPEN, cursor is CLOSED');
  end if;
  
  open c_employees;
  
  -- After OPEN
  if c_employees%isopen then
    dbms_output.put_line('After OPEN, cursor is OPEN');
  else
    dbms_output.put_line('After OPEN, cursor is CLOSED');
  end if;
  
  -- Fetch top 5
  loop
    exit when c_employees%rowcount = 5;
    fetch c_employees into v_employee;
    exit when c_employees%notfound;
    dbms_output.put_line(c_employees%rowcount || '. ' || v_employee.first_name || ' ' || v_employee.last_name || ' - RWF ' || v_employee.salary);
  end loop;
  
  -- After loop
  dbms_output.put_line('%ROWCOUNT after loop = ' || c_employees%rowcount);
  close c_employees;
  
  -- After CLOSE
  if c_employees%isopen then
    dbms_output.put_line('After CLOSE, cursor is OPEN');
  else
    dbms_output.put_line('After CLOSE, cursor is CLOSED');
  end if;
end;
/