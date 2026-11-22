
SET SERVEROUTPUT ON;


SAVEPOINT phase5_start;

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;


DELETE FROM enrollments
WHERE student_id = 1010
  AND course_id = 103;


DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Seats by ID: ' || reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats by code: ' || reg_util_pkg.seats_left('CS202')
    );
END;
/


DECLARE
    v_enrollment_id NUMBER;
    v_message VARCHAR2(4000);
BEGIN
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


DECLARE
    v_message VARCHAR2(4000);
    v_old_score NUMBER;
    v_new_score NUMBER;
BEGIN
    SELECT score
    INTO v_old_score
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT score
    INTO v_new_score
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('New score: ' || NVL(TO_CHAR(v_new_score), 'NULL'));
END;
/


DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/


SELECT 1001 AS student_id,
       report_pkg.tuition_for_student(1001) AS tuition_rwf
FROM dual;

SELECT 1010 AS student_id,
       report_pkg.tuition_for_student(1010) AS tuition_rwf
FROM dual;


BEGIN
    registrar_pkg.print_session_summary;
END;
/

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/



-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(
--         registrar_pkg.can_enroll(1010, 103)
--     );
-- END;
-- /


ROLLBACK TO phase5_start;


SELECT COUNT(*) AS enrollment_count
FROM enrollments;


SELECT student_id, status
FROM students
WHERE student_id = 1049;


SELECT course_id, max_students
FROM courses
WHERE course_id = 115;

PROMPT VERIFY NO TEST LOG ROWS REMAIN

SELECT COUNT(*) AS test_log_rows
FROM registrar_log
WHERE logged_at >= SYSDATE - 1
  AND (
      student_id IN (1010, 1001, 1016, 1049, 1020, 1030)
  );

