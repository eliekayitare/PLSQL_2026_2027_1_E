
-- ===========================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 0: SETUP AND SQL BASELINE
-- QUESTION 0.1: THE LOG TABLE
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

-- create registrar_log table

create table registrar_log (
    log_id number primary key,
    action varchar2(30) not null,
    student_id number,
    course_id number,
    details varchar2(400),
    logged_by varchar2(30) default user,
    logged_at date default sysdate,

    constraint chk_registrar_log_action
    check (
        action in (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);

-- create registrar_log sequence

create sequence registrar_log_seq
start with 1
increment by 1;

-- ===========================================
-- QUESTION 0.2: SQL BASELINE QUERIES
-- ===========================================

-- 0.2.1 course capacity overview

select
    c.course_code,
    c.course_name,
    c.max_students,
    count(e.enrollment_id) as active_enrollments,
    c.max_students - count(e.enrollment_id) as seats_left,
    round(
        count(e.enrollment_id) / nullif(c.max_students, 0) * 100,
        1
    ) as fill_rate
from courses c
left join enrollments e
    on c.course_id = e.course_id
    and e.status = 'Active'
group by
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
order by fill_rate desc;


-- 0.2.2 gpa check

select
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa as stored_gpa,
    least(
        4.00,
        round(avg(e.score) / 25, 2)
    ) as calculated_gpa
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
    s.gpa - least(4.00, round(avg(e.score) / 25, 2))
) > 0.5
order by s.student_id;


-- 0.2.3 students waiting for grades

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

