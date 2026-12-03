-- ===========================================
-- PHASE 0.1: ENROLLMENT_AUDIT table and sequence (created only when missing)
-- Purpose : audit trail of every insert, update and delete on ENROLLMENTS (R7)
-- Note    : no foreign key to ENROLLMENTS, so audit rows survive when an enrollment is deleted
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
set serveroutput on
declare
    v_count number;
begin
    select count(*) into v_count from user_tables where table_name = 'ENROLLMENT_AUDIT';
    if v_count = 0 then
        execute immediate 'create table enrollment_audit (
            audit_id      number primary key,
            enrollment_id number,
            student_id    number,
            course_id     number,
            action        char(1) not null,
            old_status    varchar2(20),
            new_status    varchar2(20),
            old_score     number(5,2),
            new_score     number(5,2),
            old_grade     varchar2(2),
            new_grade     varchar2(2),
            changed_by    varchar2(30) default user,
            changed_at    timestamp default systimestamp,
            constraint chk_enrollment_audit_action check (action in (''I'', ''U'', ''D''))
        )';
        dbms_output.put_line('ENROLLMENT_AUDIT created');
    else
        dbms_output.put_line('ENROLLMENT_AUDIT already exists, kept');
    end if;

    select count(*) into v_count from user_sequences where sequence_name = 'ENROLLMENT_AUDIT_SEQ';
    if v_count = 0 then
        execute immediate 'create sequence enrollment_audit_seq start with 1';
        dbms_output.put_line('ENROLLMENT_AUDIT_SEQ created');
    else
        dbms_output.put_line('ENROLLMENT_AUDIT_SEQ already exists, kept');
    end if;
end;
/

-- ===========================================
-- PHASE 0.2 (a): Grade mismatches
-- Purpose : graded enrollments whose stored grade differs from the grade rule R5 gives
-- Author  : Hirwa Imanzi  Kelly  | ID: 29567
-- ===========================================
select *
from (
    select e.enrollment_id,
           s.first_name || ' ' || s.last_name as student_name,
           c.course_code,
           e.score,
           e.grade as stored_grade,
           case when e.score >= 90 then 'A'
                when e.score >= 80 then 'B'
                when e.score >= 70 then 'C'
                when e.score >= 60 then 'D'
                else 'F' end as correct_grade
    from   enrollments e
    join   students s on s.student_id = e.student_id
    join   courses  c on c.course_id  = e.course_id
    where  e.score is not null
)
where nvl(stored_grade, '-') <> correct_grade
order by enrollment_id;

-- ===========================================
-- PHASE 0.2 (b): Capacity check
-- Purpose : courses with more Active enrollments than max_students (an empty result is valid)
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
select c.course_code, c.max_students, count(*) as active_enrollments
from   courses c
join   enrollments e on e.course_id = c.course_id
where  e.status = 'Active'
group by c.course_id, c.course_code, c.max_students
having count(*) > c.max_students
order by c.course_code;

-- ===========================================
-- PHASE 0.2 (c): Formatting check
-- Purpose : students whose e-mail is not lower case or whose names are not in proper case
-- Author  : Hirwa Imanzi  Kelly  | ID: 29567
-- ===========================================
select student_id, first_name, last_name, email
from   students
where  email      <> lower(email)
   or  first_name <> initcap(first_name)
   or  last_name  <> initcap(last_name)
order by student_id;