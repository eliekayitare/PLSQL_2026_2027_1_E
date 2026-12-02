-- =====================================================
-- Phase 3: Audit, cascade and statement-level Triggers
-- Task 3.1: trg_enrollments_audit
-- Implementation code
-- =====================================================

create or replace trigger trg_enrollments_audit
after insert or update or delete on enrollments
for each row
declare
    v_action char(1);
begin

    if inserting then
        v_action := 'I';
    elsif updating then
        v_action := 'U';
    elsif deleting then
        v_action := 'D';
    end if;

    insert into enrollment_audit (
        audit_id,
        enrollment_id,
        student_id,
        course_id,
        action,
        old_status,
        new_status,
        old_score,
        new_score,
        old_grade,
        new_grade,
        changed_by,
        changed_at
    )
    values (
        enrollment_audit_seq.nextval,
        case when deleting then :old.enrollment_id
             else :new.enrollment_id end,
        case when deleting then :old.student_id
             else :new.student_id end,
        case when deleting then :old.course_id
             else :new.course_id end,
        v_action,
        :old.status,
        :new.status,
        :old.score,
        :new.score,
        :old.grade,
        :new.grade,
        user,
        systimestamp
    );

end;
/
-- verification
select *
from enrollment_audit
order by audit_id;

-- Task 3.2: trg_students_status_cascade
--Implementation code

create or replace trigger trg_students_status_cascade
after update of status on students
for each row
when (
    old.status = 'Active'
    and new.status <> 'Active'
)
declare
    v_count number;
begin

    update enrollments
    set status = 'Dropped'
    where student_id = :new.student_id
      and status = 'Active';

    v_count := sql%rowcount;

    dbms_output.put_line(
        v_count || ' enrollment(s) set to Dropped'
    );

end;
/
-- verification
select trigger_name, status
from user_triggers
where trigger_name = 'TRG_STUDENTS_STATUS_CASCADE';

-- Task 3.3: trg_enrollments_capacity
-- Implementation code

create or replace trigger trg_enrollments_capacity
after insert or update of status on enrollments
declare
    v_course_code courses.course_code%type;
    v_count number;
    v_capacity number;
begin

    for r in (
        select
            c.course_id,
            c.course_code,
            c.max_students,
            count(e.enrollment_id) as active_count
        from courses c
        join enrollments e
            on c.course_id = e.course_id
        where e.status = 'Active'
        group by
            c.course_id,
            c.course_code,
            c.max_students
        having count(e.enrollment_id) > c.max_students
    )
    loop

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' ||
            r.active_count || ' of ' ||
            r.max_students || ' seats taken'
        );

    end loop;

end;
/
-- verification
select trigger_name, status
from user_triggers
where trigger_name = 'TRG_ENROLLMENTS_CAPACITY';

-- Task 3.4: trg_enrollments_maintenance
--Implementation code

create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments
begin

    if trg_support_pkg.is_maintenance_mode then

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment table is under maintenance'
        );

    end if;

end;
/
-- verification
select trigger_name, status
from user_triggers
where trigger_name = 'TRG_ENROLLMENTS_MAINTENANCE';

-- Phase 3 Verification
select
    trigger_name,
    trigger_type,
    triggering_event,
    status
from user_triggers
where trigger_name in (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
order by trigger_name;

