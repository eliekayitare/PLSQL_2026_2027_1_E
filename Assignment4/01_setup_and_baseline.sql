--phase 0: setup and sql baseline

-- script: 01_setup_and_baseline.sql
-- phase 0: setup and sql baseline
-- author: IRADUKUNDA Pacifique | id: 29752

set serveroutput on;
set linesize 200;
-- 0.1 the log table and sequence
-- create sequence starting at 1

create sequence registrar_log_seq 
    start with 1 
    increment by 1;

-- create the registrar_log table with the specified columns and check constraint
create table registrar_log (
    log_id      number primary key,
    action      varchar2(30) not null,
    student_id  number,
    course_id   number,
    details     varchar2(400),
    logged_by   varchar2(30) default user,
    logged_at   date default sysdate,
    constraint chk_registrar_action check (
        action in ('enroll', 'enroll_rejected', 'score', 'score_rejected', 'gpa_update')
    )
);

--===================================================
--0.2: sql baseline (recap of sql)

-- baseline query 1: capacity overview for every course ordered by fill rate descending

select c.course_code, c.course_name, c.max_students, 
       nvl(e_active.active_count, 0) as active_enrollments,
       (c.max_students - nvl(e_active.active_count, 0)) as seats_left,
       round(nvl(e_active.active_count, 0) * 100.0 / c.max_students, 1) as fill_rate_pct
from courses c
left join (
    select course_id, count(*) as active_count
    from enrollments
    where status = 'active'
    group by course_id
) e_active on c.course_id = e_active.course_id
order by fill_rate_pct desc;

-- baseline query 2: gpa check for students whose stored gpa differs from rule r7 by more than 0.5

select
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa as stored_gpa,
    least(round(avg(e.score) / 25, 2), 4.00) as calculated_gpa
from students s
join enrollments e
    on s.student_id = e.student_id
where e.score is not null
group by
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
having abs(
    s.gpa - least(round(avg(e.score) / 25, 2), 4.00)
) > 0.5
order by s.student_id;

-- baseline query 3: students waiting for grades with the number of ungraded courses using exists

select s.student_id, s.first_name, s.last_name, 
       (select count(*) from enrollments e where e.student_id = s.student_id and e.score is null) as ungraded_count
from students s
where exists (
    select 1 from enrollments e 
    where e.student_id = s.student_id and e.score is null
);