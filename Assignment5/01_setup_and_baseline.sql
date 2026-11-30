-- ===========================================
-- PHASE 0.1: REGISTRAR_LOG and REGISTRAR_LOG_SEQ (created only when missing)
-- Purpose : audit log for every enrollment, score and GPA change (R8)
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
set serveroutput on
declare
    v_count number;
begin
    select count(*) into v_count from user_tables where table_name = 'REGISTRAR_LOG';
    if v_count = 0 then
        execute immediate 'create table registrar_log (
            log_id      number primary key,
            action      varchar2(30) not null,
            student_id  number,
            course_id   number,
            details     varchar2(400),
            logged_by   varchar2(30) default user,
            logged_at   date default sysdate,
            constraint chk_registrar_log_action check (
                action in (''ENROLL'', ''ENROLL_REJECTED'', ''SCORE'', ''SCORE_REJECTED'', ''GPA_UPDATE''))
        )';
        dbms_output.put_line('REGISTRAR_LOG created');
    else
        dbms_output.put_line('REGISTRAR_LOG already exists, kept');
    end if;

    select count(*) into v_count from user_sequences where sequence_name = 'REGISTRAR_LOG_SEQ';
    if v_count = 0 then
        execute immediate 'create sequence registrar_log_seq start with 1';
        dbms_output.put_line('REGISTRAR_LOG_SEQ created');
    else
        dbms_output.put_line('REGISTRAR_LOG_SEQ already exists, kept');
    end if;
end;
/

-- ===========================================
-- PHASE 0.2 (a): Tuition baseline
-- Purpose : Active enrollments, credits and tuition for students 1001 to 1010
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
select s.student_id,
       s.first_name || ' ' || s.last_name  as student_name,
       count(e.enrollment_id)              as active_enrollments,
       nvl(sum(c.credits), 0)              as total_credits,
       nvl(sum(c.credits), 0) * 150000     as tuition_rwf
from students s
left join enrollments e on e.student_id = s.student_id
                       and e.status = 'Active'
left join courses c on c.course_id = e.course_id
where s.student_id between 1001 and 1010
group by s.student_id, s.first_name, s.last_name
order by s.student_id;

-- ===========================================
-- PHASE 0.2 (b): Grade distribution for Computer Science courses
-- Purpose : A to F counts by rule R6 from the score (not the stored grade) and ungraded counts
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
select c.course_code,
       sum(case when e.score >= 90 then 1 else 0 end)                   as a_count,
       sum(case when e.score >= 80 and e.score < 90 then 1 else 0 end)  as b_count,
       sum(case when e.score >= 70 and e.score < 80 then 1 else 0 end)  as c_count,
       sum(case when e.score >= 60 and e.score < 70 then 1 else 0 end)  as d_count,
       sum(case when e.score < 60 then 1 else 0 end)                    as f_count,
       sum(case when e.enrollment_id is not null
                 and e.score is null then 1 else 0 end)                 as ungraded
from courses c
left join enrollments e on e.course_id = c.course_id
where c.department = 'Computer Science'
group by c.course_id, c.course_code
order by c.course_code;

-- ===========================================
-- PHASE 0.2 (c): Current standalone objects
-- Purpose : the Assignment 4 functions and procedures the packages will replace
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
select object_type, object_name, status
from   user_objects
where  object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

