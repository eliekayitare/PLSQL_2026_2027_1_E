-- =========================================
-- PHASE 4: Registration Day Integration Test
-- Student: Ikaze Regis | ID: 28757
-- =========================================
-- This script simulates a busy registration day, testing all procedures
-- and functions. It runs entirely in a single transaction and ends
-- with ROLLBACK so the database remains unchanged.

set serveroutput on;

-- Step 1: Test conditions
begin
 dbms_output.put_line('--- Step 1: Setting test conditions ---');
 
 -- Set student 1049's status to 'Suspended'
 update students set status = 'Suspended' where student_id = 1049;
 dbms_output.put_line('Student 1049 status set to Suspended.');
 
 -- Set max_students of course 115 to 3
 update courses set max_students = 3 where course_id = 115;
 dbms_output.put_line('Course 115 max_students set to 3.');

 -- Set min_gpa of course 110 to 3.9 to force a GPA reject for T3
 update courses set min_gpa = 3.9 where course_id = 110;
 dbms_output.put_line('Course 110 min_gpa set to 3.9.');
end;
/

-- Step 2: Enrollment requests via cursor FOR loop
declare
 v_message varchar2(200);
begin
 dbms_output.put_line('--- Step 2: Processing Enrollment Requests ---');
 
 for req in (
  select 1010 as student_id, 103 as course_id from dual union all
  select 1001, 101 from dual union all
  select 1016, 110 from dual union all
  select 1049, 104 from dual union all
  select 1020, 115 from dual union all
  select 9999, 101 from dual union all
  select 1030, 999 from dual
 ) loop
  -- Call the enrollment procedure
  pr_enroll_student(req.student_id, req.course_id, v_message);
  
  -- Print the result
  dbms_output.put_line('Student ' || req.student_id || ' -> Course ' || req.course_id || ': ' || v_message);
 end loop;
end;
/

-- Step 3: Recording scores
declare
 v_enrollment_id number;
 v_message varchar2(200);
begin
 dbms_output.put_line('--- Step 3: Recording Scores ---');
 
 -- Score 87.3 for new enrollment of student 1010 in course 103
 select enrollment_id into v_enrollment_id 
 from enrollments 
 where student_id = 1010 and course_id = 103 and rownum = 1;
 
 pr_record_score(v_enrollment_id, 87.3, v_message);
 dbms_output.put_line('Score 87.3 for enrollment ' || v_enrollment_id || ': ' || v_message);

 -- Score 91.2 for enrollment 3
 pr_record_score(3, 91.2, v_message);
 dbms_output.put_line('Score 91.2 for enrollment 3: ' || v_message);
 
 -- Score 105 for enrollment 5
 pr_record_score(5, 105, v_message);
 dbms_output.put_line('Score 105 for enrollment 5: ' || v_message);
 
 -- Score 80 for enrollment 9999
 pr_record_score(9999, 80, v_message);
 dbms_output.put_line('Score 80 for enrollment 9999: ' || v_message);
end;
/

-- Step 4: GPA recalculation
declare
 v_old_gpa number;
 v_new_gpa number;
begin
 dbms_output.put_line('--- Step 4: Recalculating GPAs ---');
 
 -- Recalculate for student 1001
 pr_refresh_gpa(1001, v_old_gpa, v_new_gpa);
 dbms_output.put_line('Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);
 
 -- Recalculate for student 1010
 pr_refresh_gpa(1010, v_old_gpa, v_new_gpa);
 dbms_output.put_line('Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);
end;
/

-- Step 5: Report
begin
 dbms_output.put_line('--- Step 5: Course Report for Computer Science ---');
 pr_course_report('Computer Science');
end;
/

-- Step 6: Verification
begin
 dbms_output.put_line('--- Step 6: Verification ---');
end;
/

-- Verification queries (printed to screen)
select action, count(*) as total_rows from registrar_log group by action order by action;

select object_name, status 
from user_objects 
where object_type in ('PROCEDURE', 'FUNCTION') 
and (object_name like 'FN_%' or object_name like 'PR_%')
order by object_name;

-- Step 7: Clean up
rollback;

begin
 dbms_output.put_line('--- Step 7: Rollback complete ---');
end;
/

-- Verify the cleanup
select count(*) as total_enrollments from enrollments;
select count(*) as total_log_rows from registrar_log;