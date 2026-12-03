-- Phase 5.1: Integration Testing
-- Start the integration test transaction
set serveroutput on;

begin
    update students
    set status = 'Suspended'
    where student_id = 1049;

    update courses
    set max_students = 3
    where course_id = 115;

    dbms_output.put_line('Integration test setup completed.');
end;
/

-- P2: Attempt to enroll a student in an already enrolled course

declare
    v_message varchar2(200);
begin
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    dbms_output.put_line(v_message);
end;
/

-- P3: Reject enrollment because of low GPA

declare
    v_message varchar2(200);
begin
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    dbms_output.put_line(v_message);
end;
/

-- P4: Reject enrollment because the student is suspended

declare
    v_message varchar2(200);
begin
    registrar_pkg.enroll_student(1049, 104, v_message);
    dbms_output.put_line(v_message);
end;
/

-- P5: Reject enrollment because the course is full

declare
    v_message varchar2(200);
begin
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    dbms_output.put_line(v_message);
end;
/

-- P6: Reject enrollment because the course does not exist

declare
    v_message varchar2(200);
begin
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    dbms_output.put_line(v_message);
end;
/


-- P7: Test seats_left using course ID and course code

begin
    dbms_output.put_line(
        'Seats left by ID: ' || reg_util_pkg.seats_left(103)
    );

    dbms_output.put_line(
        'Seats left by code: ' || reg_util_pkg.seats_left('CS202')
    );
end;
/

-- P8: Find the enrollment created during P1

select enrollment_id
from enrollments
where student_id = 1010
and course_id = 103
and status = 'Active';


-- P9: Reject an invalid score
declare
    v_message varchar2(200);
begin
    registrar_pkg.record_score(5, 105, v_message);
    dbms_output.put_line(v_message);
end;
/

-- P10: Recalculate GPA for student 1010
declare
    v_old_gpa number;
    v_new_gpa number;
begin
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    dbms_output.put_line(
        'GPA: ' || to_char(v_old_gpa, '0.00') ||
        ' -> ' || to_char(v_new_gpa, '0.00')
    );
end;
/


-- P11: Test tuition for students 1001 and 1010
begin
    dbms_output.put_line(
        'Student 1001: ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
    );

    dbms_output.put_line(
        'Student 1010: ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010))
    );
end;
/

-- P12: Print session summary
begin
    registrar_pkg.print_session_summary;
end;
/


-- P13: Reset session counters and print summary
begin
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
end;
/

-- P14: Attempt to access a private package procedure
begin
    registrar_pkg.can_enroll(1010, 103);
end;
/


-- P15: Verify that the integration test transaction was rolled back

-- Verify that the enrollment count returned to its original state
select count(*) as total_enrollments
from enrollments;

-- Verify that no new registrar log records remain from the integration test
select count(*) as total_test_logs
from registrar_log;

-- Verify that no registrar logs were created on the integration test date
select count(*) as logs_from_test_date
from registrar_log
where trunc(logged_at) = date '2026-11-25';

