-- ============================================
-- Assignment 5 - Phase 5: Integration test
-- Author : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
SET SERVEROUTPUT ON

-- State BEFORE the tests (compare with the proof after ROLLBACK)
SELECT (SELECT COUNT(*) FROM enrollments)  AS enrollments_before,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows_before
FROM   dual;

-- Test conditions
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

-- Start the session counters from zero
EXEC registrar_pkg.reset_session






DECLARE
  v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1010, 103,     v_msg); DBMS_OUTPUT.PUT_LINE('P1 | ' || v_msg);
  registrar_pkg.enroll_student(1001, 'CS101', v_msg); DBMS_OUTPUT.PUT_LINE('P2 | ' || v_msg);
  registrar_pkg.enroll_student(1016, 'CS501', v_msg); DBMS_OUTPUT.PUT_LINE('P3 | ' || v_msg);
  registrar_pkg.enroll_student(1049, 104,     v_msg); DBMS_OUTPUT.PUT_LINE('P4 | ' || v_msg);
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg); DBMS_OUTPUT.PUT_LINE('P5 | ' || v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg); DBMS_OUTPUT.PUT_LINE('P6 | ' || v_msg);
END;
/




DECLARE
  v_msg    VARCHAR2(400);
  v_enr_id enrollments.enrollment_id%TYPE;
  v_before enrollments.score%TYPE;
  v_after  enrollments.score%TYPE;
  v_old    NUMBER;
  v_new    NUMBER;
BEGIN
  -- P7: both versions of seats_left
  DBMS_OUTPUT.PUT_LINE('P7  | seats_left(103) = ' || reg_util_pkg.seats_left(103) ||
                       ' ; seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

  -- P8: score of the enrollment created in P1 (id found with SQL)
  SELECT enrollment_id INTO v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;
  registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8  | ' || v_msg);

  -- P9: invalid score, the stored score must not change
  SELECT score INTO v_before FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  SELECT score INTO v_after  FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('P9  | ' || v_msg ||
                       ' | before=' || NVL(TO_CHAR(v_before), 'NULL') ||
                       ' after='    || NVL(TO_CHAR(v_after),  'NULL'));

  -- P10: GPA recalculation
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('P10 | ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  -- P11: tuition
  DBMS_OUTPUT.PUT_LINE('P11 | ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) || ' and ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));
END;
/





BEGIN
  registrar_pkg.print_session_summary;
END;
/






-- BEGIN
-- DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /






ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments)                                   AS enrollments_after,
       (SELECT COUNT(*) FROM registrar_log)                                  AS log_rows_after,
       (SELECT COUNT(*) FROM enrollments WHERE student_id = 1010 AND course_id = 103) AS p1_row_exists,
       (SELECT status FROM students WHERE student_id = 1049)                 AS status_1049,
       (SELECT max_students FROM courses WHERE course_id = 115)              AS max_students_115,
       (SELECT gpa FROM students WHERE student_id = 1010)                    AS gpa_1010
FROM   dual;









BEGIN
  registrar_pkg.print_session_summary;
END;
/








BEGIN
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;
END;
/