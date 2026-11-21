-- =========================================
-- Phase 0: Setup and SQL Baseline
-- Student: Ikaze Regis | ID: 28757
-- =========================================

set serveroutput on;

-- 0.1 Create Audit Table and Sequence
create table enrollment_audit (
 audit_id number primary key,
 enrollment_id number,
 student_id number,
 course_id number,
 action char(1) check (action in ('I', 'U', 'D')),
 old_status varchar2(20),
 new_status varchar2(20),
 old_score number(5,2),
 new_score number(5,2),
 old_grade varchar2(2),
 new_grade varchar2(2),
 changed_by varchar2(30) default user,
 changed_at timestamp default systimestamp
);

create sequence enrollment_audit_seq start with 1 increment by 1;

-- 0.2 Query 1: Grade mismatches
-- Shows rows where stored grade does not match the grade calculated from the score
select e.enrollment_id,
       s.first_name || ' ' || s.last_name as student_name,
       c.course_code,
       e.score,
       e.grade as stored_grade,
       case 
         when e.score >= 90 then 'A'
         when e.score >= 80 then 'B'
         when e.score >= 70 then 'C'
         when e.score >= 60 then 'D'
         else 'F'
       end as correct_grade
from enrollments e
join students s on e.student_id = s.student_id
join courses c on e.course_id = c.course_id
where e.score is not null
  and e.grade != case 
                   when e.score >= 90 then 'A'
                   when e.score >= 80 then 'B'
                   when e.score >= 70 then 'C'
                   when e.score >= 60 then 'D'
                   else 'F'
                 end;

-- 0.2 Query 2: Capacity check
-- Shows any courses that are over capacity (Expected: 0 rows)
select c.course_code, c.max_students, count(e.enrollment_id) as active_enrollments
from courses c
join enrollments e on c.course_id = e.course_id and e.status = 'Active'
group by c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students;

-- 0.2 Query 3: Formatting check
-- Shows students with bad email casing or unformatted names
select student_id, first_name, last_name, email
from students
where email != lower(email)
   or first_name != initcap(trim(first_name))
   or last_name != initcap(trim(last_name));