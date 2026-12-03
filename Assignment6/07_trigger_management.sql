
--phase 5.2 07_trigger_management.sql.

set serveroutput on;

prompt listing all registrar triggers from user_triggers

select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
where  trigger_name in ( 'TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
 'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT', 'TRG_ENROLLMENTS_AUDIT', 
 'TRG_STUDENTS_STATUS_CASCADE', 'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
order by table_name, trigger_name;

prompt  testing the audit trigger

-- show audit count before the test
select count(*) as audit_count_before 
from enrollment_audit;

-- disable the audit trigger
alter trigger trg_enrollments_audit disable;
prompt -> trigger trg_enrollments_audit disabled.

-- an update that would normally be audited
update enrollments set score = score where enrollment_id = (select min(enrollment_id) from enrollments);
prompt -> performed an update on enrollments.

-- showing audit count after the test 
select count(*) as audit_count_after 
from enrollment_audit;

-- rollback the update, only the update is rolled back since the alter trigger already committed implicitly
rollback;
prompt -> rolled back the update.

-- re-enabling the trigger
alter trigger trg_enrollments_audit enable;
prompt -> trigger trg_enrollments_audit enabled.

prompt validating all objects (triggers and packages)

select object_name, object_type, status
from   user_objects
where  object_name in ( 'TRG_SUPPORT_PKG', 'REPORT_PKG', 'REG_UTIL_PKG', 'TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
 'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT', 'TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
 'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
order by object_type, object_name;

prompt -> all objects must show status as valid.

-- rerunning the phase 0 baseline queries
prompt baseline query 1 grade mismatches 

select e.enrollment_id, s.first_name||' '||s.last_name as student_name, c.course_code, e.score, e.grade as stored_grade,
case when e.score >= 90 then 'A'
    when e.score >= 80 then 'B'
    when e.score >= 70 then 'C'
    when e.score >= 60 then 'D'
    when e.score is not null then 'F'
end as correct_grade
from enrollments e
join students s on s.student_id = e.student_id
join courses c  on c.course_id = e.course_id
where e.grade is not null and 
e.grade <> case 
            when e.score >= 90 then 'A'
            when e.score >= 80 then 'B'
            when e.score >= 70 then 'C'
            when e.score >= 60 then 'D'
            when e.score is not null then 'F'
       end;

prompt baseline query 2 capacity check 

select c.course_code, c.max_students, count(e.enrollment_id) as active_enrollments
from courses c
join enrollments e on c.course_id = e.course_id
where e.status = 'Active'
group by c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students;

prompt baseline query 3 formatting check 

select student_id, first_name, last_name, email
from students
where email <> lower(email) or first_name <> initcap(trim(first_name)) or last_name <> initcap(trim(last_name));