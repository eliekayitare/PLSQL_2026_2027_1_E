--Assignment 5
-- =====================================================
-- PHASE 5.1: INTEGRATION TEST
--Author:[kayitesi costah] | ID:[20251SEN112]
-- =====================================================

SET SERVEROUTPUT ON;
SET AUTOCOMMIT OFF;
SAVEPOINT integration_start;

-- Prepare test conditions
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== INTEGRATION TEST =====');

    -- P1: Successful enrollment
    registrar_pkg.enroll_student(
        1010, 103, v_message
    );
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);

    -- P2: Already enrolled
    registrar_pkg.enroll_student(
        1001, 'CS101', v_message
    );
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);

    -- P3: GPA too low
    registrar_pkg.enroll_student(
        1016, 'CS501', v_message
    );
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);

    -- P4: Student not active
    registrar_pkg.enroll_student(
        1049, 104, v_message
    );
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);

    -- P5: Course full
    registrar_pkg.enroll_student(
        1020, 'ENG101', v_message
    );
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);

    -- P6: Course not found
    registrar_pkg.enroll_student(
        1030, 'XX999', v_message
    );
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);

END;
/
-- P7
  v_a := reg_util_pkg.seats_left(103);
  v_b := reg_util_pkg.seats_left('CS202');
  chk('P7', v_a = 14 AND v_b = 14, 'seats_left(103)=' || v_a || ', seats_left(CS202)=' || v_b);
  -- P8
  registrar_pkg.record_score(v_p1_enr, 87.3, v_msg);
  chk('P8', v_msg = 'Score saved: 87.5 (B)', v_msg);
  -- P9
  SELECT NVL(score, -1) INTO v_before FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  SELECT NVL(score, -1) INTO v_after FROM enrollments WHERE enrollment_id = 5;
  chk('P9', v_msg LIKE 'Rejected%' AND v_before = v_after,
      v_msg || ' | score before=' || CASE WHEN v_before = -1 THEN 'none' ELSE TO_CHAR(v_before) END
            || ' after=' || CASE WHEN v_after = -1 THEN 'none' ELSE TO_CHAR(v_after) END);
  -- P10
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  chk('P10', TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00') = '2.80 -> 3.05',
      TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
  -- P11
  v_a := report_pkg.tuition_for_student(1001);
  v_b := report_pkg.tuition_for_student(1010);
  chk('P11', v_a = 2100000 AND v_b = 1500000,
      reg_util_pkg.format_rwf(v_a) || ' and ' || reg_util_pkg.format_rwf(v_b));
  -- P12
  DBMS_OUTPUT.PUT_LINE('P12 expected: Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1');
  registrar_pkg.print_session_summary;
  ROLLBACK;
  -- P13
  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('--- P13: summary after reset_session (expected all 0) ---');
  registrar_pkg.print_session_summary;
END;
/

-- P15: Rollback all test changes
ROLLBACK TO integration_start;

-- Verify enrollment count
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

-- Verify registrar log
SELECT COUNT(*) AS total_log_rows
FROM registrar_log;

-- End
ROLLBACK;

