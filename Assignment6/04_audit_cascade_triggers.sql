-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
create or replace trigger trg_enrollments_audit
after insert or update or delete on enrollments
for each row
declare
    v_action enrollment_audit.action%type;
begin
    -- the predicates tell the three events apart
    if inserting then
        v_action := 'I';
    elsif updating then
        v_action := 'U';
    else
        v_action := 'D';
    end if;

    -- for an INSERT every :OLD value is NULL, for a DELETE every :NEW value is NULL,
    -- so COALESCE finds the key columns on whichever side exists;
    -- changed_by (USER) and changed_at (SYSTIMESTAMP) come from the column defaults
    insert into enrollment_audit
        (audit_id, enrollment_id, student_id, course_id, action,
         old_status, new_status, old_score, new_score, old_grade, new_grade)
    values
        (enrollment_audit_seq.nextval,
         coalesce(:new.enrollment_id, :old.enrollment_id),
         coalesce(:new.student_id,    :old.student_id),
         coalesce(:new.course_id,     :old.course_id),
         v_action,
         :old.status, :new.status,
         :old.score,  :new.score,
         :old.grade,  :new.grade);
end trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
create or replace trigger trg_students_status_cascade
after update of status on students
for each row
-- a WHEN clause cannot use package constants, so the literal 'Active' is typed here
when (old.status = 'Active' and new.status <> 'Active')
declare
    v_changed number;
begin
    -- these updates fire the ENROLLMENTS triggers too (audit, capacity and maintenance)
    update enrollments
    set    status = 'Dropped'
    where  student_id = :new.student_id
    and    status     = reg_constants_pkg.c_enrollment_active;

    -- read SQL%ROWCOUNT before any other statement resets it
    v_changed := sql%rowcount;
    dbms_output.put_line('Student ' || :new.student_id || ': ' || v_changed ||
                         ' Active enrollment(s) set to Dropped');
end trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Hirwa Imanzi  Kelly  | ID: 29567
-- ===========================================
create or replace trigger trg_enrollments_capacity
after insert or update of status on enrollments
declare
begin
    -- one query after the whole statement has finished; the table is not mutating at this point
    for r in (select c.course_code, c.max_students, count(*) as active_count
              from   courses c
              join   enrollments e on e.course_id = c.course_id
              where  e.status = reg_constants_pkg.c_enrollment_active
              group by c.course_id, c.course_code, c.max_students
              having count(*) > c.max_students
              order by c.course_code) loop
        -- the error undoes the whole INSERT or UPDATE statement
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.active_count || ' of ' || r.max_students || ' seats taken');
    end loop;
end trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Hirwa Imanzi  Kelly  | ID: 29567
-- ===========================================
create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments
begin
    -- Statement level is the right level because maintenance mode concerns the operation as a whole,
    -- not any single row: the trigger runs once, before any row is touched, and it runs even when the
    -- statement would have affected zero rows or thousands, so there is no wasted work.
    if trg_support_pkg.is_maintenance_mode then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
            'ENROLLMENTS cannot be changed right now');
    end if;
end trg_enrollments_maintenance;
/

set serveroutput on
declare
    v_count number;
    v_text  varchar2(100);

    procedure expect_error (p_test in varchar2, p_expected in pls_integer, p_sql in varchar2)
    is
    begin
        execute immediate p_sql;
        dbms_output.put_line(rpad(p_test, 34) || 'FAIL (no error was raised)');
    exception
        when others then
            dbms_output.put_line(rpad(p_test, 34) ||
                case when sqlcode = p_expected then 'PASS' else 'FAIL' end || ' (SQLCODE ' || sqlcode || ')');
    end expect_error;
begin
    -- R7: one insert, one update and one delete of the same enrollment
    insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    values (enrollment_seq.nextval, 1010, 103, null, null);
    update enrollments set score = 87.3 where student_id = 1010 and course_id = 103;
    delete from enrollments where student_id = 1010 and course_id = 103;

    for r in (select action, count(*) as cnt
              from   enrollment_audit
              group by action
              order by action) loop
        dbms_output.put_line('audit ' || r.action || ' = ' || r.cnt);
    end loop;
    for r in (select * from enrollment_audit order by audit_id) loop
        dbms_output.put_line(r.action || ' | status ' || nvl(r.old_status, '-') || ' -> ' || nvl(r.new_status, '-') ||
            ' | score ' || nvl(to_char(r.old_score), '-') || ' -> ' || nvl(to_char(r.new_score), '-') ||
            ' | grade ' || nvl(r.old_grade, '-') || ' -> ' || nvl(r.new_grade, '-'));
    end loop;

    -- R8: suspending an Active student drops the enrollments (the trigger prints the count)
    update students set status = 'Suspended' where student_id = 1049;
    select status into v_text from enrollments where student_id = 1049 and course_id = 104;
    dbms_output.put_line('1049 in course 104 is now: ' || v_text);

    -- R4: a fourth Active enrollment in a course with 3 seats is rejected and undone
    update courses set max_students = 3 where course_id = 115;
    expect_error('R4 course 115 over capacity', trg_support_pkg.c_err_course_full,
        q'[insert into enrollments (enrollment_id, student_id, course_id) values (enrollment_seq.nextval, 1020, 115)]');
    select count(*) into v_count from enrollments where student_id = 1020 and course_id = 115;
    dbms_output.put_line('1020 in course 115 after the rejected insert: ' || v_count || ' row(s)');

    -- R10: maintenance mode on blocks the change, off allows it again
    trg_support_pkg.set_maintenance_mode(true);
    expect_error('R10 maintenance mode on', trg_support_pkg.c_err_maintenance_mode,
        q'[delete from enrollments where enrollment_id = 75]');
    trg_support_pkg.set_maintenance_mode(false);
    update enrollments set status = status where enrollment_id = 75;
    dbms_output.put_line('R10 maintenance mode off: update allowed');

    rollback;
end;
/

select count(*) as enrollments_now from enrollments;
select count(*) as audit_rows_now  from enrollment_audit;
select status       from students where student_id = 1049;
select max_students from courses  where course_id  = 115;

select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
order by table_name, trigger_name;

