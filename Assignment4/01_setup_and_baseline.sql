
--Phase 0: setup and SQL baseline
-- 0.1 the log table
set serveroutput on

create table registrar_log (
  log_id      number        primary key,
  action      varchar2(30)  not null,
  student_id  number,
  course_id   number,
  details     varchar2(400),
  logged_by   varchar2(30)  default USER,
  logged_at   date          default SYSDATE,
  constraint ck_log_action check (action in ('ENROLL','ENROLL_REJECTED','SCORE','SCORE_REJECTED','GPA_UPDATE'))
);

create sequence registrar_log_seq start with 1;



-- 0.2 capacity overview, GPA check, Waiting for grades

-- capacity overview
set serveroutput on
select c.course_code, c.course_name, c.max_students, count(e.enrollment_id) as active_enrollments, c.max_students - count(e.enrollment_id) as seats_left, round(count(e.enrollment_id) * 100 / c.max_students, 1) as fill_pct
from courses c
left join enrollments e on e.course_id = c.course_id and e.status = 'Active'
 group by c.course_code, c.course_name, c.max_students
 order by fill_pct desc;

-- GPA check with R7 (diff > 0.5)
set serveroutput on

select s.student_id, s.first_name || ' ' || s.last_name as student_name, s.gpa as stored_gpa, round(least(avg(e.score)/25, 4.00), 2) as computed_gpa
from students s
join enrollments e on e.student_id = s.student_id 
where e.score is not NULL
group by s.student_id, s.first_name, s.last_name, s.gpa
having abs(s.gpa - round(least(avg(e.score)/25,4.00),2)) > 0.5
order by s.student_id;

--waiting for grades
set serveroutput on

select s.student_id, s.first_name || ' ' || s.last_name as student_name,
       (select count(*)
        from enrollments e
         where e.student_id = s.student_id and e.score is NULL) as ungraded_courses
from students s
where exists (select 1
        from enrollments e
        where e.student_id = s.student_id and e.score is NULL)
order by s.student_id;

