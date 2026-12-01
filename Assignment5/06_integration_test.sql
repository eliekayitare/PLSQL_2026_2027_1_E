SET SERVEROUTPUT ON;

SELECT 'BEFORE' AS stage,
       (SELECT COUNT(*)  FROM enrollments)                       AS enrollments,
       (SELECT COUNT(*)  FROM registrar_log)                     AS log_rows,
       (SELECT status    FROM students WHERE student_id = 1049)  AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)  AS max_course_115,
       (SELECT gpa       FROM students WHERE student_id = 1010)  AS gpa_1010
FROM dual;

BEGIN
    registrar_pkg.reset_session;

    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

    DBMS_OUTPUT.PUT_LINE('Setup done (not committed): student 1049 Suspended, course 115 max_students = 3');
END;
/

DECLARE
    v_msg          VARCHAR2(400);
    v_enr_p1       enrollments.enrollment_id%TYPE;
    v_seats_id     NUMBER;
    v_seats_code   NUMBER;
    v_score_before enrollments.score%TYPE;
    v_score_after  enrollments.score%TYPE;
    v_old_gpa      NUMBER;
    v_new_gpa      NUMBER;
    v_actual       VARCHAR2(400);

    PROCEDURE show(p_test     IN VARCHAR2,
                   p_call     IN VARCHAR2,
                   p_expected IN VARCHAR2,
                   p_actual   IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_test || ' | ' || p_call);
        DBMS_OUTPUT.PUT_LINE('      Expected: ' || p_expected);
        DBMS_OUTPUT.PUT_LINE('      Actual  : ' || p_actual);
        DBMS_OUTPUT.PUT_LINE('      Result  : '
            || CASE WHEN p_actual LIKE p_expected || '%' THEN 'PASS' ELSE 'FAIL' END);
        DBMS_OUTPUT.PUT_LINE('');
    END show;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========== INTEGRATION TEST ==========');

    registrar_pkg.enroll_student(1010, 103, v_msg);
    show('P1', 'enroll_student(1010, 103, ...)', 'Enrolled', v_msg);

    SELECT enrollment_id
    INTO   v_enr_p1
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    show('P2', 'enroll_student(1001, ''CS101'', ...)', 'Rejected: ALREADY ENROLLED', v_msg);

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    show('P3', 'enroll_student(1016, ''CS501'', ...)', 'Rejected: GPA TOO LOW', v_msg);

    registrar_pkg.enroll_student(1049, 104, v_msg);
    show('P4', 'enroll_student(1049, 104, ...)', 'Rejected: STUDENT NOT ACTIVE', v_msg);

    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    show('P5', 'enroll_student(1020, ''ENG101'', ...)', 'Rejected: COURSE FULL', v_msg);

    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    show('P6', 'enroll_student(1030, ''XX999'', ...)', 'Rejected: COURSE NOT FOUND', v_msg);

    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    v_actual := CASE WHEN v_seats_id = 14 AND v_seats_code = 14
                     THEN 'Both return 14'
                     ELSE 'By ID: ' || v_seats_id || ', by code: ' || v_seats_code
                END;
    show('P7', 'seats_left(103) and seats_left(''CS202'')', 'Both return 14', v_actual);

    registrar_pkg.record_score(v_enr_p1, 87.3, v_msg);
    show('P8', 'record_score(<P1 enrollment ' || v_enr_p1 || '>, 87.3, ...)',
         'Score saved: 87.5 (B)', v_msg);

    SELECT score INTO v_score_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    SELECT score INTO v_score_after  FROM enrollments WHERE enrollment_id = 5;
    v_actual := CASE WHEN v_score_before = v_score_after
                     THEN v_msg || ' (score unchanged: ' || v_score_after || ')'
                     ELSE 'SCORE CHANGED from ' || v_score_before || ' to ' || v_score_after
                END;
    show('P9', 'record_score(5, 105, ...)', 'Rejected', v_actual);

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    v_actual := TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00');
    show('P10', 'recalculate_gpa(1010, ...)', '2.80 -> 3.05', v_actual);

    v_actual := reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                || ' and '
                || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010));
    show('P11', 'report_pkg.tuition_for_student(1001) and (1010)',
         'RWF 2,100,000 and RWF 1,500,000', v_actual);

    DBMS_OUTPUT.PUT_LINE('P12 | print_session_summary');
    DBMS_OUTPUT.PUT_LINE('      Expected: Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1');
    registrar_pkg.print_session_summary;
END;
/

ROLLBACK;

SELECT 'AFTER' AS stage,
       (SELECT COUNT(*)  FROM enrollments)                       AS enrollments,
       (SELECT COUNT(*)  FROM registrar_log)                     AS log_rows,
       (SELECT status    FROM students WHERE student_id = 1049)  AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)  AS max_course_115,
       (SELECT gpa       FROM students WHERE student_id = 1010)  AS gpa_1010
FROM dual;

BEGIN
    DBMS_OUTPUT.PUT_LINE('README Q3 | print_session_summary after ROLLBACK, before reset_session');
    registrar_pkg.print_session_summary;
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('P13 | reset_session, then print_session_summary (expected: all counters 0)');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- P14: remove the comment marks, run only this block, then put them back
-- DECLARE
--     v_result VARCHAR2(30);
-- BEGIN
--     v_result := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /
