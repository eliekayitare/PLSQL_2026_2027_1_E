
-- INSY 8311
-- ASSIGNMENT 4
-- PHASE 4: REGISTRATION DAY TESTING
-- Author: ISHIMWE Vanessa
-- Student ID: 27968

SET SERVEROUTPUT ON;

-- STEP 1: PREPARE TEST CONDITIONS

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions prepared.');

-- STEP 2: TEST SEVEN ENROLLMENT REQUESTS

DECLARE
    TYPE t_student_ids IS TABLE OF NUMBER;
    TYPE t_course_ids IS TABLE OF NUMBER;

    v_students t_student_ids := t_student_ids(
        1010, 1001, 1016, 1049, 1020, 9999, 1030
    );

    v_courses t_course_ids := t_course_ids(
        103, 101, 110, 104, 115, 101, 999
    );

    v_message VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 2: ENROLLMENT TESTS');

    FOR i IN 1..v_students.COUNT LOOP

        pr_enroll_student(
            v_students(i),
            v_courses(i),
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || v_students(i) ||
            ': ' || v_message
        );

    END LOOP;
END;
/

-- STEP 3: TEST SCORE RECORDING

DECLARE
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_message VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 3: SCORE TESTS');

    -- Score for the newly enrolled student 1010 in course 103.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    pr_record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Record score for enrollment 3.
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Invalid score.
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Enrollment that does not exist.
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

END;
/

-- STEP 4: TEST GPA RECALCULATION

DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 4: GPA RECALCULATION');

    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' ||
        v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' ||
        v_old_gpa || ' -> ' || v_new_gpa
    );
END;
/

-- STEP 5: GENERATE COMPUTER SCIENCE REPORT

BEGIN
    DBMS_OUTPUT.PUT_LINE('STEP 5: COMPUTER SCIENCE REPORT');

    pr_course_report('Computer Science');
END;
/

-- STEP 6: VERIFY REGISTRAR LOGS

PROMPT STEP 6: REGISTRAR LOG COUNTS

SELECT action, COUNT(*) AS total_actions
FROM registrar_log
GROUP BY action
ORDER BY action;

-- STEP 7: VERIFY ALL REQUIRED OBJECTS

PROMPT STEP 7: OBJECT VALIDATION

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_type, object_name;

-- STEP 8: ROLLBACK ALL TEST CHANGES

ROLLBACK;

PROMPT STEP 8: ROLLBACK COMPLETED.

-- STEP 9: VERIFY ORIGINAL DATABASE STATE

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_logs
FROM registrar_log;

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;

PROMPT PHASE 4 COMPLETED.
