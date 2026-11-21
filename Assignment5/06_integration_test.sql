-- =========================================
-- Phase 5.1: Integration Test
-- Student: Ikaze Regis | ID: 28757
-- =========================================
set serveroutput on;

-- Step 1: Test conditions
begin
 dbms_output.put_line('--- Step 1: Setting test conditions ---');
 update students set status = 'Suspended' where student_id = 1049;
 update courses set max_students = 3 where course_id = 115;
 dbms_output.put_line('Student 1049 suspended, course 115 capacity set to 3.');
end;
/

-- Step 2: Run the Tests (P1 to P13)
declare
 v_msg varchar2(200);
 v_id number;
 v_old_gpa number;
 v_new_gpa number;
 v_tuition1 number;
 v_tuition2 number;
begin
 dbms_output.put_line('--- Step 2: Running Tests P1 to P13 ---');

 -- P1: Enroll 1010 in 103
 registrar_pkg.enroll_student(1010, 103, v_msg);
 dbms_output.put_line('P1: ' || v_msg);

 -- P2: Enroll 1001 in CS101 (Already enrolled)
 registrar_pkg.enroll_student(1001, 'CS101', v_msg);
 dbms_output.put_line('P2: ' || v_msg);

 -- P3: Enroll 1016 in CS501 (GPA too low)
 registrar_pkg.enroll_student(1016, 'CS501', v_msg);
 dbms_output.put_line('P3: ' || v_msg);

 -- P4: Enroll 1049 in 104 (Not active)
 registrar_pkg.enroll_student(1049, 104, v_msg);
 dbms_output.put_line('P4: ' || v_msg);

 -- P5: Enroll 1020 in ENG101 (Course full)
 registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
 dbms_output.put_line('P5: ' || v_msg);

 -- P6: Enroll 1030 in XX999 (Course not found)
 registrar_pkg.enroll_student(1030, 'XX999', v_msg);
 dbms_output.put_line('P6: ' || v_msg);

 -- P7: Seats left checks
 dbms_output.put_line('P7: Seats left 103=' || reg_util_pkg.seats_left(103) || ', CS202=' || reg_util_pkg.seats_left('CS202'));

 -- P8: Score for P1 enrollment
 select max(enrollment_id) into v_id from enrollments where student_id = 1010 and course_id = 103;
 registrar_pkg.record_score(v_id, 87.3, v_msg);
 dbms_output.put_line('P8: ' || v_msg);

 -- P9: Score 105 for enrollment 5
 registrar_pkg.record_score(5, 105, v_msg);
 dbms_output.put_line('P9: ' || v_msg);

 -- P10: Recalculate GPA for 1010
 registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
 dbms_output.put_line('P10: GPA ' || v_old_gpa || ' -> ' || v_new_gpa);

 -- P11: Tuition for 1001 and 1010
 v_tuition1 := report_pkg.tuition_for_student(1001);
 v_tuition2 := report_pkg.tuition_for_student(1010);
 dbms_output.put_line('P11: Tuition 1001=' || reg_util_pkg.format_rwf(v_tuition1) || ', 1010=' || reg_util_pkg.format_rwf(v_tuition2));

 -- P12: Print Session Summary
 registrar_pkg.print_session_summary;

 -- P13: Reset Session, then print
 registrar_pkg.reset_session;
 dbms_output.put_line('P13: Session reset.');
 registrar_pkg.print_session_summary;
end;
/

-- P14: Test private function (This should cause a compilation error)
begin
 -- dbms_output.put_line(registrar_pkg.can_enroll(1010, 103));
 null;
end;
/

-- P15: Rollback and Verify
rollback;
declare
 v_enroll_count number;
 v_log_count number;
begin
 dbms_output.put_line('--- Step 3: Cleanup Verification ---');
 
 -- Fetch the counts into variables so they can be printed
 select count(*) into v_enroll_count from enrollments;
 select count(*) into v_log_count from registrar_log;
 
 dbms_output.put_line('Total Enrollments after rollback: ' || v_enroll_count);
 dbms_output.put_line('Total Log Rows after rollback: ' || v_log_count);
end;
/