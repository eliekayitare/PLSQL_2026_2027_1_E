-- =========================================
-- PROCEDURE: pr_refresh_gpas
-- Purpose: Recalculates GPAs for all students or a subset
-- Params: p_min_graded IN NUMBER DEFAULT 0, p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Rules: R7
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace procedure pr_refresh_gpas(
 p_min_graded in number default 0,
 p_changed out number,
 p_unchanged out number
) is
 v_old_gpa number;
 v_new_gpa number;
 v_count number;
begin
 p_changed := 0;
 p_unchanged := 0;

 -- Loop over students who have at least p_min_graded graded courses
 for stu in (
  select s.student_id
  from students s
  where (select count(*) from enrollments e where e.student_id = s.student_id and e.score is not null) >= p_min_graded
 ) loop
  -- Get current GPA
  select gpa into v_old_gpa from students where student_id = stu.student_id;
  
  -- Call the refresh procedure
  pr_refresh_gpa(stu.student_id, v_old_gpa, v_new_gpa);
  
  -- Compare (using NVL to handle NULLs safely)
  if nvl(v_old_gpa, -1) != nvl(v_new_gpa, -1) then
   p_changed := p_changed + 1;
  else
   p_unchanged := p_unchanged + 1;
  end if;
 end loop;
end;
/

-- =========================================
-- PROCEDURE: pr_course_report
-- Purpose: Prints a report for courses in a department, or all courses
-- Params: p_department IN VARCHAR2 DEFAULT NULL
-- Rules: R5 (optional, for filtering), uses fn_seats_left
-- Student: Ikaze Regis | ID: 28757
-- =========================================
create or replace procedure pr_course_report(
 p_department in varchar2 default null
) is
 -- Outer cursor: courses (filtered by department if provided)
 cursor c_courses is
  select course_id, course_code, course_name, instructor, max_students
  from courses
  where (p_department is null or department = p_department)
  order by course_code;
  
 -- Inner cursor: enrollments for a specific course
 cursor c_enrollments(p_course_id courses.course_id%type) is
  select score
  from enrollments
  where course_id = p_course_id;

 v_course c_courses%rowtype;
 v_score number;
 v_grade varchar2(2);
 v_seats number;
 
 -- Per-course accumulators
 v_graded number;
 v_total_score number;
 v_count_a number;
 v_count_b number;
 v_count_c number;
 v_count_d number;
 v_count_f number;

 -- Department totals
 v_dept_graded number := 0;
 v_dept_score number := 0;
begin
 dbms_output.put_line('=========================================');
 dbms_output.put_line('Course Report: ' || nvl(p_department, 'ALL DEPARTMENTS'));
 dbms_output.put_line('=========================================');

 open c_courses;
 loop
  fetch c_courses into v_course;
  exit when c_courses%notfound;

  -- Reset per-course counters
  v_graded := 0;
  v_total_score := 0;
  v_count_a := 0;
  v_count_b := 0;
  v_count_c := 0;
  v_count_d := 0;
  v_count_f := 0;

  -- Get seats left
  v_seats := fn_seats_left(v_course.course_id);

  -- Inner loop: process enrollments for this course
  for enr in c_enrollments(v_course.course_id) loop
   if enr.score is not null then
    v_graded := v_graded + 1;
    v_total_score := v_total_score + enr.score;
    v_grade := fn_letter_grade(enr.score);
    
    -- Count grades
    case v_grade
     when 'A' then v_count_a := v_count_a + 1;
     when 'B' then v_count_b := v_count_b + 1;
     when 'C' then v_count_c := v_count_c + 1;
     when 'D' then v_count_d := v_count_d + 1;
     else v_count_f := v_count_f + 1;
    end case;
   end if;
  end loop;

  -- Accumulate department totals
  v_dept_graded := v_dept_graded + v_graded;
  v_dept_score := v_dept_score + v_total_score;

  -- Print course summary
  dbms_output.put_line(v_course.course_code || ' - ' || v_course.course_name);
  dbms_output.put_line('  Instructor: ' || v_course.instructor);
  dbms_output.put_line('  Seats Left: ' || v_seats);
  dbms_output.put_line('  Graded: ' || v_graded);
  if v_graded > 0 then
   dbms_output.put_line('  Avg Score: ' || round(v_total_score / v_graded, 2));
  else
   dbms_output.put_line('  Avg Score: N/A');
  end if;
  dbms_output.put_line('  Grades: A=' || v_count_a || ' B=' || v_count_b || ' C=' || v_count_c || ' D=' || v_count_d || ' F=' || v_count_f);
  dbms_output.put_line('-----------------------------------------');
 end loop;
 close c_courses;

 -- Department total
 dbms_output.put_line('Department Total Graded: ' || v_dept_graded);
 if v_dept_graded > 0 then
  dbms_output.put_line('Department Average Score: ' || round(v_dept_score / v_dept_graded, 2));
 else
  dbms_output.put_line('Department Average Score: N/A');
 end if;
end;
/



-- =========================================
-- TESTS FOR PHASE 3
-- =========================================
set serveroutput on;

-- Test 1: pr_refresh_gpas with default parameters
declare
 v_changed number;
 v_unchanged number;
begin
 dbms_output.put_line('===Test 1: pr_refresh_gpas with default parameters ===');
 pr_refresh_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
 dbms_output.put_line('GPA Changed: ' || v_changed || ' | GPA Unchanged: ' || v_unchanged);
end;
/

-- Test 2: pr_refresh_gpas with named notation (p_min_graded => 3)
declare
 v_changed number;
 v_unchanged number;
begin
 dbms_output.put_line('=== Test 2: pr_refresh_gpas with p_min_graded => 3 ===');
 pr_refresh_gpas(p_changed => v_changed, p_unchanged => v_unchanged, p_min_graded => 3);
 dbms_output.put_line('GPA Changed: ' || v_changed || ' | GPA Unchanged: ' || v_unchanged);
end;
/

-- Test 3: pr_course_report with positional notation (Computer Science)
begin
 dbms_output.put_line('=== Test 3: pr_course_report for Computer Science ===');
 pr_course_report('Computer Science');
end;
/

-- Test 4: pr_course_report with named notation (English)
begin
 dbms_output.put_line('=== Test 4: pr_course_report for English ===');
 pr_course_report(p_department => 'English');
end;
/

-- Test 5: pr_course_report with no argument (all departments)
begin
 dbms_output.put_line('=== Test 5: pr_course_report for all departments ===');
 pr_course_report;
end;
/