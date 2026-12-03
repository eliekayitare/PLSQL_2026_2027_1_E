
/*
--Author:UMUTONIWASE Joyeuse | ID: 28817
    Assignment 5: Registrar Module 2.0
    Phase 0: Setup and SQL Baseline
    Section 0.1: Create Registrar Log Table and Sequence

    Purpose:
    Check whether REGISTRAR_LOG and REGISTRAR_LOG_SEQ exist.
    Create only the missing objects to avoid duplication.
*/

declare
    v_table_count number;
    v_sequence_count number;
begin
    select count(*)
    into v_table_count
    from user_tables
    where table_name = 'REGISTRAR_LOG';

    if v_table_count = 0 then
        execute immediate '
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
                    ''ENROLL'',
                    ''ENROLL_REJECTED'',
                    ''SCORE'',
                    ''SCORE_REJECTED'',
                    ''GPA_UPDATE''
                ))
            )';
    end if;

    select count(*)
    into v_sequence_count
    from user_sequences
    where sequence_name = 'REGISTRAR_LOG_SEQ';

    if v_sequence_count = 0 then
        execute immediate
            'create sequence registrar_log_seq start with 1 increment by 1';
    end if;
end;
/


/*
    Assignment 5: Registrar Module 2.0
    Phase 0: Setup and SQL Baseline
    Section 0.2: Tuition Baseline

    Purpose:
    Retrieve the active enrollment count, total credits,
    and tuition for students 1001 to 1010.
    Include students with no active enrollments.
*/
select s.first_name||' '||s.last_name as full_name,
count(case when e.status='Active' then 1 end) as active_enrollments,
nvl(sum(case when e.status='Active' then c.credits*150000 else 0 end),0) as tuition,
sum(case when e.status = 'Active' then c.credits else 0 end) as total_credits
from students s
left join enrollments e on s.student_id=e.student_id
left join courses c on e.course_id=c.course_id
where s.student_id between 1001 and 1010
group by s.student_id,s.first_name,s.last_name;


/*
    Assignment 5: Registrar Module 2.0
    Phase 0: Setup and SQL Baseline
    Section 0.2: Grade Distribution

    Purpose:
    Display the number of A, B, C, D, F and ungraded
    enrollments for every Computer Science course.
*/

select c.course_code,
count(case when e.score >= 90 then 1 end) as grade_a,
count(case when e.score >= 80 and e.score < 90 then 1 end) as grade_b,
count(case when e.score >= 70 and e.score < 80 then 1 end) as grade_c,
count(case when e.score >= 60 and e.score < 70 then 1 end) as grade_d,
count(case when e.score < 60 then 1 end) as grade_f,
count(case when e.score is null then 1 end) as ungraded
from courses c
left join enrollments e
on c.course_id = e.course_id
where c.department = 'Computer Science'
group by c.course_code
order by c.course_code;

/*
    Assignment 5: Registrar Module 2.0
    Phase 0: Setup and SQL Baseline
    Section 0.2: Existing Functions and Procedures

    Purpose:
    List all standalone functions and procedures
    with their compilation status.
*/

select object_name,
object_type,
status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

