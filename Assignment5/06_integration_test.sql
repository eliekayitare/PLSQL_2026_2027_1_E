SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        1010,
        103,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        1001,
        'CS101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        1016,
        'CS501',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P3 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        1049,
        104,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        1020,
        'ENG101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P5 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        1030,
        'XX999',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Seats left by course ID (103): ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats left by course code (CS202): ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(
        84,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(
        5,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P9 Result: ' || v_message);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || TO_CHAR(v_old_gpa, '0.00'));
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || TO_CHAR(v_new_gpa, '0.00'));
END;
/
SELECT student_id,
       report_pkg.tuition_for_student(student_id) AS tuition_rwf
FROM students
WHERE student_id IN (1001, 1010)
ORDER BY student_id;

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('After reset:');

    registrar_pkg.print_session_summary;
END;
/

BEGIN
    registrar_pkg.can_enroll(1010, 103);
END;
/
ROLLBACK;

select count(*) As Total_Enrollments from enrollments