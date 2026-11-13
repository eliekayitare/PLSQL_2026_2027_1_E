SET SERVEROUTPUT ON

DECLARE
    v_message VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    FOR r IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 1001, 101 FROM dual
        UNION ALL
        SELECT 1016, 110 FROM dual
        UNION ALL
        SELECT 1049, 104 FROM dual
        UNION ALL
        SELECT 1020, 115 FROM dual
        UNION ALL
        SELECT 9999, 101 FROM dual
        UNION ALL
        SELECT 1030, 999 FROM dual
    )
    LOOP
        pr_enroll_student(
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(v_message);
    END LOOP;

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
    AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE('New enrollment ID: ' || v_enrollment_id);

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 1: ' || v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 2: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 3: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 4: ' || v_message);

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_course_report('Computer Science');
END;
/

SELECT action, COUNT(*) AS total
FROM registrar_log
GROUP BY action
ORDER BY action;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

ROLLBACK;

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS test_log_count
FROM registrar_log;