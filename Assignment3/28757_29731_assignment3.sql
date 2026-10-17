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









-- =========================================
-- TASK D1: Course Roster
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================

declare
  -- outer: the three courses of interest
  cursor c_courses is
    select course_id, course_name
    from courses
    where course_id in (101, 103, 110)
    order by course_id;
    
  -- inner: roster per course, ordered by score (highest first, NULLs last)
  cursor c_roster(p_course_id courses.course_id%type) is
    select s.first_name || ' ' || s.last_name as full_name, e.score, e.grade
    from enrollments e
    join students s on s.student_id = e.student_id
    where e.course_id = p_course_id
    order by e.score desc nulls last;
    
  -- counters for the current course
  v_total number;
  v_graded number;
  v_avg_score number;
begin
  for course_rec in c_courses loop
    dbms_output.put_line('Course: ' || course_rec.course_name || ' (' || course_rec.course_id || ')');

    -- reset counters per course
    v_total := 0;
    v_graded := 0;
    v_avg_score := 0;
    
    -- inner cursor FOR loop
    for r in c_roster(course_rec.course_id) loop
      v_total := v_total + 1;
      
      -- print each row
      if r.score is null then
        dbms_output.put_line('  ' || r.full_name || ' | Not graded | ' || nvl(r.grade, '-'));
      else
        dbms_output.put_line('  ' || r.full_name || ' | ' || r.score || ' | ' || nvl(r.grade, '-'));
        v_graded := v_graded + 1;
        v_avg_score := v_avg_score + r.score;
      end if;
    end loop;
    
    -- after inner loop: print summary for this course
    if v_total = 0 then
      dbms_output.put_line('  No students enrolled');
    else
      dbms_output.put_line('Total students: ' || v_total);
      dbms_output.put_line('Graded: ' || v_graded);
      if v_graded > 0 then
        dbms_output.put_line('Average (graded): ' || round(v_avg_score / v_graded, 2));
      else
        dbms_output.put_line('Average (graded): N/A');
      end if;
    end if;
  end loop;
end;
/












-- =========================================
-- TASK D2: Staff Above Their Department Average
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================

declare
  cursor c_departments is
    select department_name
    from departments
    order by department_name;
    
  cursor c_above_avg(p_department varchar2, p_min_salary number) is
    select first_name || ' ' || last_name as full_name, salary
    from employees
    where department = p_department
    and salary > p_min_salary
    order by salary desc;
    
  v_avg_salary number;
  v_dept_count number;
  v_total_count number := 0;
begin
  for dept in c_departments loop
    dbms_output.put_line('Department: ' || dept.department_name);
    
    -- compute the department's average salary (0 if empty)
    select nvl(round(avg(salary), 2), 0)
    into v_avg_salary
    from employees
    where department = dept.department_name;
    
    dbms_output.put_line('Average Salary: RWF ' || v_avg_salary);
    dbms_output.put_line('Employees above average:');
    
    v_dept_count := 0;
    
    -- inner cursor FOR loop
    for emp in c_above_avg(dept.department_name, v_avg_salary) loop
      v_dept_count  := v_dept_count  + 1;
      v_total_count := v_total_count + 1;
      dbms_output.put_line('  ' || emp.full_name || ' | RWF ' || emp.salary ||' (+' || (emp.salary - v_avg_salary) || ' above avg)');
    end loop;
    
    if v_dept_count = 0 then
      dbms_output.put_line(' No staff in this department');
    end if;
  end loop;
  
  dbms_output.put_line('Total above-average employees across all departments: ' || v_total_count);
end;
/














-- =========================================
-- TASK E1: One Cursor, Three Reports
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================

declare
    -- The reference cursor
    v_cursor sys_refcursor;
    
    -- The report type variable (CHANGE THIS VALUE FOR EACH RUN)
    v_report varchar2(20) := 'UNKNOWN'; 
    
    -- Variables to fetch into (must match the SELECT columns)
    v_student_id students.student_id%type;
    v_full_name varchar2(200);
    v_gpa students.gpa%type;
    v_enrollment students.enrollment_date%type;

begin
    -- Determine which query to open based on v_report
    if v_report = 'HONOURS' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from students
            where gpa >= 3.7
            order by gpa desc;
            
    elsif v_report = 'PROBATION' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from students
            where gpa < 3.0
            order by gpa asc;
            
    elsif v_report = 'NEW_INTAKE' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from students
            where enrollment_date >= date '2024-09-01'
            order by enrollment_date desc;
            
    else
        -- Unknown report type: print message and exit before opening cursor
        dbms_output.put_line('Unknown report type');
        return; 
    end if;

    -- Print a header
    dbms_output.put_line('Report: ' || v_report);

    -- Common fetch loop for all reports
    loop
        fetch v_cursor into v_student_id, v_full_name, v_gpa, v_enrollment;
        exit when v_cursor%notfound;
        
        dbms_output.put_line(v_student_id || ' | ' || v_full_name || ' | GPA ' || v_gpa || ' | ' || to_char(v_enrollment, 'DD-MON-YY')
        );
    end loop;

    -- Print count and close
    dbms_output.put_line('Row count: ' || v_cursor%rowcount);
    close v_cursor;
end;
/













-- =========================================
-- TASK F1: Score Curve for Introduction to Programming
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================

set serveroutput on;

declare
  cursor c_graded is
    select enrollment_id, student_id, score, grade
    from enrollments
    where course_id = 101
    and score is not null
    and score < 80
    for update of score, grade;
    
  v_new_score number;
  v_new_grade varchar2(2);
  v_count number := 0;
begin
  for rec in c_graded loop
    -- compute new score (never above 100)
    v_new_score := least(rec.score + 3, 100);
    
    -- compute new grade with the Assignment 2 scale
    v_new_grade := case
                     when v_new_score >= 90 then 'A'
                     when v_new_score >= 80 then 'B'
                     when v_new_score >= 70 then 'C'
                     when v_new_score >= 60 then 'D'
                     else 'F'
                   end;
                   
    -- print the change (old → new)
    dbms_output.put_line(
      'Student ' || rec.student_id || ': ' || rec.score || ' (' || rec.grade || ') -> ' ||
      v_new_score || ' (' || v_new_grade || ')'
    );
    
    -- update the exact row
    update enrollments
    set score = v_new_score,
        grade = v_new_grade
    where current of c_graded;
    
    v_count := v_count + 1;
  end loop;
  
  dbms_output.put_line('Total enrollments curved: ' || v_count);
  
  rollback;
  dbms_output.put_line('Changes rolled back');
end;
/













-- =========================================
-- TASK G1: Computer Science Course Performance Report
-- Students: Ikaze Regis (ID: 28757) and Linda Rabia (ID: 29731)
-- =========================================

declare
  -- outer cursor: all CS courses, ordered by course_code
  cursor c_cs_courses is
    select course_id, course_code, course_name, instructor, max_students
    from courses
    where department = 'Computer Science'
    order by course_code;
    
  -- inner cursor: enrollments of a given course
  cursor c_enrollments(p_course_id courses.course_id%type) is
    select s.first_name || ' ' || s.last_name as full_name, e.score
    from enrollments e
    join students s on s.student_id = e.student_id
    where e.course_id = p_course_id;
    
  -- outer row variable
  v_course c_cs_courses%rowtype;
  
  -- per-course accumulators
  v_total_students number;
  v_graded_count number;
  v_sum_score number;
  v_min_score number;
  v_max_score number;
  v_avg_score number;
  v_label varchar2(30);
  v_below_list varchar2(500);
  
  -- overall accumulators
  v_total_courses number := 0;
  v_total_below_avg number := 0;
  v_best_course varchar2(200);
  v_best_avg number := 0;
begin
  open c_cs_courses;
  loop
    fetch c_cs_courses into v_course;
    exit when c_cs_courses%notfound;
    
    -- reset per-course variables
    v_total_students := 0;
    v_graded_count := 0;
    v_sum_score := 0;
    v_min_score := 999;
    v_max_score := 0;
    v_below_list := '';
    
    -- PASS 1: count, sum, min, max
    for e in c_enrollments(v_course.course_id) loop
      v_total_students := v_total_students + 1;
      if e.score is not null then
        v_graded_count := v_graded_count + 1;
        v_sum_score := v_sum_score + e.score;
        if e.score < v_min_score then v_min_score := e.score; end if;
        if e.score > v_max_score then v_max_score := e.score; end if;
      end if;
    end loop;
    
    -- compute average
    if v_graded_count > 0 then
      v_avg_score := v_sum_score / v_graded_count;
    else
      v_avg_score := 0;
    end if;
    
    -- PASS 2: find below-average students
    for e in c_enrollments(v_course.course_id) loop
      if e.score is not null and e.score < v_avg_score then
        v_below_list := v_below_list || e.full_name || ', ';
        v_total_below_avg := v_total_below_avg + 1;
      end if;
    end loop;
    
    -- assign label with CASE (or IF)
    if v_graded_count = 0 then
      v_label := 'No results yet';
    elsif v_avg_score >= 85 then
      v_label := 'Strong';
    elsif v_avg_score >= 75 then
      v_label := 'Satisfactory';
    else
      v_label := 'Needs Attention';
    end if;
    
    -- print course report
    dbms_output.put_line('Course: ' || v_course.course_code || ' - ' || v_course.course_name);
    dbms_output.put_line('Instructor: ' || v_course.instructor);
    dbms_output.put_line('Enrolled: ' || v_total_students || '/' || v_course.max_students ||' | Graded: ' || v_graded_count);
    if v_graded_count > 0 then
      dbms_output.put_line('Min: ' || v_min_score || ' | Max: ' || v_max_score || ' | Avg: ' || round(v_avg_score, 2));
    else
      dbms_output.put_line('Min: N/A | Max: N/A | Avg: N/A');
    end if;
    dbms_output.put_line('Label: ' || v_label);
    if v_below_list is not null and length(v_below_list) > 0 then
      -- trim trailing comma
      dbms_output.put_line('Below average: ' || rtrim(v_below_list, ', '));
    else
      dbms_output.put_line('Below average: (none)');
    end if;
    
    -- track overall best course
    v_total_courses := v_total_courses + 1;
    if v_avg_score > v_best_avg then
      v_best_avg := v_avg_score;
      v_best_course := v_course.course_code || ' - ' || v_course.course_name;
    end if;
  end loop;
  close c_cs_courses;
  
  -- overall summary
  dbms_output.put_line('Summary:');
  dbms_output.put_line('Total courses processed: ' || v_total_courses);
  if v_best_avg > 0 then
    dbms_output.put_line('Course with highest average: ' || v_best_course || ' (' || round(v_best_avg, 2) || ')');
  else
    dbms_output.put_line('Course with highest average: N/A (no graded results)');
  end if;
  dbms_output.put_line('Total below-average students: ' || v_total_below_avg);
end;
/