

-- Phase 0: Setup and SQL Baseline

-- Phase 0.1 The audit table.

set serveroutput on

create table enrollment_audit (
audit_id number primary key,
enrollment_id  number,
student_id  number,
course_id  number,
action  char(1) check (action in ('I','U','D')),
old_status varchar2(20),
new_status varchar2(20),
old_score number(5,2),
new_score number(5,2),
old_grade varchar2(2),
new_grade varchar2(2), 
changed_by varchar2(30) default user,
changed_at timestamp default systimestamp
);

create sequence enrollment_audit_seq
 start with 1
 increment by 1
 nocache;


-- Phase 0.2 SQL baseline

--query one : grade mismatch
set serveroutput on

select e.enrollment_id, s.first_name || ' ' || s.last_name as student_name, c.course_code, e.score, e.grade as stored_grade,
 case
  when e.score >= 90 then 'A'
  when e.score >= 80 then 'B'
  when e.score >= 70 then 'C'
  when e.score >= 60 then 'D'
  when e.score is not null then 'F'
 end as correct_grade
from   enrollments e
join   students s on s.student_id = e.student_id
join   courses  c on c.course_id  = e.course_id
where  e.grade is not null and
e.grade <> case
  when e.score >= 90 then 'A'
  when e.score >= 80 then 'B'
  when e.score >= 70 then 'C'
  when e.score >= 60 then 'D'
  else 
     'F'
 end;

--query 2 : Capacity check
set serveroutput on

select c.course_id, c.course_code, c.max_students, count(e.enrollment_id) as active_count
from   courses c
join   enrollments e on e.course_id = c.course_id
where  e.status = 'Active'
group  by c.course_id, c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students;

--query 3 : Formatting check
set serveroutput on

select student_id, first_name, last_name, email
from students
where email <> lower(email) or first_name <> initcap(trim(first_name))
or last_name <> initcap(trim(last_name));

