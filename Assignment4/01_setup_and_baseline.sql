-- ===========================================
-- Phase 0: Setup and SQL Baseline
-- Author: Linda Rabia | ID: 29731
-- ===========================================

-- creating the log table first. this will track everything the module does.
create table registrar_log (
 log_id number primary key,
 action varchar2(30) not null,
 student_id number,
 course_id number,
 details varchar2(400),
 logged_by varchar2(30) default user,
 logged_at date default sysdate,
 constraint chk_action check (action in ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE'))
);

-- sequence for the log id
create sequence registrar_log_seq start with 1;

-- 0.2 SQL baseline queries. 
-- these are just plain sql to see the current data state before we build the procedures.

-- 1. capacity overview: show seats left and fill rate for every course
select c.course_code, c.course_name, c.max_students,
 count(case when e.status = 'Active' then 1 end) as active_enrollments,
 c.max_students - count(case when e.status = 'Active' then 1 end) as seats_left,
 round((count(case when e.status = 'Active' then 1 end) / c.max_students) * 100, 1) as fill_rate_pct
from courses c
left join enrollments e on c.course_id = e.course_id
group by c.course_code, c.course_name, c.max_students
order by fill_rate_pct desc;

-- 2. gpa check: compare stored gpa vs calculated gpa (score average divided by 25, max 4.00)
-- only looking at students where the difference is greater than 0.5
select s.student_id, s.first_name, s.last_name, s.gpa as stored_gpa,
 round(least(avg(e.score) / 25, 4.00), 2) as calculated_gpa
from students s
join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name, s.gpa
having abs(s.gpa - round(least(avg(e.score) / 25, 4.00), 2)) > 0.5;

-- 3. waiting for grades: find students who have ungraded enrollments 
-- using EXISTS instead of a join to avoid duplicates
select student_id, first_name, last_name
from students s
where exists (
 select 1 from enrollments e 
 where e.student_id = s.student_id and e.score is null
);