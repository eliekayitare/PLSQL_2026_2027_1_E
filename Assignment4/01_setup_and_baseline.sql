-- Add min_gpa column to COURSES
alter table courses add min_gpa number default 2.0;
-- Update existing rows to require a 2.0 GPA
update courses set min_gpa = 2.0;


-- =========================================
-- Phase 0.1: Create Registrar Log Table
-- Student: Ikaze Regis | ID: 28757
-- =========================================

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

create sequence registrar_log_seq start with 1 increment by 1;


-- =========================================
-- Phase 0.2: SQL Baseline Queries
-- =========================================

-- Query 1: Capacity overview
select c.course_code, 
 c.course_name, 
 c.max_students,
 count(e.student_id) as active_enrollments,
 c.max_students - count(e.student_id) as seats_left,
 round((count(e.student_id) / c.max_students) * 100, 1) as fill_rate_pct
from courses c
left join enrollments e on c.course_id = e.course_id and e.status = 'Active'
group by c.course_code, c.course_name, c.max_students
order by fill_rate_pct desc;

-- Query 2: GPA check
select s.student_id, 
 s.first_name || ' ' || s.last_name as student_name, 
 s.gpa as stored_gpa,
 round(avg(e.score) / 25, 2) as calculated_gpa
from students s
join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name, s.gpa
having abs(s.gpa - round(avg(e.score) / 25, 2)) > 0.5;

-- Query 3: Waiting for grades
select s.student_id, 
 s.first_name || ' ' || s.last_name as student_name,
 count(e.enrollment_id) as ungraded_courses
from students s
join enrollments e on s.student_id = e.student_id
where e.score is null
group by s.student_id, s.first_name, s.last_name
order by ungraded_courses desc;