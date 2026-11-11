-- ===========================================
-- 05_registration_day_test.sql
-- PURPOSE: Run the Registration Day integration test and roll it back
-- AUTHOR: KAJIBWAMI BARAKA Joel ID: 26091
-- ===========================================

set serveroutput on;

-- one transaction: all test changes are rolled back at the end
declare
cursor c_requests is
select 1010 as student_id, 103 as course_id from dual union all
select 1001, 101 from dual union all
select 1016, 110 from dual union all
select 1049, 104 from dual union all
select 1020, 115 from dual union all
select 9999, 101 from dual union all
select 1030, 999 from dual;

cursor c_actions is
select 'ENROLL' as action_name from dual union all 
select 'ENROLL_REJECTED' from dual union all 
select 'SCORE' from dual union all 
select 'SCORE_REJECTED' from dual union all 
select 'GPA_UPDATE' from dual;

cursor c_objects is
select object_name, object_type, status from user_objects
where object_type in ('FUNCTION', 'PROCEDURE') and object_name in (
'FN_LETTER_GRADE',
'FN_STUDENT_NAME',
'FN_SEATS_LEFT',
'FN_STUDENT_AVERAGE',
'FN_CAN_ENROLL',
'PR_LOG_ACTION',
'PR_ROUND_SCORE',
'PR_ENROLL_STUDENT',
'PR_RECORD_SCORE',
'PR_RECALCULATE_GPA',
'PR_RECALCULATE_ALL_GPAS',
'PR_COURSE_REPORT')order by object_type, object_name;
v_message varchar2(400);
v_enrollment_id enrollments.enrollment_id%type;
v_old_gpa number;
v_new_gpa number;
v_count number;
begin
dbms_output.put_line('========== REGISTRATION DAY TEST ==========');

    -- step 1: establish the required test conditions
update students set status = 'Suspended' where student_id = 1049;

update courses set max_students = 3 where course_id = 115;
dbms_output.put_line('step 1: test conditions applied');

    -- step 2: process the seven enrollment requests
dbms_output.put_line('step 2: enrollment requests');
for r_request in c_requests loop pr_enroll_student(
r_request.student_id,
r_request.course_id,
v_message);
dbms_output.put_line('student ' || r_request.student_id || ', course ' || r_request.course_id || ': ' || v_message);
end loop;

    -- step 3: record the four requested scores
dbms_output.put_line('step 3: score processing');

    -- find the new enrollment id; do not hardcode it
select max(enrollment_id) into v_enrollment_id from enrollments
where student_id = 1010 and course_id = 103 and status = 'Active';
if v_enrollment_id is not null then pr_record_score(v_enrollment_id, 87.3, v_message);
dbms_output.put_line('student 1010, course 103: ' || v_message);
else
dbms_output.put_line('student 1010, course 103: enrollment was not found; score test skipped');
end if;
pr_record_score(3, 91.2, v_message);
dbms_output.put_line('enrollment 3: ' || v_message);
pr_record_score(5, 105, v_message);
dbms_output.put_line('enrollment 5: ' || v_message);
pr_record_score(9999, 80, v_message);
dbms_output.put_line('enrollment 9999: ' || v_message);

    -- step 4: recalculate the gpas of students 1001 and 1010
dbms_output.put_line('step 4: gpa recalculation');
pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
dbms_output.put_line('student 1001: ' || nvl(to_char(v_old_gpa), 'NULL') || ' -> ' || nvl(to_char(v_new_gpa), 'NULL'));
pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
dbms_output.put_line('student 1010: ' || nvl(to_char(v_old_gpa), 'NULL') || ' -> ' || nvl(to_char(v_new_gpa), 'NULL'));

    -- step 5: print the Computer Science course report
dbms_output.put_line('step 5: Computer Science report');
pr_course_report('Computer Science');

    -- step 6a: show log rows per action in this transaction
dbms_output.put_line('step 6: audit log counts');
for r_action in c_actions loop
select count(*) into v_count from registrar_log
where action = r_action.action_name;
dbms_output.put_line(r_action.action_name || ': ' || v_count);
end loop;

    -- step 6b: verify that all required stored objects are valid
dbms_output.put_line('stored object validity');
for r_object in c_objects loop
dbms_output.put_line(r_object.object_type || ' ' || r_object.object_name || ': ' || r_object.status);
end loop;

select count(*) into v_count from user_objects
where object_type in ('FUNCTION', 'PROCEDURE') and status <> 'VALID' and object_name in (
'FN_LETTER_GRADE',
'FN_STUDENT_NAME',
'FN_SEATS_LEFT',
'FN_STUDENT_AVERAGE',
'FN_CAN_ENROLL',
'PR_LOG_ACTION',
'PR_ROUND_SCORE',
'PR_ENROLL_STUDENT',
'PR_RECORD_SCORE',
'PR_RECALCULATE_GPA',
'PR_RECALCULATE_ALL_GPAS',
'PR_COURSE_REPORT');
dbms_output.put_line('invalid required objects: ' || v_count);
dbms_output.put_line('========== END OF TEST BLOCK ==========');
end;
/

-- step 7: undo all changes made by the integration test
rollback;

-- verify that the original enrollment count is restored
select count(*) as enrollment_count_after_rollback
from enrollments;

-- this should be zero if the audit table was empty before the test
select count(*) as registrar_log_rows_after_rollback
from registrar_log;

-- show the remaining log records, if any
select * from registrar_log
order by log_id;
