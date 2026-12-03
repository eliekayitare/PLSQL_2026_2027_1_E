--HIRWA Joshua | ID: 28324






SET SERVEROUTPUT ON

DECLARE
    v_g5_enrollment_id enrollments.enrollment_id%TYPE;
BEGIN
    -- G1: Recalculate all grades and run the Phase 0 mismatch check.
    DECLARE
        v_updated    PLS_INTEGER;
        v_mismatches PLS_INTEGER;
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_updated := SQL%ROWCOUNT;

        WITH expected_grades AS (
            SELECT grade,
                   CASE
                       WHEN ROUND(score * 2) / 2 >= 90 THEN 'A'
                       WHEN ROUND(score * 2) / 2 >= 80 THEN 'B'
                       WHEN ROUND(score * 2) / 2 >= 70 THEN 'C'
                       WHEN ROUND(score * 2) / 2 >= 60 THEN 'D'
                       ELSE 'F'
                   END AS correct_grade
            FROM enrollments
            WHERE score IS NOT NULL
        )
        SELECT COUNT(*)
        INTO v_mismatches
        FROM expected_grades
        WHERE grade IS NULL OR grade <> correct_grade;

        DBMS_OUTPUT.PUT_LINE('G1 rows updated = ' || v_updated);
        DBMS_OUTPUT.PUT_LINE('G1 grade mismatches = ' || v_mismatches);

        IF v_updated = 71 AND v_mismatches = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1 PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1 FAIL');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;
    -- G2: Insert a student with mixed case and omit the status.
    DECLARE
        v_student_id students.student_id%TYPE;
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
        v_email      students.email%TYPE;
        v_status     students.status%TYPE;
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_student_id
        FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_student_id, '   jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO v_first_name, v_last_name, v_email, v_status
        FROM students
        WHERE student_id = v_student_id;

        DBMS_OUTPUT.PUT_LINE(
            'G2 stored = ' || v_first_name || ' / ' || v_last_name
            || ' / ' || v_email || ' / ' || v_status
        );

        IF v_first_name = 'Jane'
           AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com'
           AND v_status = 'Active'
        THEN
            DBMS_OUTPUT.PUT_LINE('G2 PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2 FAIL');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;

        -- G3: Reject a student email without an @ sign.
    DECLARE
        v_student_id students.student_id%TYPE;
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_student_id
        FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_student_id, 'Jane', 'Doe', 'jane.doe-at-email');

        DBMS_OUTPUT.PUT_LINE('G3 FAIL: Invalid email was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3 FAIL: ' || SQLERRM);
            END IF;
    END;

        -- G4: Reject the invalid status 'Expelled' for student 1001.
    DECLARE
        v_student_id students.student_id%TYPE;
    BEGIN
        SELECT student_id
        INTO v_student_id
        FROM students
        WHERE student_id = 1001;

        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = v_student_id;

        DBMS_OUTPUT.PUT_LINE('G4 FAIL: Invalid status was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4 FAIL: ' || SQLERRM);
            END IF;
    END;

        -- G5: Insert an enrollment without a date or status.
    DECLARE
        v_student_id      students.student_id%TYPE;
        v_course_id       courses.course_id%TYPE;
        v_enrollment_id   enrollments.enrollment_id%TYPE;
        v_enrollment_date enrollments.enrollment_date%TYPE;
        v_status          enrollments.status%TYPE;
    BEGIN
        SELECT student_id INTO v_student_id
        FROM students
        WHERE student_id = 1010;

        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_id = 103;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enrollment_id, v_student_id, v_course_id);

        v_g5_enrollment_id := v_enrollment_id;

        SELECT enrollment_date, status
        INTO v_enrollment_date, v_status
        FROM enrollments
        WHERE enrollment_id = v_enrollment_id;

        DBMS_OUTPUT.PUT_LINE(
            'G5 enrollment ' || v_enrollment_id || ' stored '
            || NVL(TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'), 'NULL')
            || ' / ' || NVL(v_status, 'NULL')
        );

        IF TRUNC(v_enrollment_date) = TRUNC(SYSDATE)
           AND v_status = 'Active'
        THEN
            DBMS_OUTPUT.PUT_LINE('G5 PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: Incorrect date or status');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;

        -- G6: Reject enrollment in a 500-level course when GPA is below 3.0.
    DECLARE
        v_student_id    students.student_id%TYPE;
        v_course_id     courses.course_id%TYPE;
        v_enrollment_id enrollments.enrollment_id%TYPE;
    BEGIN
        SELECT student_id INTO v_student_id
        FROM students
        WHERE student_id = 1016;

        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_id = 110;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enrollment_id, v_student_id, v_course_id);

        DBMS_OUTPUT.PUT_LINE('G6 FAIL: Enrollment was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6 FAIL: ' || SQLERRM);
            END IF;
    END;

        -- G7: Suspending student 1049 should drop one Active enrollment.
    DECLARE
        v_student_id    students.student_id%TYPE;
        v_enrollment_id enrollments.enrollment_id%TYPE;
        v_status        enrollments.status%TYPE;
        v_active_after  PLS_INTEGER;
    BEGIN
        SELECT student_id INTO v_student_id
        FROM students
        WHERE student_id = 1049;

        SELECT enrollment_id INTO v_enrollment_id
        FROM enrollments
        WHERE student_id = v_student_id
          AND status = 'Active';

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = v_student_id;

        SELECT status INTO v_status
        FROM enrollments
        WHERE enrollment_id = v_enrollment_id;

        SELECT COUNT(*) INTO v_active_after
        FROM enrollments
        WHERE student_id = v_student_id
          AND status = 'Active';

        IF v_status = 'Dropped' AND v_active_after = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'G7 PASS: Enrollment ' || v_enrollment_id
                || ' changed from Active to Dropped'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: Enrollment was not dropped as expected');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;

        -- G8: Reject a new enrollment for the student suspended in G7.
    DECLARE
        v_student_id    students.student_id%TYPE;
        v_course_id     courses.course_id%TYPE;
        v_enrollment_id enrollments.enrollment_id%TYPE;
    BEGIN
        SELECT student_id INTO v_student_id
        FROM students
        WHERE student_id = 1049;

        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_id = 105;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enrollment_id, v_student_id, v_course_id);

        DBMS_OUTPUT.PUT_LINE('G8 FAIL: Enrollment was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8 FAIL: ' || SQLERRM);
            END IF;
    END;

        -- G9: Allow a capacity limit equal to the Active enrollment count.
    DECLARE
        v_course_id    courses.course_id%TYPE;
        v_limit        courses.max_students%TYPE;
        v_active_count PLS_INTEGER;
    BEGIN
        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_id = 115;

        UPDATE courses
        SET max_students = 3
        WHERE course_id = v_course_id;

        SELECT max_students INTO v_limit
        FROM courses
        WHERE course_id = v_course_id;

        SELECT COUNT(*) INTO v_active_count
        FROM enrollments
        WHERE course_id = v_course_id
          AND status = 'Active';

        IF v_limit = 3 AND v_active_count = 3 THEN
            DBMS_OUTPUT.PUT_LINE('G9 PASS: 3 Active enrollments for 3 seats');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G9 FAIL: Active enrollments = ' || v_active_count
                || ', seat limit = ' || NVL(TO_CHAR(v_limit), 'NULL')
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;

        -- G10: Reject a fourth Active enrollment in course 115.
    DECLARE
        v_student_id    students.student_id%TYPE;
        v_course_id     courses.course_id%TYPE;
        v_enrollment_id enrollments.enrollment_id%TYPE;
        v_inserted_rows PLS_INTEGER;
        v_active_count  PLS_INTEGER;
        v_error_message VARCHAR2(4000);
    BEGIN
        SELECT student_id INTO v_student_id
        FROM students
        WHERE student_id = 1020;

        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_id = 115;

        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enrollment_id
        FROM enrollments;

        BEGIN
            INSERT INTO enrollments (enrollment_id, student_id, course_id)
            VALUES (v_enrollment_id, v_student_id, v_course_id);

            DBMS_OUTPUT.PUT_LINE('G10 FAIL: Fourth enrollment was accepted');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                    v_error_message := SQLERRM;

                    SELECT COUNT(*) INTO v_inserted_rows
                    FROM enrollments
                    WHERE enrollment_id = v_enrollment_id;

                    SELECT COUNT(*) INTO v_active_count
                    FROM enrollments
                    WHERE course_id = v_course_id
                      AND status = 'Active';

                    IF v_inserted_rows = 0 AND v_active_count = 3 THEN
                        DBMS_OUTPUT.PUT_LINE(
                            'G10 PASS: Insert undone. Active enrollments = 3'
                        );
                        DBMS_OUTPUT.PUT_LINE(v_error_message);
                    ELSE
                        DBMS_OUTPUT.PUT_LINE('G10 FAIL: Unexpected enrollment counts');
                    END IF;
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
                END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G10 FAIL: ' || SQLERRM);
    END;

        -- G11: Reject a limit below the current Active enrollment count.
    DECLARE
        v_course_id courses.course_id%TYPE;
        v_limit     courses.max_students%TYPE;
        v_message   VARCHAR2(4000);
    BEGIN
        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_id = 115;

        BEGIN
            UPDATE courses
            SET max_students = 2
            WHERE course_id = v_course_id;

            DBMS_OUTPUT.PUT_LINE('G11 FAIL: The limit of 2 was accepted');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                    v_message := SQLERRM;

                    SELECT max_students INTO v_limit
                    FROM courses
                    WHERE course_id = v_course_id;

                    IF v_limit = 3 THEN
                        DBMS_OUTPUT.PUT_LINE('G11 PASS: ' || v_message);
                        DBMS_OUTPUT.PUT_LINE('G11 seat limit remains 3');
                    ELSE
                        DBMS_OUTPUT.PUT_LINE('G11 FAIL: Expected the limit to remain 3');
                    END IF;
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
                END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G11 FAIL: ' || SQLERRM);
    END;

        -- G12: Set the G5 enrollment score to 87.3 and check the stored result.
    DECLARE
        v_score enrollments.score%TYPE;
        v_grade enrollments.grade%TYPE;
    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enrollment_id;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12 PASS: Stored score = 87.5, grade = B');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G12 FAIL: Stored score = ' || NVL(TO_CHAR(v_score), 'NULL')
                || ', grade = ' || NVL(v_grade, 'NULL')
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;

    -- G13: Reject a score above 100.
    DECLARE
        v_enrollment_id enrollments.enrollment_id%TYPE;
    BEGIN
        SELECT enrollment_id INTO v_enrollment_id
        FROM enrollments
        WHERE enrollment_id = 5;

        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = v_enrollment_id;

        DBMS_OUTPUT.PUT_LINE('G13 FAIL: Score 105 was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G14: Reject changing the grade without updating the score.
    DECLARE
        v_enrollment_id enrollments.enrollment_id%TYPE;
    BEGIN
        SELECT enrollment_id INTO v_enrollment_id
        FROM enrollments
        WHERE enrollment_id = 5;

        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = v_enrollment_id;

        DBMS_OUTPUT.PUT_LINE('G14 FAIL: Grade-only update was accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G15: Reject deleting a course that still has enrollments.
    DECLARE
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_id = 101;

        DELETE FROM courses
        WHERE course_id = v_course_id;

        DBMS_OUTPUT.PUT_LINE('G15 FAIL: Course deletion was allowed');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 PASS: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 FAIL: ' || SQLERRM);
            END IF;
    END;

    -- G16: Block deletion during maintenance and reset the session flag.
    DECLARE
        v_enrollment_id enrollments.enrollment_id%TYPE;
        v_remaining     PLS_INTEGER;
        v_error_code    PLS_INTEGER;
        v_error_message VARCHAR2(4000);
    BEGIN
        SELECT enrollment_id INTO v_enrollment_id
        FROM enrollments
        WHERE enrollment_id = 75;

        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = v_enrollment_id;
        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;
                v_error_message := SQLERRM;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);

        SELECT COUNT(*) INTO v_remaining
        FROM enrollments
        WHERE enrollment_id = v_enrollment_id;

        IF v_error_code = trg_support_pkg.c_err_maintenance_mode
           AND v_remaining = 1
        THEN
            DBMS_OUTPUT.PUT_LINE('G16 PASS: ' || v_error_message);
            DBMS_OUTPUT.PUT_LINE('G16 enrollment still exists; maintenance mode is off');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G16 FAIL: ' || NVL(v_error_message, 'DELETE was allowed')
                || ' | matching rows = ' || v_remaining
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
    END;

    -- G17: Count audit entries before rolling back the tests.
    DECLARE
        v_inserts PLS_INTEGER;
        v_updates PLS_INTEGER;
        v_deletes PLS_INTEGER;
    BEGIN
        SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
               COUNT(CASE WHEN action = 'U' THEN 1 END),
               COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO v_inserts, v_updates, v_deletes
        FROM enrollment_audit;

        DBMS_OUTPUT.PUT_LINE(
            'G17 audit rows: I = ' || v_inserts
            || ', U = ' || v_updates || ', D = ' || v_deletes
        );

        IF v_inserts = 1 AND v_updates = 73 AND v_deletes = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G17 PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G17 FAIL: Unexpected audit totals');
        END IF;
    END;

    report_pkg.audit_report;
END;
/

ROLLBACK;

PROMPT G18 - Verify the original data after rollback

SELECT total_enrollments, total_students, course_115_limit, audit_rows,
       CASE
           WHEN total_enrollments = 75
            AND total_students = 50
            AND course_115_limit = 35
            AND audit_rows = 0
           THEN 'G18 PASS'
           ELSE 'G18 FAIL'
       END AS test_result
FROM (
    SELECT (SELECT COUNT(*) FROM enrollments) AS total_enrollments,
           (SELECT COUNT(*) FROM students) AS total_students,
           (SELECT max_students FROM courses WHERE course_id = 115)
               AS course_115_limit,
           (SELECT COUNT(*) FROM enrollment_audit) AS audit_rows
    FROM dual
);
