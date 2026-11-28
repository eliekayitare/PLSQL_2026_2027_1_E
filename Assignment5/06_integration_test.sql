-- ===========================================
-- SCRIPT  : 06_integration_test.sql (Phase 5.1 Integration Test P1–P15)
-- Purpose : Single-transaction end-to-end verification of registrar_pkg,
--           reg_util_pkg, and report_pkg followed by ROLLBACK & proof
-- Author  : Isano Manyovu Prince Julien | ID: 29762
-- ===========================================
SET SERVEROUTPUT ON;

-- -------------------------------------------
-- Setup Test Conditions (Single Transaction)
-- -------------------------------------------
UPDATE students
   SET status = 'Suspended'
 WHERE student_id = 1049;

UPDATE courses
   SET max_students = 3
 WHERE course_id = 115;

DECLARE
    v_p1_enrollment_id enrollments.enrollment_id%TYPE;
    v_seats_id         NUMBER;
    v_seats_code       NUMBER;
    v_tuition_1001     NUMBER;
    v_tuition_1010     NUMBER;
BEGIN
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('--- P1: enroll_student(1010, 103) ---');
    registrar_pkg.enroll_student(1010, 103);

    SELECT enrollment_id
      INTO v_p1_enrollment_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103;
    DBMS_OUTPUT.PUT_LINE('P1 Created Enrollment ID: ' || v_p1_enrollment_id);

    DBMS_OUTPUT.PUT_LINE('--- P2: enroll_student(1001, ''CS101'') ---');
    registrar_pkg.enroll_student(1001, 'CS101');

    DBMS_OUTPUT.PUT_LINE('--- P3: enroll_student(1016, ''CS501'') ---');
    registrar_pkg.enroll_student(1016, 'CS501');

    DBMS_OUTPUT.PUT_LINE('--- P4: enroll_student(1049, 104) ---');
    registrar_pkg.enroll_student(1049, 104);

    DBMS_OUTPUT.PUT_LINE('--- P5: enroll_student(1020, ''ENG101'') ---');
    registrar_pkg.enroll_student(1020, 'ENG101');

    DBMS_OUTPUT.PUT_LINE('--- P6: enroll_student(1030, ''XX999'') ---');
    registrar_pkg.enroll_student(1030, 'XX999');

    DBMS_OUTPUT.PUT_LINE('--- P7: reg_util_pkg.seats_left(103) and seats_left(''CS202'') ---');
    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('seats_left(103) = ' || NVL(TO_CHAR(v_seats_id), 'NULL') ||
                         ' | seats_left(''CS202'') = ' || NVL(TO_CHAR(v_seats_code), 'NULL'));

    DBMS_OUTPUT.PUT_LINE('--- P8: record_score(P1 enrollment, 87.3) ---');
    registrar_pkg.record_score(v_p1_enrollment_id, 87.3);

    DBMS_OUTPUT.PUT_LINE('--- P9: record_score(5, 105) ---');
    registrar_pkg.record_score(5, 105);

    DBMS_OUTPUT.PUT_LINE('--- P10: recalculate_gpa(1010) ---');
    registrar_pkg.recalculate_gpa(1010);

    DBMS_OUTPUT.PUT_LINE('--- P11: report_pkg.tuition_for_student(1001) and (1010) ---');
    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('Tuition 1001: ' || reg_util_pkg.format_rwf(v_tuition_1001) ||
                         ' | Tuition 1010: ' || reg_util_pkg.format_rwf(v_tuition_1010));

    DBMS_OUTPUT.PUT_LINE('--- P12: print_session_summary ---');
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('--- P13: reset_session, then print_session_summary ---');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- -------------------------------------------
-- P14: Private function encapsulation check (expect PLS-00302)
-- Uncomment to capture PLS-00302 screenshot, then comment back out.
-- -------------------------------------------
/*
DECLARE
    v_allowed BOOLEAN;
BEGIN
    v_allowed := registrar_pkg.can_enroll(1010, 103);
END;
/
*/

-- -------------------------------------------
-- P15: ROLLBACK and SQL Verification
-- -------------------------------------------
ROLLBACK;

SELECT COUNT(*) AS enrollment_count
  FROM enrollments;

SELECT COUNT(*) AS registrar_log_count
  FROM registrar_log;
  
  
 