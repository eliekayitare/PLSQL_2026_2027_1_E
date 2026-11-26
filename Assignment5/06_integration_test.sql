SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 5.1 | Integration test, block 1: P1 to P12 and P15 in ONE transaction, ending with ROLLBACK
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
v_msg VARCHAR2(200);
v_eid enrollments.enrollment_id%TYPE;
v_old NUMBER;
v_new NUMBER;
v_start DATE := SYSDATE;
v_enroll_before NUMBER;
v_enroll_after  NUMBER;
v_log_after  NUMBER;
BEGIN
SELECT COUNT(*) INTO v_enroll_before FROM enrollments;
DBMS_OUTPUT.PUT_LINE('Enrollments before the test: ' || v_enroll_before);

-- start from zero counters so P12 is repeatable
registrar_pkg.reset_session;

-- test conditions
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id = 115;

-- enrollment requests (by ID and by course code)
registrar_pkg.enroll_student(1010, 103,     v_msg);  DBMS_OUTPUT.PUT_LINE('P1 : ' || v_msg);
registrar_pkg.enroll_student(1001, 'CS101', v_msg);  DBMS_OUTPUT.PUT_LINE('P2 : ' || v_msg);
registrar_pkg.enroll_student(1016, 'CS501', v_msg);  DBMS_OUTPUT.PUT_LINE('P3 : ' || v_msg);
registrar_pkg.enroll_student(1049, 104,     v_msg);  DBMS_OUTPUT.PUT_LINE('P4 : ' || v_msg);
registrar_pkg.enroll_student(1020, 'ENG101', v_msg); DBMS_OUTPUT.PUT_LINE('P5 : ' || v_msg);
registrar_pkg.enroll_student(1030, 'XX999', v_msg);  DBMS_OUTPUT.PUT_LINE('P6 : ' || v_msg);

 -- P7: both versions of seats_left must return the same number for course 103 (CS202)
DBMS_OUTPUT.PUT_LINE('P7 : seats_left(103) = ' || reg_util_pkg.seats_left(103)
|| ' | seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

-- P8: score for the enrollment created in P1 (ID found with SQL)
SELECT MAX(enrollment_id) INTO v_eid FROM enrollments WHERE student_id = 1010 AND course_id = 103;
registrar_pkg.record_score(v_eid, 87.3, v_msg);  DBMS_OUTPUT.PUT_LINE('P8 : ' || v_msg);

-- P9: rejected score, and proof that the stored score did not change
registrar_pkg.record_score(5, 105, v_msg);       DBMS_OUTPUT.PUT_LINE('P9 : ' || v_msg);
SELECT score INTO v_old FROM enrollments WHERE enrollment_id = 5;
DBMS_OUTPUT.PUT_LINE('P9 : score of enrollment 5 is still ' || NVL(TO_CHAR(v_old), 'NULL'));

-- P10: GPA
    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

-- P11: tuition
DBMS_OUTPUT.PUT_LINE('P11: ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
|| ' and ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

-- P12: session summary
DBMS_OUTPUT.PUT_LINE('P12:');
registrar_pkg.print_session_summary;

-- undo everything; the caller decides (R9)
ROLLBACK;

-- P15: verification with SQL
SELECT COUNT(*) INTO v_enroll_after FROM enrollments;
SELECT COUNT(*) INTO v_log_after    FROM registrar_log WHERE logged_at >= v_start;
DBMS_OUTPUT.PUT_LINE('P15: enrollments after ROLLBACK: ' || v_enroll_after
|| ' (before: ' || v_enroll_before || ')');
DBMS_OUTPUT.PUT_LINE('P15: log rows from this test after ROLLBACK: ' || v_log_after);
END;
/

-- ===========================================
-- README question 3: summary AFTER the ROLLBACK and BEFORE reset_session (same session)
-- ===========================================
BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- ===========================================
-- P13: reset_session, then print_session_summary (all counters 0)
-- ===========================================
BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

