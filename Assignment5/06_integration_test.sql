

--Phase 5: integration test and package management
-- 5.1 06_integration_test.sql

set serveroutput on

-- SETUP TEST CONDITIONS
-- Set student 1049's status to 'Suspended'
update students set status = 'Suspended' where student_id = 1049;

-- Set course 115's max_students to 3
update courses set max_students = 3 where course_id = 115;

declare

v_msg varchar2(400);
v_old_gpa number;
v_new_gpa number;
v_p1_enrollment_id number;
begin
-- P1: enroll_student(1010, 103, ...)
registrar_pkg.enroll_student(1010, 103, v_msg);
 dbms_output.put_line('P1: ' || v_msg);

-- P2: enroll_student(1001, 'CS101', ...)
registrar_pkg.enroll_student(1001, 'CS101', v_msg);
dbms_output.put_line('P2: ' || v_msg);

-- P3: enroll_student(1016, 'CS501', ...)
 registrar_pkg.enroll_student(1016, 'CS501', v_msg);
dbms_output.put_line('P3: ' || v_msg);

-- P4: enroll_student(1049, 104, ...) - Suspended student
registrar_pkg.enroll_student(1049, 104, v_msg);
 dbms_output.put_line('P4: ' || v_msg);

-- P5: enroll_student(1020, 'ENG101', ...) - Course is full (max 3)
registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
dbms_output.put_line('P5: ' || v_msg);

-- P6: enroll_student(1030, 'XX999', ...) - Bad course code
registrar_pkg.enroll_student(1030, 'XX999', v_msg);
dbms_output.put_line('P6: ' || v_msg);

-- P8: record_score for P1 enrollment (87.3)
select max(enrollment_id) into v_p1_enrollment_id 
from enrollments where student_id = 1010 and course_id = 103;
    
registrar_pkg.record_score(v_p1_enrollment_id, 87.3, v_msg);
dbms_output.put_line('P8: ' || v_msg);

-- P9: record_score(5, 105, ...) - Bad score (105)
registrar_pkg.record_score(5, 105, v_msg);
dbms_output.put_line('P9: ' || v_msg);

-- P10: recalculate_gpa(1010, ...)
registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
dbms_output.put_line('P10: GPA changed from ' || v_old_gpa || ' to ' || v_new_gpa);

-- P12: print_session_summary
dbms_output.put_line('P12: ');
registrar_pkg.print_session_summary;
end;
/

-- P7: seats_left(103) and seats_left('CS202')
declare
v_seats1 number;
v_seats2 number;

begin
v_seats1 := reg_util_pkg.seats_left(103);
v_seats2 := reg_util_pkg.seats_left('CS202');
    dbms_output.put_line('P7: seats_left(103) = ' || v_seats1 || ', seats_left(''CS202'') = ' || v_seats2);
end;
/

-- P11: tuition_for_student(1001) and (1010)
declare
    v_tuition1 number;
    v_tuition2 number;
begin
v_tuition1 := report_pkg.tuition_for_student(1001);
v_tuition2 := report_pkg.tuition_for_student(1010);
    dbms_output.put_line('P11: Tuition(1001) = ' || reg_util_pkg.format_rwf(v_tuition1) || ', Tuition(1010) = ' || reg_util_pkg.format_rwf(v_tuition2));
end;
/

-- P13: reset_session, then print_session_summary
declare
begin
    registrar_pkg.reset_session;
    dbms_output.put_line('P13: After Reset:');
    registrar_pkg.print_session_summary;
end;
/

-- P14: Call registrar_pkg.can_enroll(1010, 103) from outside the package
-- This fails with PLS-00302. i uncommented it to run it and take a screenshot then commented it again

--begin
--    dbms_output.put_line(registrar_pkg.can_enroll(1010, 103));
--end;
--/

-- FINAL CLEANUP (P15)

-- Undo all changes made during the tests
rollback;

-- Prove the database is back to normal (P15)
declare
    v_enroll_count number;
    v_log_count number;
begin
select count(*) into v_enroll_count from enrollments;
-- Check if the log has rows that were created right before the rollback
select count(*) into v_log_count from registrar_log; 

dbms_output.put_line('--- ROLLBACK EXECUTED ---');
dbms_output.put_line('P15: Total Enrollments after rollback: ' || v_enroll_count);
dbms_output.put_line('P15: New Log Rows from test: ' || v_log_count);
end;
/