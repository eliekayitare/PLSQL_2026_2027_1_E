set serveroutput on;

-- =========================================================================
-- PHASE 0: SETUP AND SQL BASELINE (`01_setup_and_baseline.sql`)
-- =========================================================================


begin
    execute immediate 'drop table registrar_log cascade constraints';
exception when others then null;
end;
/

begin
    execute immediate 'drop sequence registrar_log_seq';
exception when others then null;
end;
/


create sequence registrar_log_seq
    start with 1
    increment by 1;
/

create table registrar_log (
    log_id      number default registrar_log_seq.nextval primary key,
    action      varchar2(30) not null 
                constraint chk_registrar_action check (
                    action in ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
                ),
    student_id  number,
    course_id   number,
    details     varchar2(400),
    logged_by   varchar2(30) default user,
    logged_at   date default sysdate
);
/


-- =========================================================================
-- 4. SQL BASELINE QUERIES which are the Registrar's snapshot
-- =========================================================================

select 
    c.course_code,
    c.course_name,
    c.max_students,
    nvl(e_active.active_count, 0) as active_enrollments,
    (c.max_students - nvl(e_active.active_count, 0)) as seats_left,
    round((nvl(e_active.active_count, 0) / decode(c.max_students, 0, 1, c.max_students)) * 100, 1) as fill_rate_pct
from courses c
left join (
    select course_id, count(*) as active_count
    from enrollments
    where status = 'Active'
    group by course_id
) e_active on c.course_id = e_active.course_id
order by fill_rate_pct desc;



with calc_gpas as (
    select 
        student_id,
        round(least(avg(score) / 25, 4.00), 2) as calculated_gpa
    from enrollments
    where score is not null
    group by student_id
)
select 
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa as stored_gpa,
    g.calculated_gpa,
    abs(nvl(s.gpa, 0) - g.calculated_gpa) as gpa_difference
from students s
join calc_gpas g on s.student_id = g.student_id
where abs(nvl(s.gpa, 0) - g.calculated_gpa) > 0.5;


select 
    s.student_id,
    s.first_name,
    s.last_name,
    (
        select count(*) 
        from enrollments e 
        where e.student_id = s.student_id 
          and e.score is null
    ) as ungraded_courses_count
from students s
where exists (
    select 1 
    from enrollments e 
    where e.student_id = s.student_id 
      and e.score is null
);