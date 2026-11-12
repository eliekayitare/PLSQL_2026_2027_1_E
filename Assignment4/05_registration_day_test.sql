------phase 4: registration day integration
---script: 05_registration_day_test.sql
-- phase 4: registration day integration test
-- author: iranzi fidele | id: 29604
 
set serveroutput on;
set linesize 200;
-- run this script using f5 (run script) in sql developer.

variable v_start_log_id number;
variable v_enrollment_before number;

declare
    v_msg       varchar2(200);
    v_enr_id    number;
    v_old       number;
    v_new       number;
    v_count     number;
    v_invalid   number := 0;
    v_before    number;
    v_log_start number;
begin
    dbms_output.put_line('============================================================');
    dbms_output.put_line('        auca registration day integration test');
    dbms_output.put_line('============================================================');

    -- step 0: save the starting values for verification
    select nvl(max(log_id), 0)
    into v_log_start
    from registrar_log;

    select count(*)
    into v_before
    from enrollments;

    :v_start_log_id := v_log_start;
    :v_enrollment_before := v_before;

    dbms_output.put_line('starting enrollment count: ' || v_before);
    dbms_output.put_line('starting log id: ' || v_log_start);

    -- step 1: prepare test conditions
   begin
    update students set status = 'suspended' where student_id = 1049;
    update courses set max_students = 3 where course_id = 115;
    dbms_output.put_line('step 1: test conditions prepared.');
    commit;
end; 
/

-- step 2: process seven enrollment requests
set serveroutput on;
declare
    v_msg varchar2(200);
begin
    dbms_output.put_line('--- step 2: enrollment requests ---');
    for r in (
        select 1010 as student_id, 103 as course_id from dual union all
        select 1001, 101 from dual union all
        select 1016, 110 from dual union all
        select 1049, 104 from dual union all
        select 1020, 115 from dual union all
        select 9999, 101 from dual union all
        select 1030, 999 from dual
    )
    loop
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        dbms_output.put_line('student ' || r.student_id || ', course ' || r.course_id || ': ' || v_msg);
    end loop;
end;
/

-- step 3: record scores
set serveroutput on;
declare
    v_msg    varchar2(200);
    v_enr_id number;
begin
    dbms_output.put_line('--- step 3: record scores ---');

    -- t8: score for student 1010 in course 103
    begin
        select enrollment_id
        into v_enr_id
        from enrollments
        where student_id = 1010
          and course_id = 103;

        pr_record_score(v_enr_id, 87.3, v_msg);
        dbms_output.put_line('t8: ' || v_msg);
    exception
        when no_data_found then
            dbms_output.put_line('t8: enrollment not found.');
    end;

    -- t9: score for enrollment 3
    pr_record_score(3, 91.2, v_msg);
    dbms_output.put_line('t9: ' || v_msg);

    -- t10: invalid score for enrollment 5
    pr_record_score(5, 105, v_msg);
    dbms_output.put_line('t10: ' || v_msg);

    -- t11: enrollment does not exist
    pr_record_score(9999, 80, v_msg);
    dbms_output.put_line('t11: ' || v_msg);
end;
/

-- step 4: recalculate gpa
set serveroutput on;
declare
    v_old number;
    v_new number;
begin
    dbms_output.put_line('--- step 4: recalculate gpa ---');

    pr_recalculate_gpa(1001, v_old, v_new);
    dbms_output.put_line('t12 student 1001 gpa: ' || v_old || ' -> ' || v_new);

    pr_recalculate_gpa(1010, v_old, v_new);
    dbms_output.put_line('t13 student 1010 gpa: ' || v_old || ' -> ' || v_new);
end;
/

-- step 5: generate computer science course report
set serveroutput on;
begin
    dbms_output.put_line('--- step 5: course report ---');
    pr_course_report('computer science');
end;
/

-- step 6: verify log counts
set serveroutput on;
declare
    v_log_start number := 0;
begin
    dbms_output.put_line('--- step 6: log verification (t14) ---');
    
    for r in (
        select action, count(*) as total
        from registrar_log
        group by action
        order by action
    )
    loop
        dbms_output.put_line(r.action || ': ' || r.total);
    end loop;
end;
/

-- step 7: roll back all test data changes (t15)
set serveroutput on;
declare
    v_cnt_before number;
    v_cnt_after  number;
begin
    dbms_output.put_line('--- step 7: rollback verification (t15) ---');
    
    select count(*) into v_cnt_before from enrollments;

    -- roll back all test data changes
    rollback;

    select count(*) into v_cnt_after from enrollments;

    dbms_output.put_line('enrollments before rollback: ' || v_cnt_before);
    dbms_output.put_line('enrollments after rollback: ' || v_cnt_after);
end;
/