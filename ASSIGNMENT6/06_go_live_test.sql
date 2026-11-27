
 --package : go_live_test
-- Author:UMUTONIWASE Sonia | Id:20251IMA013
-- PHASE 6: GO-LIVE TEST
-- Tests the triggers using direct SQL statements.
-- All test changes are rolled back at the end.
-- ========================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- Save the original database state before testing.
VARIABLE b_enr NUMBER
VARIABLE b_stu NUMBER
VARIABLE b_max115 NUMBER
VARIABLE b_aud NUMBER
VARIABLE b_audmax NUMBER

BEGIN
    SELECT COUNT(*) INTO :b_enr FROM enrollments;
    SELECT COUNT(*) INTO :b_stu FROM students;
    SELECT max_students INTO :b_max115
    FROM courses
    WHERE course_id = 115;
    SELECT COUNT(*) INTO :b_aud FROM enrollment_audit;
    SELECT NVL(MAX(audit_id), 0) INTO :b_audmax FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE(
        'Before: enrollments = ' || :b_enr ||
        ', students = ' || :b_stu ||
        ', course 115 max_students = ' || :b_max115 ||
        ', audit rows = ' || :b_aud
    );
END;
/

DECLARE
    v_start       TIMESTAMP := SYSTIMESTAMP;
    v_rows        PLS_INTEGER;
    v_expected    PLS_INTEGER;
    v_count       PLS_INTEGER;
    v_new_stu     NUMBER;
    v_new_enr     NUMBER;
    v_g5_enr      NUMBER;
    v_scored      NUMBER;
    v_last_enr    NUMBER;
    v_before      PLS_INTEGER;
    v_after       PLS_INTEGER;
    v_first       students.first_name%TYPE;
    v_last        students.last_name%TYPE;
    v_email       students.email%TYPE;
    v_status      students.status%TYPE;
    v_date        enrollments.enrollment_date%TYPE;
    v_score       enrollments.score%TYPE;
    v_grade       enrollments.grade%TYPE;
    v_ins         PLS_INTEGER;
    v_upd         PLS_INTEGER;
    v_del         PLS_INTEGER;

    PROCEDURE result(
        p_id   IN VARCHAR2,
        p_ok   IN BOOLEAN,
        p_text IN VARCHAR2
    ) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            RPAD(p_id, 5) ||
            CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END ||
            ' | ' || p_text
        );
    END result;

    PROCEDURE expect_error(
        p_id      IN VARCHAR2,
        p_code    IN PLS_INTEGER,
        p_sqlcode IN NUMBER,
        p_sqlerrm IN VARCHAR2
    ) IS
    BEGIN
        IF p_sqlcode = p_code THEN
            result(p_id, TRUE, 'sqlcode ' || p_sqlcode || ' | ' || p_sqlerrm);
        ELSE
            result(p_id, FALSE, 'Expected ' || p_code || ', received ' ||
                   p_sqlcode || ' | ' || p_sqlerrm);
        END IF;
    END expect_error;

BEGIN
    SELECT MAX(enrollment_id)
    INTO v_last_enr
    FROM enrollments;

    -- G1: Recheck all existing grades using the score trigger.
    BEGIN
        SELECT COUNT(*)
        INTO v_expected
        FROM enrollments
        WHERE score IS NOT NULL;

        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments e
        WHERE e.score IS NOT NULL
          AND NVL(e.grade, '-') <>
              CASE
                  WHEN e.score >= reg_constants_pkg.c_grade_a THEN 'A'
                  WHEN e.score >= reg_constants_pkg.c_grade_b THEN 'B'
                  WHEN e.score >= reg_constants_pkg.c_grade_c THEN 'C'
                  WHEN e.score >= reg_constants_pkg.c_grade_d THEN 'D'
                  ELSE 'F'
              END;

        result('g1', v_rows = v_expected AND v_count = 0,
               v_rows || ' rows updated, grade mismatches left: ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN
            result('g1', FALSE, SQLERRM);
    END;

    -- G2: Student names and email are formatted automatically.
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_new_stu
        FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_stu, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO v_first, v_last, v_email, v_status
        FROM students
        WHERE student_id = v_new_stu;

        result('g2',
               v_first = 'Jane'
               AND v_last = 'Doe'
               AND v_email = 'jane.doe@email.com'
               AND v_status = reg_constants_pkg.c_student_active,
               'stored as ' || v_first || ' / ' || v_last || ' / ' ||
               v_email || ' / ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN
            result('g2', FALSE, SQLERRM);
    END;

    -- G3: An invalid email address must be rejected.
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_new_stu
        FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_stu, 'John', 'Doe', 'jane.doe-at-email');

        result('g3', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g3', trg_support_pkg.c_err_invalid_student,
                         SQLCODE, SQLERRM);
    END;

    -- G4: An invalid student status must be rejected.
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        result('g4', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g4', trg_support_pkg.c_err_invalid_student,
                         SQLCODE, SQLERRM);
    END;

    -- G5: Find a student who is not already enrolled in course 103.
    -- This avoids the duplicate student/course combination from the old test.
    BEGIN
        SELECT MIN(s.student_id)
        INTO v_new_stu
        FROM students s
        WHERE s.status = reg_constants_pkg.c_student_active
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 103
          );

        IF v_new_stu IS NULL THEN
            RAISE_APPLICATION_ERROR(-20991,
                'No active student is available for course 103');
        END IF;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, v_new_stu, 103);

        v_g5_enr := v_new_enr;

        SELECT enrollment_date, status
        INTO v_date, v_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enr;

        result('g5',
               TRUNC(v_date) = TRUNC(SYSDATE)
               AND v_status = reg_constants_pkg.c_enrollment_active,
               'inserted with date ' || TO_CHAR(v_date, 'YYYY-MM-DD') ||
               ' and status ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN
            result('g5', FALSE, SQLERRM);
    END;

    -- G6: A student with a low GPA cannot enter a 500-level course.
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, 1016, 110);

        result('g6', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g6', trg_support_pkg.c_err_gpa_too_low,
                         SQLCODE, SQLERRM);
    END;

    -- G7: Changing an active student to Suspended drops active enrollments.
    BEGIN
        SELECT COUNT(*)
        INTO v_before
        FROM enrollments
        WHERE student_id = 1049
          AND status = reg_constants_pkg.c_enrollment_active;

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_after
        FROM enrollments
        WHERE student_id = 1049
          AND status = reg_constants_pkg.c_enrollment_active;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        result('g7',
               v_before > 0 AND v_after = 0 AND v_count >= v_before,
               v_before || ' active enrollment(s) before, ' ||
               v_after || ' active after, ' || v_count || ' dropped');
    EXCEPTION
        WHEN OTHERS THEN
            result('g7', FALSE, SQLERRM);
    END;

    -- G8: A suspended student cannot create a new enrollment.
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, 1049, 105);

        result('g8', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g8', trg_support_pkg.c_err_student_not_active,
                         SQLCODE, SQLERRM);
    END;

    -- G9: Set course 115 capacity to its current active enrollment count.
    -- The trigger should allow capacity equal to the active count.
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE course_id = 115
          AND status = reg_constants_pkg.c_enrollment_active;

        UPDATE courses
        SET max_students = v_count
        WHERE course_id = 115;

        result('g9',
               SQL%ROWCOUNT = 1,
               'allowed capacity equal to active enrollments: ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN
            result('g9', FALSE, SQLERRM);
    END;

    -- G10: Find a student not already enrolled in course 115.
    -- Since capacity now equals the active count, this extra enrollment
    -- should be rejected by the statement-level capacity trigger.
    BEGIN
        SELECT MIN(s.student_id)
        INTO v_new_stu
        FROM students s
        WHERE s.status = reg_constants_pkg.c_student_active
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 115
          );

        IF v_new_stu IS NULL THEN
            RAISE_APPLICATION_ERROR(-20992,
                'No active student is available for course 115');
        END IF;

        SELECT COUNT(*)
        INTO v_before
        FROM enrollments
        WHERE student_id = v_new_stu
          AND course_id = 115;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, v_new_stu, 115);

        result('g10', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            SELECT COUNT(*)
            INTO v_after
            FROM enrollments
            WHERE student_id = v_new_stu
              AND course_id = 115;

            IF SQLCODE = trg_support_pkg.c_err_course_full
               AND v_after = v_before THEN
                result('g10', TRUE,
                       'sqlcode ' || SQLCODE || ' | ' || SQLERRM ||
                       ' | insert undone');
            ELSE
                result('g10', FALSE, SQLERRM);
            END IF;
    END;

    -- G11: Capacity below the active enrollment count must be rejected.
    BEGIN
        UPDATE courses
        SET max_students = 1
        WHERE course_id = 115;

        result('g11', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g11', trg_support_pkg.c_err_capacity_too_low,
                         SQLCODE, SQLERRM);
    END;

    -- G12: Score is rounded to the nearest 0.5 and grade is calculated.
    BEGIN
        IF v_g5_enr IS NULL THEN
            RAISE_APPLICATION_ERROR(-20993,
                'G5 did not create an enrollment, so G12 cannot run');
        END IF;

        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enr;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enr;

        result('g12',
               v_score = 87.5 AND v_grade = 'B',
               'stored as ' || TO_CHAR(v_score, 'FM990.0') ||
               ', grade ' || v_grade);
    EXCEPTION
        WHEN OTHERS THEN
            result('g12', FALSE, SQLERRM);
    END;

    -- Select an existing scored enrollment for the invalid score and grade tests.
    SELECT MIN(enrollment_id)
    INTO v_scored
    FROM enrollments
    WHERE score IS NOT NULL
      AND enrollment_id <> NVL(v_g5_enr, -1);

    -- G13: A score above 100 must be rejected.
    BEGIN
        IF v_scored IS NULL THEN
            RAISE_APPLICATION_ERROR(-20994,
                'No scored enrollment is available for G13');
        END IF;

        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = v_scored;

        result('g13', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g13', trg_support_pkg.c_err_invalid_score,
                         SQLCODE, SQLERRM);
    END;

    -- G14: A grade cannot be changed without changing the score.
    BEGIN
        IF v_scored IS NULL THEN
            RAISE_APPLICATION_ERROR(-20995,
                'No scored enrollment is available for G14');
        END IF;

        UPDATE enrollments
        SET grade = CASE
                        WHEN NVL(grade, '-') = 'A' THEN 'B'
                        ELSE 'A'
                    END
        WHERE enrollment_id = v_scored;

        result('g14', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g14', trg_support_pkg.c_err_grade_change,
                         SQLCODE, SQLERRM);
    END;

    -- G15: A course with enrollments cannot be deleted.
    BEGIN
        DELETE FROM courses
        WHERE course_id = (SELECT MIN(course_id) FROM enrollments);

        result('g15', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g15', trg_support_pkg.c_err_course_in_use,
                         SQLCODE, SQLERRM);
    END;

    -- G16: Maintenance mode must block enrollment changes.
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = v_last_enr;

            result('g16', FALSE, 'No error was raised');
        EXCEPTION
            WHEN OTHERS THEN
                expect_error('g16', trg_support_pkg.c_err_maintenance_mode,
                             SQLCODE, SQLERRM);
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17: Check audit records created during this test.
    -- Expected: one insert from G5 and updates from G1, G7, and G12.
    BEGIN
        SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
               COUNT(CASE WHEN action = 'U' THEN 1 END),
               COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO v_ins, v_upd, v_del
        FROM enrollment_audit
        WHERE audit_id > :b_audmax;

        result('g17',
               v_ins = 1 AND v_upd = v_expected + 2 AND v_del = 0,
               'I = ' || v_ins || ', U = ' || v_upd || ', D = ' || v_del);
    EXCEPTION
        WHEN OTHERS THEN
            result('g17', FALSE, SQLERRM);
    END;

    -- Display the audit report before rolling back the test.
    report_pkg.audit_report(v_start);

END;
/

-- Undo all data changes made by the tests.
ROLLBACK;

-- G18: Confirm that the original data has been restored.
SELECT 'enrollments' AS item,
       :b_enr AS before_test,
       COUNT(*) AS after_rollback,
       CASE WHEN COUNT(*) = :b_enr THEN 'PASS' ELSE 'FAIL' END AS result
FROM enrollments
UNION ALL
SELECT 'students',
       :b_stu,
       COUNT(*),
       CASE WHEN COUNT(*) = :b_stu THEN 'PASS' ELSE 'FAIL' END
FROM students
UNION ALL
SELECT 'course 115 max_students',
       :b_max115,
       MAX(max_students),
       CASE WHEN MAX(max_students) = :b_max115 THEN 'PASS' ELSE 'FAIL' END
FROM courses
WHERE course_id = 115
UNION ALL
SELECT 'audit rows',
       :b_aud,
       COUNT(*),
       CASE WHEN COUNT(*) = :b_aud THEN 'PASS' ELSE 'FAIL' END
FROM enrollment_audit;

-- Confirm that maintenance mode is off.
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Maintenance mode: ' ||
        CASE
            WHEN trg_support_pkg.is_maintenance_mode THEN 'ON'
            ELSE 'OFF'
        END
    );
END;
/

 --package : go_live_test
-- Author:UMUTONIWASE Sonia | Id:20251IMA013
-- =========================================================
-- PHASE 6: GO-LIVE TEST
-- Tests the triggers using direct SQL statements.
-- All test changes are rolled back at the end.
-- =========================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- Save the original database state before testing.
VARIABLE b_enr NUMBER
VARIABLE b_stu NUMBER
VARIABLE b_max115 NUMBER
VARIABLE b_aud NUMBER
VARIABLE b_audmax NUMBER

BEGIN
    SELECT COUNT(*) INTO :b_enr FROM enrollments;
    SELECT COUNT(*) INTO :b_stu FROM students;
    SELECT max_students INTO :b_max115
    FROM courses
    WHERE course_id = 115;
    SELECT COUNT(*) INTO :b_aud FROM enrollment_audit;
    SELECT NVL(MAX(audit_id), 0) INTO :b_audmax FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE(
        'Before: enrollments = ' || :b_enr ||
        ', students = ' || :b_stu ||
        ', course 115 max_students = ' || :b_max115 ||
        ', audit rows = ' || :b_aud
    );
END;
/

DECLARE
    v_start       TIMESTAMP := SYSTIMESTAMP;
    v_rows        PLS_INTEGER;
    v_expected    PLS_INTEGER;
    v_count       PLS_INTEGER;
    v_new_stu     NUMBER;
    v_new_enr     NUMBER;
    v_g5_enr      NUMBER;
    v_scored      NUMBER;
    v_last_enr    NUMBER;
    v_before      PLS_INTEGER;
    v_after       PLS_INTEGER;
    v_first       students.first_name%TYPE;
    v_last        students.last_name%TYPE;
    v_email       students.email%TYPE;
    v_status      students.status%TYPE;
    v_date        enrollments.enrollment_date%TYPE;
    v_score       enrollments.score%TYPE;
    v_grade       enrollments.grade%TYPE;
    v_ins         PLS_INTEGER;
    v_upd         PLS_INTEGER;
    v_del         PLS_INTEGER;

    PROCEDURE result(
        p_id   IN VARCHAR2,
        p_ok   IN BOOLEAN,
        p_text IN VARCHAR2
    ) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            RPAD(p_id, 5) ||
            CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END ||
            ' | ' || p_text
        );
    END result;

    PROCEDURE expect_error(
        p_id      IN VARCHAR2,
        p_code    IN PLS_INTEGER,
        p_sqlcode IN NUMBER,
        p_sqlerrm IN VARCHAR2
    ) IS
    BEGIN
        IF p_sqlcode = p_code THEN
            result(p_id, TRUE, 'sqlcode ' || p_sqlcode || ' | ' || p_sqlerrm);
        ELSE
            result(p_id, FALSE, 'Expected ' || p_code || ', received ' ||
                   p_sqlcode || ' | ' || p_sqlerrm);
        END IF;
    END expect_error;

BEGIN
    SELECT MAX(enrollment_id)
    INTO v_last_enr
    FROM enrollments;

    -- G1: Recheck all existing grades using the score trigger.
    BEGIN
        SELECT COUNT(*)
        INTO v_expected
        FROM enrollments
        WHERE score IS NOT NULL;

        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments e
        WHERE e.score IS NOT NULL
          AND NVL(e.grade, '-') <>
              CASE
                  WHEN e.score >= reg_constants_pkg.c_grade_a THEN 'A'
                  WHEN e.score >= reg_constants_pkg.c_grade_b THEN 'B'
                  WHEN e.score >= reg_constants_pkg.c_grade_c THEN 'C'
                  WHEN e.score >= reg_constants_pkg.c_grade_d THEN 'D'
                  ELSE 'F'
              END;

        result('g1', v_rows = v_expected AND v_count = 0,
               v_rows || ' rows updated, grade mismatches left: ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN
            result('g1', FALSE, SQLERRM);
    END;

    -- G2: Student names and email are formatted automatically.
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_new_stu
        FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_stu, ' jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
        INTO v_first, v_last, v_email, v_status
        FROM students
        WHERE student_id = v_new_stu;

        result('g2',
               v_first = 'Jane'
               AND v_last = 'Doe'
               AND v_email = 'jane.doe@email.com'
               AND v_status = reg_constants_pkg.c_student_active,
               'stored as ' || v_first || ' / ' || v_last || ' / ' ||
               v_email || ' / ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN
            result('g2', FALSE, SQLERRM);
    END;

    -- G3: An invalid email address must be rejected.
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_new_stu
        FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_stu, 'John', 'Doe', 'jane.doe-at-email');

        result('g3', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g3', trg_support_pkg.c_err_invalid_student,
                         SQLCODE, SQLERRM);
    END;

    -- G4: An invalid student status must be rejected.
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        result('g4', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g4', trg_support_pkg.c_err_invalid_student,
                         SQLCODE, SQLERRM);
    END;

    -- G5: Find a student who is not already enrolled in course 103.
    -- This avoids the duplicate student/course combination from the old test.
    BEGIN
        SELECT MIN(s.student_id)
        INTO v_new_stu
        FROM students s
        WHERE s.status = reg_constants_pkg.c_student_active
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 103
          );

        IF v_new_stu IS NULL THEN
            RAISE_APPLICATION_ERROR(-20991,
                'No active student is available for course 103');
        END IF;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, v_new_stu, 103);

        v_g5_enr := v_new_enr;

        SELECT enrollment_date, status
        INTO v_date, v_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enr;

        result('g5',
               TRUNC(v_date) = TRUNC(SYSDATE)
               AND v_status = reg_constants_pkg.c_enrollment_active,
               'inserted with date ' || TO_CHAR(v_date, 'YYYY-MM-DD') ||
               ' and status ' || v_status);
    EXCEPTION
        WHEN OTHERS THEN
            result('g5', FALSE, SQLERRM);
    END;

    -- G6: A student with a low GPA cannot enter a 500-level course.
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, 1016, 110);

        result('g6', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g6', trg_support_pkg.c_err_gpa_too_low,
                         SQLCODE, SQLERRM);
    END;

    -- G7: Changing an active student to Suspended drops active enrollments.
    BEGIN
        SELECT COUNT(*)
        INTO v_before
        FROM enrollments
        WHERE student_id = 1049
          AND status = reg_constants_pkg.c_enrollment_active;

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_after
        FROM enrollments
        WHERE student_id = 1049
          AND status = reg_constants_pkg.c_enrollment_active;

        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        result('g7',
               v_before > 0 AND v_after = 0 AND v_count >= v_before,
               v_before || ' active enrollment(s) before, ' ||
               v_after || ' active after, ' || v_count || ' dropped');
    EXCEPTION
        WHEN OTHERS THEN
            result('g7', FALSE, SQLERRM);
    END;

    -- G8: A suspended student cannot create a new enrollment.
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, 1049, 105);

        result('g8', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g8', trg_support_pkg.c_err_student_not_active,
                         SQLCODE, SQLERRM);
    END;

    -- G9: Set course 115 capacity to its current active enrollment count.
    -- The trigger should allow capacity equal to the active count.
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE course_id = 115
          AND status = reg_constants_pkg.c_enrollment_active;

        UPDATE courses
        SET max_students = v_count
        WHERE course_id = 115;

        result('g9',
               SQL%ROWCOUNT = 1,
               'allowed capacity equal to active enrollments: ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN
            result('g9', FALSE, SQLERRM);
    END;

    -- G10: Find a student not already enrolled in course 115.
    -- Since capacity now equals the active count, this extra enrollment
    -- should be rejected by the statement-level capacity trigger.
    BEGIN
        SELECT MIN(s.student_id)
        INTO v_new_stu
        FROM students s
        WHERE s.status = reg_constants_pkg.c_student_active
          AND NOT EXISTS (
              SELECT 1
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.course_id = 115
          );

        IF v_new_stu IS NULL THEN
            RAISE_APPLICATION_ERROR(-20992,
                'No active student is available for course 115');
        END IF;

        SELECT COUNT(*)
        INTO v_before
        FROM enrollments
        WHERE student_id = v_new_stu
          AND course_id = 115;

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_new_enr
        FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_new_enr, v_new_stu, 115);

        result('g10', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            SELECT COUNT(*)
            INTO v_after
            FROM enrollments
            WHERE student_id = v_new_stu
              AND course_id = 115;

            IF SQLCODE = trg_support_pkg.c_err_course_full
               AND v_after = v_before THEN
                result('g10', TRUE,
                       'sqlcode ' || SQLCODE || ' | ' || SQLERRM ||
                       ' | insert undone');
            ELSE
                result('g10', FALSE, SQLERRM);
            END IF;
    END;

    -- G11: Capacity below the active enrollment count must be rejected.
    BEGIN
        UPDATE courses
        SET max_students = 1
        WHERE course_id = 115;

        result('g11', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g11', trg_support_pkg.c_err_capacity_too_low,
                         SQLCODE, SQLERRM);
    END;

    -- G12: Score is rounded to the nearest 0.5 and grade is calculated.
    BEGIN
        IF v_g5_enr IS NULL THEN
            RAISE_APPLICATION_ERROR(-20993,
                'G5 did not create an enrollment, so G12 cannot run');
        END IF;

        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enr;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enr;

        result('g12',
               v_score = 87.5 AND v_grade = 'B',
               'stored as ' || TO_CHAR(v_score, 'FM990.0') ||
               ', grade ' || v_grade);
    EXCEPTION
        WHEN OTHERS THEN
            result('g12', FALSE, SQLERRM);
    END;

    -- Select an existing scored enrollment for the invalid score and grade tests.
    SELECT MIN(enrollment_id)
    INTO v_scored
    FROM enrollments
    WHERE score IS NOT NULL
      AND enrollment_id <> NVL(v_g5_enr, -1);

    -- G13: A score above 100 must be rejected.
    BEGIN
        IF v_scored IS NULL THEN
            RAISE_APPLICATION_ERROR(-20994,
                'No scored enrollment is available for G13');
        END IF;

        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = v_scored;

        result('g13', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g13', trg_support_pkg.c_err_invalid_score,
                         SQLCODE, SQLERRM);
    END;

    -- G14: A grade cannot be changed without changing the score.
    BEGIN
        IF v_scored IS NULL THEN
            RAISE_APPLICATION_ERROR(-20995,
                'No scored enrollment is available for G14');
        END IF;

        UPDATE enrollments
        SET grade = CASE
                        WHEN NVL(grade, '-') = 'A' THEN 'B'
                        ELSE 'A'
                    END
        WHERE enrollment_id = v_scored;

        result('g14', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g14', trg_support_pkg.c_err_grade_change,
                         SQLCODE, SQLERRM);
    END;

    -- G15: A course with enrollments cannot be deleted.
    BEGIN
        DELETE FROM courses
        WHERE course_id = (SELECT MIN(course_id) FROM enrollments);

        result('g15', FALSE, 'No error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            expect_error('g15', trg_support_pkg.c_err_course_in_use,
                         SQLCODE, SQLERRM);
    END;

    -- G16: Maintenance mode must block enrollment changes.
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = v_last_enr;

            result('g16', FALSE, 'No error was raised');
        EXCEPTION
            WHEN OTHERS THEN
                expect_error('g16', trg_support_pkg.c_err_maintenance_mode,
                             SQLCODE, SQLERRM);
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17: Check audit records created during this test.
    -- Expected: one insert from G5 and updates from G1, G7, and G12.
    BEGIN
        SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
               COUNT(CASE WHEN action = 'U' THEN 1 END),
               COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO v_ins, v_upd, v_del
        FROM enrollment_audit
        WHERE audit_id > :b_audmax;

        result('g17',
               v_ins = 1 AND v_upd = v_expected + 2 AND v_del = 0,
               'I = ' || v_ins || ', U = ' || v_upd || ', D = ' || v_del);
    EXCEPTION
        WHEN OTHERS THEN
            result('g17', FALSE, SQLERRM);
    END;

    -- Display the audit report before rolling back the test.
    report_pkg.audit_report(v_start);

END;
/

-- Undo all data changes made by the tests.
ROLLBACK;

-- G18: Confirm that the original data has been restored.
SELECT 'enrollments' AS item,
       :b_enr AS before_test,
       COUNT(*) AS after_rollback,
       CASE WHEN COUNT(*) = :b_enr THEN 'PASS' ELSE 'FAIL' END AS result
FROM enrollments
UNION ALL
SELECT 'students',
       :b_stu,
       COUNT(*),
       CASE WHEN COUNT(*) = :b_stu THEN 'PASS' ELSE 'FAIL' END
FROM students
UNION ALL
SELECT 'course 115 max_students',
       :b_max115,
       MAX(max_students),
       CASE WHEN MAX(max_students) = :b_max115 THEN 'PASS' ELSE 'FAIL' END
FROM courses
WHERE course_id = 115
UNION ALL
SELECT 'audit rows',
       :b_aud,
       COUNT(*),
       CASE WHEN COUNT(*) = :b_aud THEN 'PASS' ELSE 'FAIL' END
FROM enrollment_audit;

-- Confirm that maintenance mode is off.
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Maintenance mode: ' ||
        CASE
            WHEN trg_support_pkg.is_maintenance_mode THEN 'ON'
            ELSE 'OFF'
        END
    );
END;
/


---In this phase, I created a Go-Live test script to verify that all the triggers work correctly and enforce the database rules.

The script performs different tests using INSERT, UPDATE, and DELETE statements. It checks student information, enrollment rules, GPA requirements, course capacity, score validation, grade calculation, audit records, and maintenance mode.

For each test, the script displays PASS if the expected result occurs or FAIL if it does not. It also calls the REPORT_PKG.AUDIT_REPORT procedure to display the enrollment changes recorded during testing.

Finally, I used ROLLBACK to undo the test changes and confirm that the database returned to its original state.