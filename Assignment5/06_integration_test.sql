SET SERVEROUTPUT ON;

DECLARE
    v_msg         VARCHAR2(400);
    v_old_gpa     NUMBER;
    v_new_gpa     NUMBER;
    v_p1_enr_id   NUMBER;
    v_cnt_enr     NUMBER;
    v_cnt_log     NUMBER;
BEGIN
    -- Setup test conditions inside transaction
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    -- P1
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);

    SELECT enrollment_id
    INTO v_p1_enr_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    -- P2
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

    -- P3
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

    -- P4
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

    -- P5
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

    -- P6
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);

    -- P7
    DBMS_OUTPUT.PUT_LINE(
        'P7: seats_left(103)=' || reg_util_pkg.seats_left(103) ||
        ', seats_left(CS202)=' || reg_util_pkg.seats_left('CS202')
    );

    -- P8
    registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);

    -- P9
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);

    -- P10
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'P10: ' || TO_CHAR(v_old_gpa, 'FM990.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00')
    );

    -- P11
    DBMS_OUTPUT.PUT_LINE(
        'P11: 1001=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||
        ', 1010=' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010))
    );

    -- P12
    DBMS_OUTPUT.PUT_LINE('P12:');
    registrar_pkg.print_session_summary;

    -- P13
    DBMS_OUTPUT.PUT_LINE('P13:');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    -- P15: Rollback and verify
    ROLLBACK;

    SELECT COUNT(*) INTO v_cnt_enr FROM enrollments;
    SELECT COUNT(*) INTO v_cnt_log FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('P15: enrollments=' || v_cnt_enr || ', registrar_log=' || v_cnt_log);
END;
/

-- P14 test (run separately to capture PLS-00302, then comment out)
-- DECLARE
--     v_res VARCHAR2(100);
-- BEGIN
--     v_res := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /