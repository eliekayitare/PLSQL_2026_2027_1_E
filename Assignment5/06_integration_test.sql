
-- =========================================================
-- INTEGRATION TEST : Registrar Module 2.0
-- Purpose          : Test registrar package integration,
--                    session counters and transaction rollback.
-- Author           : Umuhoza Chanisse | ID: 27769
-- =========================================================

SET SERVEROUTPUT ON;


DECLARE
    v_message          VARCHAR2(400);

    v_student_p1       students.student_id%TYPE;
    v_student_p3       students.student_id%TYPE;
    v_student_p4       students.student_id%TYPE;
    v_student_p5       students.student_id%TYPE;

    v_duplicate_student students.student_id%TYPE;
    v_duplicate_course  courses.course_id%TYPE;

    v_enrollment_id    enrollments.enrollment_id%TYPE;
    v_invalid_test_id  enrollments.enrollment_id%TYPE;

    v_old_gpa          NUMBER;
    v_new_gpa          NUMBER;

    v_seats_id         NUMBER;
    v_seats_code       NUMBER;

    v_tuition_student1 NUMBER;
    v_tuition_student2 NUMBER;

    v_active_count     NUMBER;
    v_original_max     NUMBER;

    v_original_enrollments NUMBER;
    v_after_enrollments    NUMBER;

    v_original_logs    NUMBER;
    v_after_logs       NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRAR INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('========================================');


    -- =====================================================
    -- SAVE ORIGINAL DATABASE COUNTS
    -- =====================================================

    SELECT COUNT(*)
    INTO v_original_enrollments
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_original_logs
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Original enrollment count: ' ||
        v_original_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Original registrar log count: ' ||
        v_original_logs
    );


    -- =====================================================
    -- FIND SUITABLE STUDENTS USING SQL
    -- =====================================================

    -- P1: Active student with GPA >= 3.0,
    --     not already enrolled in course 103.

    SELECT student_id
    INTO v_student_p1
    FROM (
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND s.gpa >= 3.0
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 103
          )
        ORDER BY s.student_id
    )
    WHERE ROWNUM = 1;


    -- P3: Student with GPA below 3.0,
    --     not already enrolled in course 110.

    SELECT student_id
    INTO v_student_p3
    FROM (
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND s.gpa < 3.0
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 110
          )
        ORDER BY s.student_id
    )
    WHERE ROWNUM = 1;


    -- P5: Active student not already enrolled in course 115.

    SELECT student_id
    INTO v_student_p5
    FROM (
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 115
          )
        ORDER BY s.student_id
    )
    WHERE ROWNUM = 1;


    -- P2: Find an existing active enrollment for duplicate test.

    SELECT student_id, course_id
    INTO v_duplicate_student, v_duplicate_course
    FROM (
        SELECT student_id, course_id
        FROM enrollments
        WHERE status = 'Active'
        ORDER BY enrollment_id
    )
    WHERE ROWNUM = 1;


    -- P9: Find an existing enrollment ID for invalid score test.

    SELECT MIN(enrollment_id)
    INTO v_invalid_test_id
    FROM enrollments;


    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('SELECTED TEST RECORDS');
    DBMS_OUTPUT.PUT_LINE(
        'P1 student: ' || v_student_p1
    );
    DBMS_OUTPUT.PUT_LINE(
        'P3 student: ' || v_student_p3
    );
    DBMS_OUTPUT.PUT_LINE(
        'P5 student: ' || v_student_p5
    );
    DBMS_OUTPUT.PUT_LINE(
        'P2 duplicate student: ' || v_duplicate_student
    );
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');


    -- =====================================================
    -- PREPARE TEST CONDITIONS
    -- =====================================================

    -- P4: Suspend student 1049.
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    -- P5: Set course 115 capacity to its current
    -- active enrollment count, making it full.

    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = 115
      AND status = 'Active';

    SELECT max_students
    INTO v_original_max
    FROM courses
    WHERE course_id = 115;

    IF v_active_count > 0 THEN
        UPDATE courses
        SET max_students = v_active_count
        WHERE course_id = 115;
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'WARNING: Course 115 has no active enrollments.'
        );
    END IF;


    -- =====================================================
    -- P1: SUCCESSFUL ENROLLMENT
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P1: SUCCESSFUL ENROLLMENT');

    registrar_pkg.enroll_student(
        v_student_p1,
        103,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- Find the enrollment ID created by P1.

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = v_student_p1
      AND course_id = 103
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Created enrollment ID: ' || v_enrollment_id
    );


    -- =====================================================
    -- P2: DUPLICATE ENROLLMENT
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P2: DUPLICATE ENROLLMENT');

    registrar_pkg.enroll_student(
        v_duplicate_student,
        v_duplicate_course,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- =====================================================
    -- P3: GPA TOO LOW
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P3: GPA TOO LOW');

    registrar_pkg.enroll_student(
        v_student_p3,
        110,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- =====================================================
    -- P4: STUDENT NOT ACTIVE
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P4: STUDENT NOT ACTIVE');

    registrar_pkg.enroll_student(
        1049,
        104,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- =====================================================
    -- P5: COURSE FULL
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P5: COURSE FULL');

    IF v_active_count > 0 THEN

        registrar_pkg.enroll_student(
            v_student_p5,
            115,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(v_message);

    END IF;


    -- =====================================================
    -- P6: COURSE NOT FOUND
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P6: COURSE NOT FOUND');

    registrar_pkg.enroll_student(
        v_student_p1,
        'XX999',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- =====================================================
    -- P7: TEST seats_left OVERLOADS
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P7: SEATS LEFT');

    SELECT
        reg_util_pkg.seats_left(103),
        reg_util_pkg.seats_left('CS202')
    INTO
        v_seats_id,
        v_seats_code
    FROM dual;

    DBMS_OUTPUT.PUT_LINE(
        'Seats by course ID: ' || v_seats_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats by course code: ' || v_seats_code
    );


    -- =====================================================
    -- P8: RECORD VALID SCORE
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P8: RECORD VALID SCORE');

    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- =====================================================
    -- P9: REJECT INVALID SCORE
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P9: REJECT INVALID SCORE');

    registrar_pkg.record_score(
        v_invalid_test_id,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- =====================================================
    -- P10: RECALCULATE GPA
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P10: RECALCULATE GPA');

    registrar_pkg.recalculate_gpa(
        v_student_p1,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || v_old_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || v_new_gpa
    );


    -- =====================================================
    -- P11: TUITION CALCULATIONS
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P11: TUITION CALCULATIONS');

    SELECT
        report_pkg.tuition_for_student(v_student_p1),
        report_pkg.tuition_for_student(1019)
    INTO
        v_tuition_student1,
        v_tuition_student2
    FROM dual;

    DBMS_OUTPUT.PUT_LINE(
        'Student ' || v_student_p1 || ': ' ||
        reg_util_pkg.format_rwf(v_tuition_student1)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1019: ' ||
        reg_util_pkg.format_rwf(v_tuition_student2)
    );


    -- =====================================================
    -- COURSE REPORT
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('COURSE REPORT');

    report_pkg.course_report('Computer Science');


    -- =====================================================
    -- P12: SESSION SUMMARY
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P12: SESSION SUMMARY');

    registrar_pkg.print_session_summary;


    -- =====================================================
    -- SHOW LOG ACTION COUNTS
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('REGISTRAR LOG ACTIONS');

    FOR r IN (
        SELECT action, COUNT(*) AS total
        FROM registrar_log
        GROUP BY action
        ORDER BY action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.action || ': ' || r.total
        );
    END LOOP;


    -- =====================================================
    -- VERIFY PACKAGE STATUS
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('PACKAGE STATUS');

    FOR r IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_name IN (
            'REG_CONSTANTS_PKG',
            'REG_UTIL_PKG',
            'REGISTRAR_PKG',
            'REPORT_PKG'
        )
        AND object_type IN ('PACKAGE', 'PACKAGE BODY')
        ORDER BY object_name, object_type
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.object_name || ' | ' ||
            r.object_type || ' | ' ||
            r.status
        );
    END LOOP;


    -- =====================================================
    -- ROLLBACK ALL TEST DATABASE CHANGES
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('ROLLING BACK TEST TRANSACTION');
    DBMS_OUTPUT.PUT_LINE('========================================');

    ROLLBACK;


    -- =====================================================
    -- P15: VERIFY ORIGINAL DATABASE COUNTS
    -- =====================================================

    SELECT COUNT(*)
    INTO v_after_enrollments
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_after_logs
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments before test: ' ||
        v_original_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments after rollback: ' ||
        v_after_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Registrar logs before test: ' ||
        v_original_logs
    );

    DBMS_OUTPUT.PUT_LINE(
        'Registrar logs after rollback: ' ||
        v_after_logs
    );


    -- Confirm student 1049 status is restored.

    FOR r IN (
        SELECT status
        FROM students
        WHERE student_id = 1049)
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Student 1049 status after rollback: ' ||
            r.status
        );
    END LOOP;

    -- Confirm course 115 capacity is restored.

    FOR r IN (
        SELECT max_students
        FROM courses
        WHERE course_id = 115
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Course 115 capacity after rollback: ' ||
            r.max_students
        );
    END LOOP;
    -- =====================================================
    -- README QUESTION 3
    -- SESSION SUMMARY AFTER ROLLBACK
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE(
        'SESSION SUMMARY AFTER ROLLBACK'
    );

    registrar_pkg.print_session_summary;

    -- =====================================================
    -- P13: RESET SESSION COUNTERS
    -- =====================================================

    DBMS_OUTPUT.PUT_LINE('P13: RESET SESSION');

    registrar_pkg.reset_session;

    registrar_pkg.print_session_summary;

END;
/
