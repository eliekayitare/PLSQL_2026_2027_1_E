set serveroutput on
-- ===========================================
-- PHASE 4: Registration Day integration test
-- Purpose : runs the whole module in one transaction and ends with ROLLBACK
-- Rules   : R1 to R8 are exercised; R9: the test, not the module, decides to roll back
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
set serveroutput on size unlimited

declare
    v_start    date := sysdate;
    v_msg      varchar2(200);
    v_enr_id   enrollments.enrollment_id%type;
    v_score    enrollments.score%type;
    v_old_gpa  students.gpa%type;
    v_new_gpa  students.gpa%type;
    v_invalid  number := 0;
    v_count    number;
begin
    -- Step 1: test conditions
    update students set status = 'Suspended' where student_id = 1049;
    dbms_output.put_line('Step 1: students updated = ' || sql%rowcount);
    update courses set max_students = 3 where course_id = 115;
    dbms_output.put_line('Step 1: courses updated  = ' || sql%rowcount);

    -- Step 2: the seven enrollment requests, listed by a query
    dbms_output.put_line('--- Step 2: enrollment requests ---');
    for r in (
        select 'T1' as test_id, 1010 as student_id, 103 as course_id from dual union all
        select 'T2', 1001, 101 from dual union all
        select 'T3', 1016, 110 from dual union all
        select 'T4', 1049, 104 from dual union all
        select 'T5', 1020, 115 from dual union all
        select 'T6', 9999, 101 from dual union all
        select 'T7', 1030, 999 from dual
        order by 1
    ) loop
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        dbms_output.put_line(r.test_id || ': ' || v_msg);
    end loop;

    -- Step 3: scores
    dbms_output.put_line('--- Step 3: scores ---');
    -- the enrollment created by T1 is found with SQL, not typed in
    select enrollment_id into v_enr_id
    from   enrollments
    where  student_id = 1010 and course_id = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);  dbms_output.put_line('T8 : ' || v_msg);
    pr_record_score(3, 91.2, v_msg);         dbms_output.put_line('T9 : ' || v_msg);
    pr_record_score(5, 105, v_msg);          dbms_output.put_line('T10: ' || v_msg);
    select score into v_score from enrollments where enrollment_id = 5;
    dbms_output.put_line('     enrollment 5 score is still ' || v_score);
    pr_record_score(9999, 80, v_msg);        dbms_output.put_line('T11: ' || v_msg);

    -- Step 4: GPA recalculation
    dbms_output.put_line('--- Step 4: GPA ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    dbms_output.put_line('T12: 1001 ' || to_char(v_old_gpa, 'FM0.00') || ' -> ' || to_char(v_new_gpa, 'FM0.00'));
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    dbms_output.put_line('T13: 1010 ' || to_char(v_old_gpa, 'FM0.00') || ' -> ' || to_char(v_new_gpa, 'FM0.00'));

    -- Step 5: Computer Science report
    dbms_output.put_line('--- Step 5: Computer Science report ---');
    pr_course_report('Computer Science');

    -- Step 6: verification (SQL recap)
    dbms_output.put_line('--- Step 6: registrar_log rows per action for this run ---');
    for r in (select action, count(*) as cnt
              from   registrar_log
              where  logged_at >= v_start and logged_by = user
              group by action
              order by action) loop
        dbms_output.put_line('T14: ' || rpad(r.action, 16) || r.cnt);
    end loop;

    dbms_output.put_line('--- Step 6: status of functions and procedures ---');
    for r in (select object_type, object_name, status
              from   user_objects
              where  object_type in ('FUNCTION', 'PROCEDURE')
              order by object_type, object_name) loop
        dbms_output.put_line(rpad(r.object_type, 11) || rpad(r.object_name, 28) || r.status);
        if r.status <> 'VALID' then
            v_invalid := v_invalid + 1;
        end if;
    end loop;
    dbms_output.put_line('Invalid objects: ' || v_invalid);

    -- Step 7: clean up
    rollback;
    dbms_output.put_line('--- Step 7: after ROLLBACK ---');
    select count(*) into v_count from enrollments;
    dbms_output.put_line('T15: enrollments = ' || v_count);
    select count(*) into v_count from registrar_log where logged_at >= v_start and logged_by = user;
    dbms_output.put_line('T15: log rows from this run = ' || v_count);
end;
/

-- Step 7 evidence in plain SQL
select count(*) as enrollments_now from enrollments;
select count(*) as log_rows_now    from registrar_log;
select student_id, status from students where student_id = 1049;
select course_id, max_students from courses where course_id = 115;