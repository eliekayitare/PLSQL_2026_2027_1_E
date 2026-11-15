-- ===========================================
-- Phase 4: Registration Day Integration Test
-- Author: Linda Rabia | ID: 29731
-- ===========================================
set serveroutput on;

begin
 dbms_output.put_line('--- Step 1: Test conditions ---');
 -- set student 1049 to Suspended and course 115 max_students to 3
 update students set status = 'Suspended' where student_id = 1049;
 update courses set max_students = 3 where course_id = 115;
 dbms_output.put_line('Conditions set.');

 dbms_output.put_line('--- Step 2: Enrollment requests ---');
 -- loop through the 7 requests from the assignment table
 for r in (
  select 1010 as student_id, 103 as course_id from dual union all
  select 1001, 101 from dual union all
  select 1016, 110 from dual union all
  select 1049, 104 from dual union all
  select 1020, 115 from dual union all
  select 9999, 101 from dual union all
  select 1030, 999 from dual
 ) loop
  declare
   v_msg varchar2(200);
  begin
   pr_enroll_student(r.student_id, r.course_id, v_msg);
   dbms_output.put_line('T: Enroll ' || r.student_id || ' in ' || r.course_id || ' -> ' || v_msg);
  end;
 end loop;

 dbms_output.put_line('--- Step 3: Scores ---');
 declare
  v_msg varchar2(200);
  v_enr_id number;
 begin
  -- dynamically find the new enrollment id for 1010 in 103
  select enrollment_id into v_enr_id from enrollments where student_id = 1010 and course_id = 103;
  pr_record_score(v_enr_id, 87.3, v_msg);
  dbms_output.put_line('T8: Score 87.3 -> ' || v_msg);
  
  pr_record_score(3, 91.2, v_msg);
  dbms_output.put_line('T9: Score 91.2 -> ' || v_msg);
  
  pr_record_score(5, 105, v_msg);
  dbms_output.put_line('T10: Score 105 -> ' || v_msg);
  
  pr_record_score(9999, 80, v_msg);
  dbms_output.put_line('T11: Score 80 (enr 9999) -> ' || v_msg);
 end;

 dbms_output.put_line('--- Step 4: GPA Recalculation ---');
 declare
  v_old number;
  v_new number;
 begin
  pr_recalculate_gpa(1001, v_old, v_new);
  dbms_output.put_line('T12: GPA 1001 -> Old: ' || v_old || ', New: ' || v_new);
  pr_recalculate_gpa(1010, v_old, v_new);
  dbms_output.put_line('T13: GPA 1010 -> Old: ' || v_old || ', New: ' || v_new);
 end;

 dbms_output.put_line('--- Step 5: Course Report ---');
 pr_course_report('Computer Science');

 dbms_output.put_line('--- Step 6: Verification ---');
 declare
  v_count number;
 begin
  -- show log rows for this run
  select count(*) into v_count from registrar_log where logged_at > sysdate - 1/24;
  dbms_output.put_line('T14: Log rows generated this run: ' || v_count);
  for r in (select action, count(*) as cnt from registrar_log group by action) loop
   dbms_output.put_line('  ' || r.action || ': ' || r.cnt);
  end loop;
  
  -- show objects are valid
  select count(*) into v_count from user_objects where status = 'INVALID';
  if v_count = 0 then dbms_output.put_line('All objects are VALID.'); 
  else dbms_output.put_line('Warning: ' || v_count || ' invalid objects!'); end if;
 end;

 dbms_output.put_line('--- Step 7: Clean up ---');
 rollback;
 declare
  v_enr number;
  v_log number;
 begin
  select count(*) into v_enr from enrollments;
  select count(*) into v_log from registrar_log;
  dbms_output.put_line('T15: After rollback -> Enrollments: ' || v_enr || ' | Log Rows: ' || v_log);
 end;
end;
/