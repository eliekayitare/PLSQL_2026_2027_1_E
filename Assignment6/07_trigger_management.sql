-- =========================================
-- Phase 5.2: Trigger Management (Combined Output)
-- Student: Ikaze Regis | ID: 28757
-- =========================================
set serveroutput on;

-- 1. List all triggers
prompt =========================================
prompt 1. CURRENT TRIGGERS
prompt =========================================
begin
 for r in (select trigger_name, table_name, trigger_type, triggering_event, status from user_triggers where trigger_name like 'TRG_%' order by trigger_name) loop
  dbms_output.put_line(r.trigger_name || ' | ' || r.table_name || ' | ' || r.trigger_type || ' | ' || r.triggering_event || ' | ' || r.status);
 end loop;
end;
/

-- 2. Disable audit trigger, run update, prove no audit row
prompt =========================================
prompt 2. DISABLE AUDIT TRIGGER
prompt =========================================
alter trigger trg_enrollments_audit disable;

prompt Updating enrollment 1...
update enrollments set score = score where enrollment_id = 1;

prompt Checking audit table...
declare
 v_count number;
begin
 select count(*) into v_count from enrollment_audit;
 dbms_output.put_line('Audit rows found: ' || v_count);
end;
/

prompt Rolling back...
rollback;

prompt Re-enabling trigger...
alter trigger trg_enrollments_audit enable;

-- 3. Show all objects are VALID and ENABLED
prompt =========================================
prompt 3. OBJECT STATUS
prompt =========================================
begin
 for r in (select object_name, object_type, status from user_objects where object_type in ('TRIGGER', 'PACKAGE', 'PACKAGE BODY') and (object_name like 'TRG_%' or object_name like 'REG_%') order by object_type, object_name) loop
  dbms_output.put_line(r.object_name || ' | ' || r.object_type || ' | ' || r.status);
 end loop;
 
 for t in (select trigger_name, status from user_triggers where trigger_name like 'TRG_%' order by trigger_name) loop
  dbms_output.put_line('TRIGGER ' || t.trigger_name || ' | ' || t.status);
 end loop;
end;
/

-- 4. Run the three Phase 0 baseline queries again
prompt =========================================
prompt 4. FINAL BASELINE QUERIES
prompt =========================================

prompt Query 1: Grade mismatches
declare
 v_count number;
begin
 select count(*) into v_count from enrollments e
 where e.score is not null
 and e.grade != case 
                  when e.score >= 90 then 'A'
                  when e.score >= 80 then 'B'
                  when e.score >= 70 then 'C'
                  when e.score >= 60 then 'D'
                  else 'F'
                end;
 dbms_output.put_line('Grade mismatches: ' || v_count);
end;
/

prompt Query 2: Capacity check
declare
 v_count number;
begin
 select count(*) into v_count from (
  select c.course_code from courses c
  join enrollments e on c.course_id = e.course_id and e.status = 'Active'
  group by c.course_code, c.max_students
  having count(e.enrollment_id) > c.max_students
 );
 dbms_output.put_line('Over-capacity courses: ' || v_count);
end;
/

prompt Query 3: Formatting check
declare
 v_count number;
begin
 select count(*) into v_count from students
 where email != lower(email)
    or first_name != initcap(trim(first_name))
    or last_name != initcap(trim(last_name));
 dbms_output.put_line('Format issues: ' || v_count);
end;
/