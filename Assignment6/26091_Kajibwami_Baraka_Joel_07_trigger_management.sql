set serveroutput on;
-- ===============================================
-- Phase 5: Go-Live Testing and Trigger Management
-- Task 5.2: Trigger Management
-- Implementation code
-- ===============================================
-- Part A: Display all triggers
select
    trigger_name,
    table_name,
    trigger_type,
    triggering_event,
    status
from user_triggers
order by table_name, trigger_name;

-- Part B: Disable the audit trigger
alter trigger trg_enrollments_audit disable;
select trigger_name, status
from user_triggers
where trigger_name = 'TRG_ENROLLMENTS_AUDIT';

--Part C: Test whether audits recording is disabled

declare
    v_before number;
    v_after number;
begin

    select count(*)
    into v_before
    from enrollment_audit
    where enrollment_id = 1;

    update enrollments
    set score = score
    where enrollment_id = 1;

    select count(*)
    into v_after
    from enrollment_audit
    where enrollment_id = 1;

    dbms_output.put_line(
        'audit records before: ' || v_before
    );

    dbms_output.put_line(
        'audit records after: ' || v_after
    );

    if v_before = v_after then
        dbms_output.put_line(
            'test: pass - no audit record created'
        );
    else
        dbms_output.put_line(
            'test: fail - audit record created'
        );
    end if;

    rollback;

end;
/


-- Part D: Enable the audit trigger again
alter trigger trg_enrollments_audit enable;
select trigger_name, status
from user_triggers
where trigger_name = 'TRG_ENROLLMENTS_AUDIT';

-- Verification of all triggers
select
    trigger_name,
    status
from user_triggers
order by trigger_name;

-- Verify package and trigger compilation
select
    object_name,
    object_type,
    status
from user_objects
where object_name in (
    'TRG_SUPPORT_PKG',
    'REPORT_PKG',
    'REG_UTIL_PKG',
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
order by object_type, object_name;