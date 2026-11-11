-- ===========================================
-- 01_setup_and_baseline.sql
-- PURPOSE: Create the registrar audit table and capture baseline reports
-- AUTHOR: KAJIBWAMI BARAKA Joel  ID: 26091
-- ===========================================

-- 0.1 create the registrar audit table
create table registrar_log (
    log_id number primary key,
    action varchar2(30) not null,
    student_id number,
    course_id number,
    details varchar2(400),
    logged_by varchar2(30) default user,
    logged_at date default sysdate,
    constraint chk_registrar_action
        check (action in (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        ))
);

-- create the audit sequence
create sequence registrar_log_seq
    start with 1
    increment by 1
    nocache
    nocycle;

-- test the table and sequence
select * from registrar_log;

select registrar_log_seq.nextval as first_log_id
from dual;

-- 0.2 query 1: capacity overview
-- left join keeps courses that have no active enrollments
select
    c.course_code,
    c.course_name,
    c.max_students,
    count(e.enrollment_id) as active_enrollments,
    c.max_students - count(e.enrollment_id) as seats_left,
    round(
        count(e.enrollment_id) * 100 /
        nullif(c.max_students, 0),
        1
    ) as fill_rate
from courses c
left join enrollments e
    on e.course_id = c.course_id
    and e.status = 'Active'
group by
    c.course_code,
    c.course_name,
    c.max_students
order by fill_rate desc nulls last;

-- query 2: students whose stored gpa differs from rule r7 by more than 0.5
select
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa as stored_gpa,
    least(round(avg(e.score) / 25, 2), 4.00) as calculated_gpa,
    round(
        abs(s.gpa - least(round(avg(e.score) / 25, 2), 4.00)),
        2
    ) as gpa_difference
from students s
join enrollments e
    on e.student_id = s.student_id
where e.score is not null
group by
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
having abs(
    s.gpa - least(round(avg(e.score) / 25, 2), 4.00)
) > 0.5
order by gpa_difference desc;

-- query 3: students waiting for grades
-- uses exists and a correlated scalar subquery, not a join
select
    s.student_id,
    s.first_name,
    s.last_name,
    (
        select count(*)
        from enrollments e
        where e.student_id = s.student_id
          and e.score is null
    ) as ungraded_courses
from students s
where exists (
    select 1
    from enrollments e
    where e.student_id = s.student_id
      and e.score is null
)
order by s.student_id;
