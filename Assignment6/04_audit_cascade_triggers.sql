-- =========================================
-- Phase 3: Audit, Cascade, and Statement-Level Triggers
-- Student: Ikaze Regis | ID: 28757
-- =========================================
set serveroutput on;

-- 1. trg_enrollments_audit (R7)
-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R7
-- ===========================================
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

 insert into enrollment_audit (
  audit_id, enrollment_id, student_id, course_id, action,
  old_status, new_status, old_score, new_score, old_grade, new_grade
 ) values (
  enrollment_audit_seq.nextval,
  nvl(:new.enrollment_id, :old.enrollment_id),
  nvl(:new.student_id, :old.student_id),
  nvl(:new.course_id, :old.course_id),
  v_action,
  :old.status, :new.status,
  :old.score, :new.score,
  :old.grade, :new.grade
 );
end;
/

-- 2. trg_students_status_cascade (R8)
-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table : STUDENTS
-- Timing : AFTER | Level: ROW
-- Events : UPDATE OF status
-- Rules : R8
-- ===========================================
create or replace trigger trg_students_status_cascade
after update of status on students
for each row
when (old.status = 'Active' and new.status != 'Active')
begin
 update enrollments
 set status = 'Dropped'
 where student_id = :new.student_id
 and status = 'Active';
 
 dbms_output.put_line('Student ' || :new.student_id || ': ' || sql%rowcount || ' enrollment(s) set to Dropped.');
end;
/

-- 3. trg_enrollments_capacity (R4)
-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules : R4
-- ===========================================
create or replace trigger trg_enrollments_capacity
after insert or update of status on enrollments
declare
 v_count number;
begin
 select count(*) into v_count
 from (
  select c.course_id, c.max_students, count(e.enrollment_id) as active_enrollments
  from courses c
  join enrollments e on c.course_id = e.course_id and e.status = 'Active'
  group by c.course_id, c.max_students
  having count(e.enrollment_id) > c.max_students
 );
 
 if v_count > 0 then
  trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'One or more courses are over capacity');
 end if;
end;
/

-- 4. trg_enrollments_maintenance (R10)
-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R10
-- ===========================================
create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments
begin
 if trg_support_pkg.is_maintenance_mode then
  trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
 end if;
end;
/