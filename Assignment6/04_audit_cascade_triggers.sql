

--Phase 3: Audit, Cascade and Statement-Level Triggers

-- ===========================================
-- trigger :trg_enrollments_audit
-- table   : ENROLLMENTS
-- timing  : AFTER | level: ROW
-- events  : INSERT OR UPDATE OR DELETE
-- rules   : R7
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

set serveroutput on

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
 else
     v_action := 'D';
end if;
    
insert into enrollment_audit ( audit_id, enrollment_id, student_id, course_id, action,
 old_status, new_status, old_score, new_score, old_grade, new_grade, changed_by, changed_at) 
 
 values ( enrollment_audit_seq.nextval, nvl(:new.enrollment_id, :old.enrollment_id),
 nvl(:new.student_id,    :old.student_id), nvl(:new.course_id,     :old.course_id), v_action,
 :old.status, :new.status, :old.score,  :new.score,  :old.grade,  :new.grade, user, systimestamp);

end;
/


-- ===========================================
-- trigger :trg_students_status_cascade 
-- table   : STUDENTS
-- timing  : AFTER | level: ROW With only when active then non-active
-- events  : UPDATE OF status
-- rules   : R8
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

set serveroutput on

create or replace trigger trg_students_status_cascade
after update of status on students
for each row
when (old.status = 'Active' and new.status <> 'Active')

begin
update enrollments set status = 'Dropped'
where student_id = :new.student_id and status     = 'Active';

dbms_output.put_line('cascade: ' || sql%rowcount || ' enrollment(s) dropped for student ' || :new.student_id);

end;
/
 
--testing the trg_students_status_cascade
set serveroutput on;

select student_id, count(*) 
from enrollments 
where status = 'Active' 
group by student_id 
fetch first 1 rows only;

set serveroutput on;

begin

    update students set status = 'Suspended' where student_id = 1001;
end;
/

-- Verify the cascade in the audit table
select enrollment_id, action, old_status, new_status
from enrollment_audit
where student_id = 1001;

-- Rollback
rollback;

      

-- ===========================================
-- trigger :trg_enrollments_capacity 
-- table   : ENROLLMENTS
-- timing  : AFTER | level: statement
-- events  : INSERT OR UPDATE OF status
-- rules   : R4
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

set serveroutput on

create or replace trigger trg_enrollments_capacity
after insert or update of status on enrollments
declare

v_code courses.course_code%type;
v_active number;
v_max courses.max_students%type;
v_found boolean := false;

begin

for r in ( select c.course_code, c.max_students, count(e.enrollment_id) as cnt
from courses c
join enrollments e on e.course_id = c.course_id
where e.status = 'Active'
group by c.course_code, c.max_students
having count(e.enrollment_id) > c.max_students
 ) loop
    
v_code := r.course_code; v_active := r.cnt; v_max := r.max_students;
v_found := true;
exit;
end loop;

if v_found then
 trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, v_code || ' has ' || v_active || ' of ' || v_max || ' seats taken');
 end if;
end;
/

-- ===========================================
-- trigger :trg_enrollments_maintenance
-- table   : ENROLLMENTS
-- timing  : BEFORE | level: statement
-- events  : INSERT OR UPDATE OR DELETE
-- rules   : R10
-- author  : Uwimpuhwe luce Clemence | id: 20251IMA036
-- ===========================================

--why statement_level : R10 blocks the whole no matter how many rows are affected,

set serveroutput on

create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments

begin

if trg_support_pkg.is_maintenance_mode then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode, 'ENROLLMENTS is locked for maintenance' );
end if;

end;
/