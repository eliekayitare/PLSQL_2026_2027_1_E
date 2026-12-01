-- ===========================================
-- PHASE 5.1: Integration test for Registrar Module 2.0
-- Purpose : runs P1 to P13 in one transaction, then rolls everything back
-- Rules   : R1-R9 are exercised through the packages; R9: the test, not the packages, rolls back
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
set serveroutput on size unlimited

declare
    v_start     date := sysdate;
    v_msg       varchar2(200);
    v_enr_id    enrollments.enrollment_id%type;
    v_before    enrollments.score%type;
    v_after     enrollments.score%type;
    v_old_gpa   students.gpa%type;
    v_new_gpa   students.gpa%type;

    -- prints one result line and compares it with the expected text (prefix match)
    procedure show_result (p_id in varchar2, p_actual in varchar2, p_expected in varchar2)
    is
    begin
        dbms_output.put_line(rpad(p_id, 5) || rpad(p_actual, 70) || ' ' ||
            case when p_actual like p_expected || '%' then 'OK'
                 else 'DIFFERENT (expected: ' || p_expected || ')' end);
    end show_result;
begin
    -- counters start at zero even if this session has used the package before
    registrar_pkg.reset_session;

    -- test conditions
    update students set status = 'Suspended' where student_id = 1049;
    dbms_output.put_line('Students suspended   : ' || sql%rowcount);
    update courses set max_students = 3 where course_id = 115;
    dbms_output.put_line('Courses limited to 3 : ' || sql%rowcount);
    dbms_output.put_line('----------------------------------------');

    -- enrollment tests (P2, P3, P5 and P6 use the course-code version)
    registrar_pkg.enroll_student(1010, 103, v_msg);        show_result('P1', v_msg, 'Enrolled');
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);    show_result('P2', v_msg, 'Rejected: ALREADY ENROLLED');
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);    show_result('P3', v_msg, 'Rejected: GPA TOO LOW');
    registrar_pkg.enroll_student(1049, 104, v_msg);        show_result('P4', v_msg, 'Rejected: STUDENT NOT ACTIVE');
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);   show_result('P5', v_msg, 'Rejected: COURSE FULL');
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);    show_result('P6', v_msg, 'Rejected: COURSE NOT FOUND');

    -- P7: both versions of seats_left, after P1 took one seat in course 103
    show_result('P7', reg_util_pkg.seats_left(103) || ' and ' || reg_util_pkg.seats_left('CS202'), '14 and 14');

    -- P8: the enrollment created by P1 is found with SQL, not typed in
    select enrollment_id
    into   v_enr_id
    from   enrollments
    where  student_id = 1010 and course_id = 103;
    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);     show_result('P8', v_msg, 'Score saved: 87.5 (B)');

    -- P9: an invalid score must be rejected and the stored score must not change
    select score into v_before from enrollments where enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    select score into v_after from enrollments where enrollment_id = 5;
    show_result('P9', v_msg, 'Rejected');
    dbms_output.put_line('     score of enrollment 5: before ' || v_before || ', after ' || v_after ||
        case when v_before = v_after then ' (unchanged)' else ' (CHANGED)' end);

    -- P10: GPA of 1010 after the new score
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    show_result('P10', to_char(v_old_gpa, 'FM0.00') || ' -> ' || to_char(v_new_gpa, 'FM0.00'), '2.80 -> 3.05');

    -- P11: tuition of 1001 and of 1010 (now with the new enrollment)
    show_result('P11', reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) || ' and ' ||
                       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)),
                       'RWF 2,100,000 and RWF 1,500,000');

    -- P12: session summary
    dbms_output.put_line('P12  print_session_summary:');
    registrar_pkg.print_session_summary;

    -- evidence that every call was logged (R8)
    dbms_output.put_line('--- registrar_log rows per action for this run ---');
    for r in (select action, count(*) as cnt
              from   registrar_log
              where  logged_at >= v_start and logged_by = user
              group by action
              order by action) loop
        dbms_output.put_line(rpad(r.action, 18) || r.cnt);
    end loop;

    -- the caller decides: everything is undone (COMMIT would have kept the test data)
    rollback;
    dbms_output.put_line('ROLLBACK done');

    -- README question 3: summary after the ROLLBACK and before reset_session
    dbms_output.put_line('Summary after ROLLBACK, before reset_session:');
    registrar_pkg.print_session_summary;

    -- P13: reset, then print again
    registrar_pkg.reset_session;
    dbms_output.put_line('P13  after reset_session:');
    registrar_pkg.print_session_summary;
end;
/

-- P14: registrar_pkg.can_enroll is private (it exists only in the package body).
-- To produce the screenshot, remove the leading dashes of the block below, run that block on its own,
-- screenshot the PLS-00302 error, and comment it out again so that this script runs without error.
-- begin
--     dbms_output.put_line(registrar_pkg.can_enroll(1010, 103));
-- end;
-- /

-- P15: proof that the ROLLBACK restored everything
select count(*) as enrollments_now from enrollments;
select count(*) as log_rows_now    from registrar_log;
select student_id, status from students where student_id = 1049;
select course_id, max_students from courses where course_id = 115;