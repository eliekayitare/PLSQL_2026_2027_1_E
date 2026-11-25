-- file: 06_integration_test.sql
-- phase 5: single-transaction integration test for registrar module 2.0 (INSY 8311)
--
-- purpose: runs enrollment, scoring, gpa, session counter, encapsulation, and
--          rollback checks (rules r1-r10) in one transaction
-- author:  ONDO ABESSOLO Diamant Anthony | id: 26237

set serveroutput on;

-- note for p14: run this block by itself first to capture the pls-00302 error
-- screenshot, then keep it commented out so the full script finishes cleanly.
-- begin
--     dbms_output.put_line(registrar_pkg.can_enroll(1010, 103));
-- end;
-- /

declare
    v_msg          varchar2(400);
    v_old_gpa      number;
    v_new_gpa      number;
    v_p1_enr_id    enrollments.enrollment_id%type;
    v_seats_by_id  number;
    v_seats_by_cd  number;
    v_tuition_1001 number;
    v_tuition_1010 number;
begin
    -- set up test data inside the transaction before rolling back at the end
    update students
       set status = 'Suspended'
     where student_id = 1049;

    update courses
       set max_students = 3
     where course_id = 115;

    -- p1: valid enrollment for student 1010 in course 103
    registrar_pkg.enroll_student(1010, 103, v_msg);
    dbms_output.put_line('P1: ' || v_msg);

    select enrollment_id
      into v_p1_enr_id
      from enrollments
     where student_id = 1010
       and course_id = 103;

    -- p2: duplicate enrollment rejected for student 1001 in 'CS101'
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    dbms_output.put_line('P2: ' || v_msg);

    -- p3: low gpa rejected for 500-level course 'CS501'
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    dbms_output.put_line('P3: ' || v_msg);

    -- p4: inactive/suspended student 1049 rejected for course 104
    registrar_pkg.enroll_student(1049, 104, v_msg);
    dbms_output.put_line('P4: ' || v_msg);

    -- p5: full course 'ENG101' rejected for student 1020
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    dbms_output.put_line('P5: ' || v_msg);

    -- p6: unknown course code 'XX999' rejected for student 1030
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    dbms_output.put_line('P6: ' || v_msg);

    -- p7: seats_left by course id (103) and by course code ('CS202')
    v_seats_by_id := reg_util_pkg.seats_left(103);
    v_seats_by_cd := reg_util_pkg.seats_left('CS202');
    dbms_output.put_line('P7: seats_left(103)=' || nvl(to_char(v_seats_by_id), 'NULL') ||
                         ', seats_left(CS202)=' || nvl(to_char(v_seats_by_cd), 'NULL'));

    -- p8: valid score 87.3 on p1 enrollment (rounds to 87.5 -> B)
    registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
    dbms_output.put_line('P8: ' || v_msg);

    -- p9: invalid score 105 rejected on enrollment 5
    registrar_pkg.record_score(5, 105, v_msg);
    dbms_output.put_line('P9: ' || v_msg);

    -- p10: recalculate gpa for student 1010
    registrar_pkg.recalculate_gpa(1010, v_msg, v_old_gpa, v_new_gpa);
    dbms_output.put_line('P10: ' || v_msg ||
                         ' (old=' || nvl(to_char(v_old_gpa, 'FM990.00'), 'NULL') ||
                         ', new=' || nvl(to_char(v_new_gpa, 'FM990.00'), 'NULL') || ')');

    -- p11: tuition_for_student for 1001 and 1010
    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);
    dbms_output.put_line('P11: 1001=' || reg_util_pkg.format_rwf(v_tuition_1001) ||
                         ', 1010=' || reg_util_pkg.format_rwf(v_tuition_1010));

    -- p12: print session summary before reset
    dbms_output.put_line('P12 session summary:');
    registrar_pkg.print_session_summary;

    -- p13: reset session counters and verify zeroed summary
    registrar_pkg.reset_session;
    dbms_output.put_line('P13 session summary after reset:');
    registrar_pkg.print_session_summary;
end;
/

-- p15: roll back test changes and verify clean database state
rollback;

select count(*) as enrollments_after_rollback
  from enrollments;

select count(*) as registrar_log_rows_after_rollback
  from registrar_log;

-- check session counters after rollback and before reset_session
begin
    dbms_output.put_line('Post-rollback session summary (before reset_session):');
    registrar_pkg.print_session_summary;
end;
/