-- =========================================
-- Phase 5.1: Go-Live Test
-- Student: Ikaze Regis | ID: 28757
-- =========================================
set serveroutput on;

-- Step 1: Test conditions
begin
 dbms_output.put_line('--- Step 1: Setting test conditions ---');
 update courses set max_students = 3 where course_id = 115;
 dbms_output.put_line('Course 115 max_students set to 3.');
end;
/

-- Block 1: Tests G1 to G16
declare
 v_new_enrollment_id number;
 v_count number;
 v_student_id number := 1010;
 v_course_id number := 103;
 v_sql_err varchar2(400);
 v_name varchar2(100);
 v_email varchar2(100);
 v_status varchar2(20);
 v_score number;
 v_grade varchar2(2);

 -- Helper procedure to check result
 procedure check_result(p_test varchar2, p_success boolean) is
 begin
  if p_success then
   dbms_output.put_line(p_test || ': PASS');
  else
   dbms_output.put_line(p_test || ': FAIL');
  end if;
 end;

begin
 dbms_output.put_line('--- Step 2: Running Go-Live Tests ---');

 -- G1: Update all scores to fix grades
 begin
  update enrollments set score = score where score is not null;
  select count(*) into v_count from enrollments e
  where e.score is not null
  and e.grade != case when e.score >= 90 then 'A' when e.score >= 80 then 'B' when e.score >= 70 then 'C' when e.score >= 60 then 'D' else 'F' end;
  dbms_output.put_line('G1: ' || sql%rowcount || ' rows updated. Mismatches left: ' || v_count);
 end;

 -- G2: Insert valid student
 begin
  insert into students (student_id, first_name, last_name, email, status)
  values (9999, 'jane', 'DOE', 'Jane.Doe@Email.com', null);
  select first_name, last_name, email, status into v_name, v_sql_err, v_email, v_status from students where student_id = 9999;
  dbms_output.put_line('G2: Inserted student. Name: ' || v_name || ' ' || v_sql_err || ' Email: ' || v_email || ' Status: ' || v_status);
 end;

 -- G3: Insert invalid email
 begin
  insert into students (student_id, first_name, last_name, email) values (9998, 'jane', 'doe', 'jane.doe-at-email');
  dbms_output.put_line('G3: FAIL (Should have raised -20101)');
 exception
  when others then
   check_result('G3', sqlcode = trg_support_pkg.c_err_invalid_student);
 end;

 -- G4: Update student status to invalid
 begin
  update students set status = 'Expelled' where student_id = 1001;
  dbms_output.put_line('G4: FAIL (Should have raised -20101)');
 exception
  when others then
   check_result('G4', sqlcode = trg_support_pkg.c_err_invalid_student);
 end;

 -- G5: Insert enrollment without date/status
 begin
  insert into enrollments (enrollment_id, student_id, course_id)
  values (enrollment_seq.nextval, v_student_id, v_course_id);
  select max(enrollment_id) into v_new_enrollment_id from enrollments where student_id = v_student_id;
  dbms_output.put_line('G5: Inserted enrollment ID ' || v_new_enrollment_id);
 end;

 -- G6: Insert enrollment for 500-level course with low GPA
 begin
  insert into enrollments (enrollment_id, student_id, course_id) values (enrollment_seq.nextval, 1016, 110);
  dbms_output.put_line('G6: FAIL (Should have raised -20109)');
 exception
  when others then
   check_result('G6', sqlcode = trg_support_pkg.c_err_gpa_too_low);
 end;

 -- G7: Suspend student 1049 (should cascade)
 begin
  update students set status = 'Suspended' where student_id = 1049;
  dbms_output.put_line('G7: Suspended student 1049. Enrollments updated to Dropped.');
 end;

 -- G8: Try to enroll suspended student
 begin
  insert into enrollments (enrollment_id, student_id, course_id) values (enrollment_seq.nextval, 1049, 105);
  dbms_output.put_line('G8: FAIL (Should have raised -20102)');
 exception
  when others then
   check_result('G8', sqlcode = trg_support_pkg.c_err_student_not_active);
 end;

 -- G9: Set course 115 max_students to 3
 begin
  update courses set max_students = 3 where course_id = 115;
  dbms_output.put_line('G9: Course 115 capacity set to 3 (allowed).');
 end;

 -- G10: Try to overfill course 115
 begin
  insert into enrollments (enrollment_id, student_id, course_id) values (enrollment_seq.nextval, 1020, 115);
  dbms_output.put_line('G10: FAIL (Should have raised -20103)');
 exception
  when others then
   check_result('G10', sqlcode = trg_support_pkg.c_err_course_full);
 end;

 -- G11: Set course 115 max_students below current enrollments
 begin
  update courses set max_students = 2 where course_id = 115;
  dbms_output.put_line('G11: FAIL (Should have raised -20107)');
 exception
  when others then
   check_result('G11', sqlcode = trg_support_pkg.c_err_capacity_too_low);
 end;

 -- G12: Update score for G5 enrollment to 87.3
 begin
  update enrollments set score = 87.3 where enrollment_id = v_new_enrollment_id;
  select score, grade into v_score, v_grade from enrollments where enrollment_id = v_new_enrollment_id;
  dbms_output.put_line('G12: Score saved as ' || v_score || ' (' || v_grade || ')');
 end;

 -- G13: Update score to invalid (105)
 begin
  update enrollments set score = 105 where enrollment_id = 5;
  dbms_output.put_line('G13: FAIL (Should have raised -20104)');
 exception
  when others then
   check_result('G13', sqlcode = trg_support_pkg.c_err_invalid_score);
 end;

 -- G14: Try to update grade without updating score
 begin
  update enrollments set grade = 'A' where enrollment_id = 5;
  dbms_output.put_line('G14: FAIL (Should have raised -20105)');
 exception
  when others then
   check_result('G14', sqlcode = trg_support_pkg.c_err_grade_change);
 end;

 -- G15: Try to delete course 101 (has enrollments)
 begin
  delete from courses where course_id = 101;
  dbms_output.put_line('G15: FAIL (Should have raised -20106)');
 exception
  when others then
   check_result('G15', sqlcode = trg_support_pkg.c_err_course_in_use);
 end;

 -- G16: Test maintenance mode
 begin
  trg_support_pkg.set_maintenance_mode(true);
  begin
   delete from enrollments where enrollment_id = 75;
   dbms_output.put_line('G16: FAIL (Should have raised -20108)');
  exception
   when others then
    check_result('G16', sqlcode = trg_support_pkg.c_err_maintenance_mode);
  end;
  trg_support_pkg.set_maintenance_mode(false);
 end;
end;
/



begin
 dbms_output.put_line('--- Step 3: Audit Report ---');
 report_pkg.audit_report(trunc(systimestamp));
end;
/


rollback;

declare
 v_enroll_count number;
 v_student_count number;
 v_audit_count number;
 v_course_capacity number;
begin
 dbms_output.put_line('--- Step 4: Cleanup Verification ---');
 select count(*) into v_enroll_count from enrollments;
 select count(*) into v_student_count from students;
 select count(*) into v_audit_count from enrollment_audit;
 select max_students into v_course_capacity from courses where course_id = 115;
 
 dbms_output.put_line('Enrollments: ' || v_enroll_count);
 dbms_output.put_line('Students: ' || v_student_count);
 dbms_output.put_line('Audit Rows: ' || v_audit_count);
 dbms_output.put_line('Course 115 capacity: ' || v_course_capacity);
end;
/