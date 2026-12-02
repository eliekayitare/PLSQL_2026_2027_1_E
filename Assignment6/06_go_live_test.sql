
SET SERVEROUTPUT ON;
SET FEEDBACK ON;
SET VERIFY OFF;

DECLARE
    v_student_id       students.student_id%TYPE;
    v_enrollment_id    enrollments.enrollment_id%TYPE;
     v_first_name       VARCHAR2(50);
    v_last_name        VARCHAR2(50);
    v_email            VARCHAR2(100);
    v_status           VARCHAR2(20);
    v_rows             NUMBER;
    v_mismatches       NUMBER;
    v_dropped_before   NUMBER;
    v_dropped_after    NUMBER;

    v_insert_count     NUMBER;
    v_update_count     NUMBER;
    v_delete_count     NUMBER;

    v_run_start        TIMESTAMP := SYSTIMESTAMP;

BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('       GO-LIVE TESTS STARTED');
    DBMS_OUTPUT.PUT_LINE('======================================');

    ----------------------------------------------------
    -- G1: Recalculate grades for all scored enrollments
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G1: Updating existing scores');

    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatches
        FROM enrollments
        WHERE score IS NOT NULL
          AND NVL(grade, '?') <>
              reg_util_pkg.letter_grade(
                  reg_util_pkg.round_score(score)
              );

        IF v_rows = 71 AND v_mismatches = 0 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: ' || v_rows ||
                ' rows updated; grade mismatches = 0');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Rows updated = ' || v_rows ||
                ', grade mismatches = ' || v_mismatches);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G1: ' || SQLERRM);
    END;


    ----------------------------------------------------
    -- G2: Insert student with formatting corrections
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G2: Student formatting');

    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_student_id
        FROM students;

        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            v_student_id,
            '   jane ',
            ' DOE',
            'Jane.Doe@Email.com'
        );
SELECT first_name, last_name, email, status
INTO v_first_name, v_last_name, v_email, v_status
FROM students
WHERE student_id = v_student_id;

IF v_first_name = 'Jane'
   AND v_last_name = 'Doe'
   AND v_email = 'jane.doe@email.com'
   AND v_status = 'Active' THEN
    DBMS_OUTPUT.PUT_LINE('PASS: Student formatting is correct');
ELSE
    DBMS_OUTPUT.PUT_LINE('FAIL: Student formatting is incorrect');
END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G2: ' || SQLERRM);
    END;


    ----------------------------------------------------
    -- G3: Invalid student email
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G3: Invalid email');

    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_student_id
        FROM students;

        INSERT INTO students (
            student_id, first_name, last_name, email
        )
        VALUES (
            v_student_id, 'Jane', 'Doe', 'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid email was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid email rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G3: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G4: Invalid student status
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G4: Invalid student status');

    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid status was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid status rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G4: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G5: Insert enrollment without date or status
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G5: Enrollment defaults');

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_enrollment_id,
            1010,
            103
        );

        SELECT COUNT(*)
        INTO v_rows
        FROM enrollments
        WHERE enrollment_id = v_enrollment_id
          AND student_id = 1010
          AND course_id = 103
          AND TRUNC(enrollment_date) = TRUNC(SYSDATE)
          AND status = 'Active';

        IF v_rows = 1 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Enrollment inserted with today''s date and Active status'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Enrollment defaults are incorrect');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G5: ' || SQLERRM);
    END;


    ----------------------------------------------------
    -- G6: Reject student with low GPA
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G6: GPA restriction');

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_enrollment_id, 1016, 110
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Low GPA enrollment accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Low GPA enrollment rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G6: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G7: Suspend student and drop active enrollments
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G7: Student status cascade');

    BEGIN
        SELECT COUNT(*)
        INTO v_dropped_before
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_dropped_after
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        IF v_dropped_after - v_dropped_before = 1 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: 1 enrollment changed to Dropped'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Number changed to Dropped = ' ||
                (v_dropped_after - v_dropped_before)
            );
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G7: ' || SQLERRM);
    END;


    ----------------------------------------------------
    -- G8: Reject enrollment for suspended student
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G8: Suspended student restriction');

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_enrollment_id, 1049, 105
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Suspended student was accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Suspended student enrollment rejected'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G8: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G9: Set course 115 capacity to 3
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G9: Reduce course capacity to 3');

    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        IF SQL%ROWCOUNT = 1 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Course capacity set to 3');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Course 115 not found');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G9: ' || SQLERRM);
    END;


    ----------------------------------------------------
    -- G10: Reject enrollment because course is full
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G10: Course capacity restriction');

    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id, student_id, course_id
        )
        VALUES (
            v_enrollment_id, 1020, 115
        );

        DBMS_OUTPUT.PUT_LINE('FAIL: Full course accepted enrollment');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Full course enrollment rejected'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G10: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G11: Do not reduce capacity below active enrollment
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G11: Capacity too low');

    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('FAIL: Capacity reduced below active enrollment');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Capacity reduction rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G11: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G12: Update G5 enrollment score
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G12: Score rounding and grade');

    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_enrollment_id
          AND student_id = 1010
          AND course_id = 103;

        -- Find the G5 enrollment by its student and course,
        -- rather than relying on the ID from G11.
        UPDATE enrollments
        SET score = 87.3
        WHERE student_id = 1010
          AND course_id = 103
          AND enrollment_id = (
              SELECT MAX(enrollment_id)
              FROM enrollments
              WHERE student_id = 1010
                AND course_id = 103
          );

        SELECT COUNT(*)
        INTO v_rows
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
          AND score = 87.5
          AND grade = 'B';

        IF v_rows = 1 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: Score = 87.5, grade = B');
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL: Score or grade is incorrect');
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('FAIL G12: ' || SQLERRM);
    END;


    ----------------------------------------------------
    -- G13: Reject invalid score
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G13: Invalid score');

    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('FAIL: Invalid score accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid score rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G13: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G14: Reject grade-only change
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G14: Grade-only change');

    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('FAIL: Grade-only change accepted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Grade-only change rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G14: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G15: Prevent deletion of course in use
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G15: Delete course in use');

    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('FAIL: Course in use was deleted');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Course deletion rejected');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G15: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G16: Maintenance mode blocks deletion
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G16: Maintenance mode');

    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        DELETE FROM enrollments
        WHERE enrollment_id = 75;

        trg_support_pkg.set_maintenance_mode(FALSE);

        DBMS_OUTPUT.PUT_LINE('FAIL: Delete was allowed during maintenance');

    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);

            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Delete blocked during maintenance'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL G16: ' || SQLERRM);
            END IF;
    END;


    ----------------------------------------------------
    -- G17: Count audit records generated by this run
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('G17: Audit record counts');

    SELECT
        NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
    INTO
        v_insert_count,
        v_update_count,
        v_delete_count
    FROM enrollment_audit
    WHERE changed_at >= v_run_start;

    DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_insert_count);
    DBMS_OUTPUT.PUT_LINE('Updates: ' || v_update_count);
    DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_delete_count);

    IF v_insert_count = 1
       AND v_update_count = 73
       AND v_delete_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Audit counts match expected values');
    ELSE
        DBMS_OUTPUT.PUT_LINE('CHECK: Audit counts differ from expected values');
    END IF;


    ----------------------------------------------------
    -- Print the audit report before rollback
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== DETAILED AUDIT REPORT =====');

    report_pkg.audit_report(p_since => v_run_start);


    ----------------------------------------------------
    -- Roll back all Go-Live test changes
    ----------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('===== ROLLING BACK TEST DATA =====');

    trg_support_pkg.set_maintenance_mode(FALSE);

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('ROLLBACK COMPLETED');

    ----------------------------------------------------
    -- G18: Verify original data after rollback
    ----------------------------------------------------
    SELECT COUNT(*) INTO v_rows FROM enrollments;

    DBMS_OUTPUT.PUT_LINE('Enrollments after rollback: ' || v_rows);

    SELECT COUNT(*) INTO v_rows FROM students;

    DBMS_OUTPUT.PUT_LINE('Students after rollback: ' || v_rows);

    SELECT max_students
    INTO v_rows
    FROM courses
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Course 115 capacity after rollback: ' || v_rows);

    SELECT COUNT(*)
    INTO v_rows
    FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('Audit rows after rollback: ' || v_rows);

    IF v_rows = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: No audit rows remain after rollback'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'CHECK: Audit rows remain after rollback'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('          GO-LIVE TESTS FINISHED');
    DBMS_OUTPUT.PUT_LINE('======================================');

EXCEPTION
    WHEN OTHERS THEN
        trg_support_pkg.set_maintenance_mode(FALSE);
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('SCRIPT ERROR: ' || SQLERRM);
        RAISE;
END;
/
