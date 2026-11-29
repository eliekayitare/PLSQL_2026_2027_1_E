-- ===========================================
-- ASSIGNMENT 5 - PHASE 5
-- INTEGRATION TEST
-- Name : Nelia Pius Okumu
-- ID     : 28215
-- ===========================================

SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE('===== PHASE 5 INTEGRATION TEST =====');
END;
/

--Testing
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

--P1 — Enroll student 1010 in course 103
SET SERVEROUTPUT ON;
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);
END;
/

--P2 — Duplicate enrollment
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1001,
        p_course_code => 'CS101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);
END;
/

--P3 — GPA too low
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1016,
        p_course_code => 'CS501',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);
END;
/

--P4 — Student not active
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 104,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);
END;
/

--P5 — Course full
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1020,
        p_course_code => 'ENG101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);
END;
/

--P6 — Course not found
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1030,
        p_course_code => 'XX999',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);
END;
/

--P7 — Test overloaded seats_left
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'P7 seats_left(103): ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'P7 seats_left(CS202): ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/

--P8 — Record the score for P1
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 76,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);
END;
/

--P9 — Invalid score
DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 5,
        p_score         => 105,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);
END;
/

--P10 — Recalculate GPA for student 1010
DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10 Old GPA: ' || v_old_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10 New GPA: ' || v_new_gpa
    );
END;
/

--P11 — Tuition test
SELECT
    1001 AS student_id,
    report_pkg.tuition_for_student(1001) AS tuition
FROM dual
UNION ALL
SELECT
    1010 AS student_id,
    report_pkg.tuition_for_student(1010) AS tuition
FROM dual;

--P12 — Print session summary
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== P12 SESSION SUMMARY =====');

    registrar_pkg.print_session_summary;
END;
/

--P13 — Reset the session
BEGIN
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('===== P13 AFTER RESET =====');

    registrar_pkg.print_session_summary;
END;
/

--P14 — Try to call can_enroll from outside
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        registrar_pkg.can_enroll(1010, 103)
    );
END;
/

--P15 — Final rollback test
ROLLBACK;

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS test_log_count
FROM registrar_log
WHERE student_id IN (1010, 1001, 1016, 1049, 1020, 1030);

BEGIN
    DBMS_OUTPUT.PUT_LINE('===== P15 SESSION SUMMARY AFTER ROLLBACK =====');

    registrar_pkg.print_session_summary;
END;
/