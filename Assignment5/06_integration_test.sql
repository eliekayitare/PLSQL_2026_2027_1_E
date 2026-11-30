SET SERVEROUTPUT ON

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

DECLARE
    v_message VARCHAR2(4000);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_enrollment_id NUMBER;
    v_score_before NUMBER;
    v_score_after NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('P1');
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE('P1 Enrollment ID: ' || v_enrollment_id);

    DBMS_OUTPUT.PUT_LINE('P2');
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    DBMS_OUTPUT.PUT_LINE('P3');
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    DBMS_OUTPUT.PUT_LINE('P4');
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    DBMS_OUTPUT.PUT_LINE('P5');
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    DBMS_OUTPUT.PUT_LINE('P6');
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    DBMS_OUTPUT.PUT_LINE('P7');
    DBMS_OUTPUT.PUT_LINE('Seats by course ID: ' || reg_util_pkg.seats_left(103));
    DBMS_OUTPUT.PUT_LINE('Seats by course code: ' || reg_util_pkg.seats_left('CS202'));

    DBMS_OUTPUT.PUT_LINE('P8');
    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    DBMS_OUTPUT.PUT_LINE('P9');
    SELECT score
    INTO v_score_before
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT score
    INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE(
        'Score before: ' || NVL(TO_CHAR(v_score_before), 'NULL') ||
        ' | Score after: ' || NVL(TO_CHAR(v_score_after), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE('P10');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        NVL(TO_CHAR(v_old_gpa), 'NULL') || ' -> ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE('P11');
    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
    );
    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010))
    );

    DBMS_OUTPUT.PUT_LINE('P12');
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('P13');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('P14');
    DBMS_OUTPUT.PUT_LINE('Run the private routine test separately in a worksheet:');
    DBMS_OUTPUT.PUT_LINE('BEGIN registrar_pkg.can_enroll(1010, 103); END;');
END;
/

ROLLBACK;

SELECT COUNT(*) AS ENROLLMENT_COUNT
FROM enrollments;

SELECT COUNT(*) AS TEST_LOG_COUNT
FROM registrar_log
WHERE logged_at >= TRUNC(SYSDATE)
  AND details LIKE '%Rejected:%'
   OR logged_at >= TRUNC(SYSDATE)
  AND details LIKE 'Enrolled:%'
   OR logged_at >= TRUNC(SYSDATE)
  AND details LIKE 'Score %'
   OR logged_at >= TRUNC(SYSDATE)
  AND details LIKE 'GPA changed%';

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;
