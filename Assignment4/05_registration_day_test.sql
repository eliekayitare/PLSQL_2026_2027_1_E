set serveroutput on;
set define off;

-- =========================================================================
-- PHASE 4: REGISTRATION DAY INTEGRATION TEST (`05_registration_day_test.sql`)
-- Purpose : End-to-end simulation of Registration Day (Steps 1-7, T1-T15)
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================

declare
    v_msg         varchar2(300);
    v_enr_id      enrollments.enrollment_id%type;
    v_old_gpa     students.gpa%type;
    v_new_gpa     students.gpa%type;
    v_changed     number;
    v_unchanged   number;
    v_enr_count   number;
    v_log_count   number;

    --cursor for the 7 Registration Day enrollment requests (Step 2)
    cursor c_requests is
        select 'T1' as test_id, 1010 as student_id, 103 as course_id from dual union all
        select 'T2' as test_id, 1001 as student_id, 101 as course_id from dual union all
        select 'T3' as test_id, 1016 as student_id, 110 as course_id from dual union all
        select 'T4' as test_id, 1049 as student_id, 104 as course_id from dual union all
        select 'T5' as test_id, 1020 as student_id, 115 as course_id from dual union all
        select 'T6' as test_id, 9999 as student_id, 101 as course_id from dual union all
        select 'T7' as test_id, 1030 as student_id, 999 as course_id from dual;
begin
    dbms_output.put_line('=========================================================================');
    dbms_output.put_line('STARTING REGISTRATION DAY SIMULATION (PHASE 4)');
    dbms_output.put_line('=========================================================================');

    -- ---------------------------------------------------------------------
    -- STEP 1: TEST CONDITIONS
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- STEP 1: SETTING TEST CONDITIONS ---');
    update students set status = 'Suspended' where student_id = 1049;
    update courses  set max_students = 3     where course_id = 115;
    dbms_output.put_line('Student 1049 set to Suspended; Course 115 max_students set to 3.');

    -- ---------------------------------------------------------------------
    -- STEP 2: ENROLLMENT REQUESTS (T1 - T7)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- STEP 2: PROCESSING ENROLLMENT REQUESTS (T1 - T7) ---');
    for r_req in c_requests loop
        pr_enroll_student(r_req.student_id, r_req.course_id, v_msg);
        dbms_output.put_line('[' || r_req.test_id || '] Enroll ' || r_req.student_id ||
                             ' in ' || r_req.course_id || ' => ' || v_msg);
    end loop;

    -- ---------------------------------------------------------------------
    -- STEP 3: RECORDING SCORES (T8 - T11)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- STEP 3: RECORDING SCORES (T8 - T11) ---');

    -- T8: Score 87.3 for new enrollment of student 1010 in course 103
    select enrollment_id into v_enr_id
    from enrollments
    where student_id = 1010 and course_id = 103;

    pr_record_score(v_enr_id, 87.3, v_msg);
    dbms_output.put_line('[T8]  Score 87.3 for 1010 in 103 (enr_id=' || v_enr_id || ') => ' || v_msg);

    -- T9: Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_msg);
    dbms_output.put_line('[T9]  Score 91.2 for enrollment 3 => ' || v_msg);

    -- T10: Score 105 for enrollment 5
    pr_record_score(5, 105, v_msg);
    dbms_output.put_line('[T10] Score 105 for enrollment 5  => ' || v_msg);

    -- T11: Score 80 for enrollment 9999
    pr_record_score(9999, 80, v_msg);
    dbms_output.put_line('[T11] Score 80 for enrollment 9999 => ' || v_msg);

    -- ---------------------------------------------------------------------
    -- STEP 4: GPA RECALCULATION (T12 - T13 + Batch check)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- STEP 4: GPA RECALCULATION (T12 - T13) ---');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    dbms_output.put_line('[T12] Student 1001 GPA: ' || to_char(v_old_gpa, '0.00') || ' -> ' || to_char(v_new_gpa, '0.00'));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    dbms_output.put_line('[T13] Student 1010 GPA: ' || to_char(v_old_gpa, '0.00') || ' -> ' || to_char(v_new_gpa, '0.00'));

    -- ---------------------------------------------------------------------
    -- STEP 5: COURSE REPORT FOR COMPUTER SCIENCE
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- STEP 5: COURSE REPORT (COMPUTER SCIENCE) ---');
    pr_course_report('Computer Science');

    -- ---------------------------------------------------------------------
    -- STEP 6: VERIFICATION (LOG SUMMARY & OBJECT VALIDITY - T14)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- STEP 6: VERIFICATION (T14) ---');
    for r_log in (
        select action, count(*) as cnt
        from registrar_log
        group by action
        order by action
    ) loop
        dbms_output.put_line('Action: ' || rpad(r_log.action, 18) || ' | Count: ' || r_log.cnt);
    end loop;

    dbms_output.put_line(chr(10) || 'Object Compilation Status:');
    for r_obj in (
        select object_name, object_type, status
        from user_objects
        where object_type in ('FUNCTION', 'PROCEDURE')
          and (object_name like 'FN_%' or object_name like 'PR_%')
        order by object_type, object_name
    ) loop
        dbms_output.put_line(rpad(r_obj.object_type, 12) || rpad(r_obj.object_name, 26) || r_obj.status);
    end loop;

    -- ---------------------------------------------------------------------
    -- STEP 7: CLEAN UP & ROLLBACK VERIFICATION (T15)
    -- ---------------------------------------------------------------------
    rollback;

    select count(*) into v_enr_count from enrollments;
    select count(*) into v_log_count from registrar_log;

    dbms_output.put_line(chr(10) || '--- STEP 7: POST-ROLLBACK VERIFICATION (T15) ---');
    dbms_output.put_line('[T15] Enrollments count after ROLLBACK : ' || v_enr_count);
    dbms_output.put_line('[T15] Registrar log rows after ROLLBACK: ' || v_log_count);

    dbms_output.put_line(chr(10) || '=========================================================================');
    dbms_output.put_line('REGISTRATION DAY INTEGRATION TEST COMPLETED SUCCESSFULLY');
    dbms_output.put_line('=========================================================================');
exception
    when others then
        rollback;
        dbms_output.put_line('TEST SUITE FAILED: ' || sqlerrm);
        raise;
end;
/