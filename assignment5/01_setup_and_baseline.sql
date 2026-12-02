
-- ===================================================
-- SCRIPT  : 01_setup_and_baseline.sql
-- Purpose : Setup REGISTRAR_LOG table, sequence, trigger, 
-- and execute baseline queries for Phas 0
-- Author  : BYIRINGIRO FRED |ID: 20251IMA024
-- =====================================================
--phase 0: setup and sql baseline
set serveroutput on;

-- 0.1: create registrar__log table and sequence if they don't exist in.
declare
  v_count number;
begin
  select count(*) into v_count 
  from user_tables 
  where table_name = 'REGISTRAR_LOG';

  if v_count = 0 then
    execute immediate '
      create table REGISTRAR_LOG (
        log_id      number primary key,
        action      varchar2(30) not null check (action in (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE'')),
        student_id  number,
        course_id   number,
        details     varchar2(400),
        logged_by   varchar2(30) default user,
        logged_at   date default sysdate
      )';
  end if;
end;
/

-- create sequence for log table if it is not exist in.
declare
  v_count number;
begin
  select count(*) into v_count 
  from user_sequences 
  where sequence_name = 'REGISTRAR_LOG_SEQ';

  if v_count = 0 then
    execute immediate 'create sequence REGISTRAR_LOG_SEQ start with 1 increment by 1';
  end if;
end;
/

-- trigger to auto-populate log_id if not supplied
create or replace trigger trg_registrar_log_bi
before insert on REGISTRAR_LOG
for each row
when (new.log_id is null)
begin
  select REGISTRAR_LOG_SEQ.nextval into :new.log_id from dual;
end;
/

-- 0.2: sql baseline queries

-- query 1: tuition baseline for students 1001 to 1010
select 
  s.student_id,
  s.first_name || ' ' || s.last_name as full_name,
  nvl(e_count.active_count, 0) as active_enrollments,
  nvl(e_count.total_credits, 0) as total_credits,
  nvl(e_count.total_credits, 0) * 150000 as tuition
from students s
left join (
  -- subquery to calculate active enrollments and credits per student
  select 
    en.student_id,
    count(en.enrollment_id) as active_count,
    sum(c.credits) as total_credits
  from enrollments en
  join courses c on en.course_id = c.course_id
  where en.status = 'Active'
  group by en.student_id
) e_count on s.student_id = e_count.student_id
where s.student_id between 1001 and 1010
order by s.student_id;

-- query 2: grade distribution on computer science courses
select 
  c.course_code,
  sum(case when en.score is not null and en.score >= 90 then 1 else 0 end) as grade_a,
  sum(case when en.score is not null and en.score >= 80 and en.score < 90 then 1 else 0 end) as grade_b,
  sum(case when en.score is not null and en.score >= 70 and en.score < 80 then 1 else 0 end) as grade_c,
  sum(case when en.score is not null and en.score >= 60 and en.score < 70 then 1 else 0 end) as grade_d,
  sum(case when en.score is not null and en.score < 60 then 1 else 0 end) as grade_f,
  sum(case when en.score is null then 1 else 0 end) as ungraded
from courses c
left join enrollments en on c.course_id = en.course_id
where c.course_code like 'CS%'
group by c.course_code
order by c.course_code;

-- query 3: current objects (functions and procedures) in schema
select object_name, object_type, status 
from user_objects 
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_name;