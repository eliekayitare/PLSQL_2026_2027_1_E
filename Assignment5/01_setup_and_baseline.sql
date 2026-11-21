-- =========================================
-- Phase 0: Setup and SQL Baseline
-- Student: Ikaze Regis | ID: 28757
-- =========================================

set serveroutput on;

-- 0.1 Create log table if it doesn't exist
declare
 v_count number;
begin
 select count(*) into v_count from user_tables where table_name = 'REGISTRAR_LOG';
 if v_count = 0 then
  execute immediate '
   create table registrar_log (
    log_id number primary key,
    action varchar2(30) not null,
    student_id number,
    course_id number,
    details varchar2(400),
    logged_by varchar2(30) default user,
    logged_at date default sysdate,
    constraint chk_action check (action in (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE''))
   )';
  execute immediate 'create sequence registrar_log_seq start with 1 increment by 1';
  dbms_output.put_line('Created REGISTRAR_LOG and sequence.');
 else
  dbms_output.put_line('REGISTRAR_LOG already exists.');
 end if;
end;
/

-- 0.2 Query 1: Tuition baseline for students 1001 to 1010
select s.student_id, 
       s.first_name || ' ' || s.last_name as student_name,
       count(e.enrollment_id) as active_enrollments,
       nvl(sum(c.credits), 0) as total_credits,
       nvl(sum(c.credits) * 150000, 0) as tuition
from students s
left join enrollments e on s.student_id = e.student_id and e.status = 'Active'
left join courses c on e.course_id = c.course_id
where s.student_id between 1001 and 1010
group by s.student_id, s.first_name, s.last_name
order by s.student_id;

-- 0.2 Query 2: Grade distribution for Computer Science courses
select c.course_code,
       sum(case when e.score >= 90 then 1 else 0 end) as count_a,
       sum(case when e.score >= 80 and e.score < 90 then 1 else 0 end) as count_b,
       sum(case when e.score >= 70 and e.score < 80 then 1 else 0 end) as count_c,
       sum(case when e.score >= 60 and e.score < 70 then 1 else 0 end) as count_d,
       sum(case when e.score < 60 then 1 else 0 end) as count_f,
       sum(case when e.score is null then 1 else 0 end) as ungraded
from courses c
left join enrollments e on c.course_id = e.course_id
where c.department = 'Computer Science'
group by c.course_code
order by c.course_code;

-- 0.2 Query 3: Current standalone objects
select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
and object_name not like 'SYS_%'
order by object_type, object_name;