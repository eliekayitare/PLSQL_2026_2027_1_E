
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- File: 06_go_live_test.sql
-- Author: Umwali Keza Kenia | ID: 29079
-- Purpose: Execute the go-live trigger test matrix (G1-G18).
-- IMPORTANT: All test data is rolled back at the end.
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PHASE 5.1: GO-LIVE TEST
-- All DML tests run in one transaction.
-- No COMMIT is issued.
-- ============================================================

DECLARE
    v_g1_rows          NUMBER;
    v_g5_enrollment    NUMBER;

    v_score            enrollments.score%TYPE;
    v_grade            enrollments.grade%TYPE;
    v_status           enrollments.status%TYPE;
    v_date             enrollments.enrollment_date%TYPE;

    v_first_name       students.first_name%TYPE;
    v_last_name        students.last_name%TYPE;
    v_email            students.email%TYPE;
    v_mismatch_count   NUMBER;

    v_insert_count     NUMBER;
    v_update_count     NUMBER;
    v_delete_count     NUMBER;
BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5.1: GO-LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- --------------------------------------------------------
    -- G1: Recalculate existing grades.
    -- Expected: 71 rows updated and zero grade mismatches.
    -- --------------------------------------------------------
    BEGIN
        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_g1_rows := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatch_count
        FROM enrollments e
        WHERE e.grade IS NOT NULL
          AND e.grade <>
              CASE
                  WHEN e.score >= 90 THEN 'A'
                  WHEN e.score >= 80 THEN 'B'
                  WHEN e.score >= 70 THEN 'C'
                  WHEN e.score >= 60 THEN 'D'
                  ELSE 'F'
              END;

        IF v_g1_rows = 71 AND v_mismatch_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'G1 PASS: ' || v_g1_rows ||
                ' enrollments updated.'
            );
            DBMS_OUTPUT.PUT_LINE(
                '     Grade mismatches after update: ' ||
                v_mismatch_count
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G1 FAIL: Expected 71 updates and 0 mismatches. ' ||
                'Updates=' || v_g1_rows ||
                ', mismatches=' || v_mismatch_count
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;


    -- --------------------------------------------------------
    -- G2: Student formatting.
    -- Expected: Jane / Doe / jane.doe@email.com / Active.
    -- --------------------------------------------------------
    BEGIN
        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            student_seq.NEXTVAL,
            '  jane ',
            ' DOE',
            'Jane.Doe@Email.com'
        );

        SELECT first_name, last_name, email, status
        INTO v_first_name, v_last_name, v_email, v_status
        FROM students
        WHERE email = 'jane.doe@email.com';

        IF v_first_name = 'Jane'
           AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com'
           AND v_status = 'Active'
        THEN
            DBMS_OUTPUT.PUT_LINE(
                'G2 PASS: Student formatting is correct.'
            );
            DBMS_OUTPUT.PUT_LINE(
                '     Jane / Doe / jane.doe@email.com / Active'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G2 FAIL: Student formatting was not correct.'
            );
            DBMS_OUTPUT.PUT_LINE(
                '     Found: ' || v_first_name || ' / ' ||
                v_last_name || ' / ' || v_email || ' / ' ||
                v_status
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;


    -- --------------------------------------------------------
    -- G3: Reject invalid student email.
    -- Expected: -20101.
    -- --------------------------------------------------------
    BEGIN
        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            student_seq.NEXTVAL,
            'Invalid',
            'Email',
            'jane.doe-at-email'
        );

        DBMS_OUTPUT.PUT_LINE(
            'G3 FAIL: Invalid email was accepted.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G3 PASS: Invalid email rejected (-20101).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G3 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G4: Reject invalid student status.
    -- Expected: -20101.
    -- --------------------------------------------------------
    BEGIN
        UPDATE students
        SET status = 'Expelled'
        WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE(
            'G4 FAIL: Invalid student status was accepted.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G4 PASS: Invalid status rejected (-20101).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G4 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G5: Insert enrollment with omitted date and status.
    -- Expected: today's date and Active status.
    -- Save generated enrollment ID for G12.
    -- --------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1010,
            103
        )
        RETURNING enrollment_id INTO v_g5_enrollment;

        SELECT enrollment_date, status
        INTO v_date, v_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment;

        IF TRUNC(v_date) = TRUNC(SYSDATE)
           AND v_status = 'Active'
        THEN
            DBMS_OUTPUT.PUT_LINE(
                'G5 PASS: Enrollment defaults applied.'
            );
            DBMS_OUTPUT.PUT_LINE(
                '     Generated enrollment ID: ' || v_g5_enrollment
            );
            DBMS_OUTPUT.PUT_LINE(
                '     Status: ' || v_status
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G5 FAIL: Enrollment defaults are incorrect.'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;


    -- --------------------------------------------------------
    -- G6: Reject student with GPA below 3.0 in CS501.
    -- Expected: -20109.
    -- --------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1016,
            110
        );

        DBMS_OUTPUT.PUT_LINE(
            'G6 FAIL: Student with low GPA was accepted.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G6 PASS: Low GPA rejected (-20109).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G6 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


   
    -- --------------------------------------------------------
    -- G7: Suspend student 1049.
    -- Expected: one Active enrollment becomes Dropped.
    -- --------------------------------------------------------
    BEGIN
        DECLARE
            v_active_before NUMBER;
            v_active_after NUMBER;
            v_student_rows NUMBER;
        BEGIN
            SELECT COUNT(*)
            INTO v_active_before
            FROM enrollments
            WHERE student_id = 1049
              AND status = 'Active';

            UPDATE students
            SET status = 'Suspended'
            WHERE student_id = 1049;

            v_student_rows := SQL%ROWCOUNT;

            SELECT COUNT(*)
            INTO v_active_after
            FROM enrollments
            WHERE student_id = 1049
              AND status = 'Active';

            DBMS_OUTPUT.PUT_LINE('G7 - STUDENT STATUS CASCADE');
            DBMS_OUTPUT.PUT_LINE('Active enrollments before: ' || v_active_before);
            DBMS_OUTPUT.PUT_LINE('Active enrollments after: ' || v_active_after);
            DBMS_OUTPUT.PUT_LINE('Changed to Dropped: ' ||
                                 (v_active_before - v_active_after));

            IF v_student_rows = 1
               AND v_active_before - v_active_after = 1 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G7 PASS: One enrollment changed to Dropped.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G7 FAIL: Unexpected cascade result.'
                );
            END IF;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;



    -- --------------------------------------------------------
    -- G8: Reject enrollment by suspended student.
    -- Expected: -20102.
    -- --------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1049,
            105
        );

        DBMS_OUTPUT.PUT_LINE(
            'G8 FAIL: Suspended student was allowed to enroll.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G8 PASS: Suspended student rejected (-20102).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G8 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G9: Reduce course 115 capacity to 3.
    -- Expected: allowed because exactly 3 Active enrollments.
    -- --------------------------------------------------------
    BEGIN
        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        IF SQL%ROWCOUNT = 1 THEN
            DBMS_OUTPUT.PUT_LINE(
                'G9 PASS: Course 115 capacity reduced to 3.'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G9 FAIL: Course 115 was not updated.'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;


    -- --------------------------------------------------------
    -- G10: Reject fourth Active enrollment in course 115.
    -- Expected: -20103.
    -- --------------------------------------------------------
    BEGIN
        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            1020,
            115
        );

        DBMS_OUTPUT.PUT_LINE(
            'G10 FAIL: Course capacity limit was exceeded.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G10 PASS: Full course rejected enrollment (-20103).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G10 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G11: Reject capacity reduction below Active enrollments.
    -- Expected: -20107.
    -- --------------------------------------------------------
    BEGIN
        UPDATE courses
        SET max_students = 2
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'G11 FAIL: Capacity was reduced below Active enrollments.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G11 PASS: Unsafe capacity reduction rejected (-20107).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G11 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G12: Score rounding and grade derivation.
    -- Expected: 87.3 becomes 87.5 and grade B.
    -- Uses the enrollment ID generated by G5.
    -- --------------------------------------------------------
    BEGIN
        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enrollment;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE(
                'G12 PASS: Score rounded to 87.5 and grade set to B.'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G12 FAIL: Stored score=' || v_score ||
                ', grade=' || v_grade
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;


    -- --------------------------------------------------------
    -- G13: Reject score above 100.
    -- Expected: -20104.
    -- --------------------------------------------------------
    BEGIN
        UPDATE enrollments
        SET score = 105
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'G13 FAIL: Invalid score was accepted.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G13 PASS: Invalid score rejected (-20104).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G13 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G14: Reject direct grade modification.
    -- Expected: -20105.
    -- --------------------------------------------------------
    BEGIN
        UPDATE enrollments
        SET grade = 'A'
        WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE(
            'G14 FAIL: Direct grade modification was accepted.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G14 PASS: Direct grade change rejected (-20105).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G14 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G15: Reject deletion of a course with enrollments.
    -- Expected: -20106.
    -- --------------------------------------------------------
    BEGIN
        DELETE FROM courses
        WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE(
            'G15 FAIL: Course with enrollments was deleted.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE(
                    'G15 PASS: Course deletion rejected (-20106).'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'G15 FAIL: Unexpected error: ' || SQLERRM
                );
            END IF;
    END;


    -- --------------------------------------------------------
    -- G16: Maintenance mode blocks enrollment deletion.
    -- Expected: -20108.
    -- --------------------------------------------------------
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE(
                'G16 FAIL: Delete was allowed during maintenance.'
            );
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'G16 PASS: Delete blocked during maintenance (-20108).'
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE(
                        'G16 FAIL: Unexpected error: ' || SQLERRM
                    );
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);

        DBMS_OUTPUT.PUT_LINE(
            '     Maintenance mode switched OFF.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: ' || SQLERRM);
    END;


    -- --------------------------------------------------------
    -- G17: Verify audit counts generated by this test run.
    -- Expected: I = 1, U = 73, D = 0.
    -- --------------------------------------------------------
    BEGIN
        SELECT
            COUNT(CASE WHEN action = 'I' THEN 1 END),
            COUNT(CASE WHEN action = 'U' THEN 1 END),
            COUNT(CASE WHEN action = 'D' THEN 1 END)
        INTO
            v_insert_count,
            v_update_count,
            v_delete_count
        FROM enrollment_audit;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('G17: ENROLLMENT AUDIT TOTALS');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_delete_count);

        IF v_insert_count = 1
           AND v_update_count = 73
           AND v_delete_count = 0
        THEN
            DBMS_OUTPUT.PUT_LINE(
                'G17 PASS: Audit totals match expected values.'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'G17 FAIL: Audit totals differ from expected values.'
            );
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G17 FAIL: ' || SQLERRM);
    END;


    -- --------------------------------------------------------
    -- AUDIT REPORT: Display changes generated by this run.
    -- --------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('AUDIT REPORT FOR GO-LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    report_pkg.audit_report;


    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('GO-LIVE TEST BLOCK COMPLETED.');
    DBMS_OUTPUT.PUT_LINE('The transaction has NOT been committed.');
    DBMS_OUTPUT.PUT_LINE('Run the ROLLBACK and verification queries below.');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/

-- ============================================================
-- G18: ROLLBACK ALL GO-LIVE TEST DATA
-- ============================================================

ROLLBACK;

-- ============================================================
-- G18: VERIFY DATABASE HAS RETURNED TO BASELINE
-- Expected:
-- Students = 50
-- Enrollments = 75
-- Course 115 capacity = 35
-- Enrollment audit rows = 0
-- ============================================================

SELECT
    (SELECT COUNT(*) FROM students) AS total_students,
    (SELECT COUNT(*) FROM enrollments) AS total_enrollments,
    (SELECT max_students
       FROM courses
      WHERE course_id = 115) AS course_115_capacity,
    (SELECT COUNT(*) FROM enrollment_audit) AS audit_rows
FROM dual;


-- ============================================================
-- PHASE 0 BASELINE QUERY 1: GRADE MISMATCHES
-- -- Expected: 13 original baseline rows restored after rollback.
-- ============================================================

SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE e.grade IS NOT NULL
  AND e.grade <>
      CASE
          WHEN e.score >= 90 THEN 'A'
          WHEN e.score >= 80 THEN 'B'
          WHEN e.score >= 70 THEN 'C'
          WHEN e.score >= 60 THEN 'D'
          ELSE 'F'
      END
ORDER BY e.enrollment_id;


-- ============================================================
-- PHASE 0 BASELINE QUERY 2: COURSE CAPACITY
-- Expected: 0 rows.
-- ============================================================

SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;


-- ============================================================
-- PHASE 0 BASELINE QUERY 3: STUDENT FORMATTING
-- Expected: no incorrectly formatted students.
-- ============================================================

SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name <> INITCAP(last_name)
ORDER BY student_id;


-- ============================================================
-- END OF PHASE 5.1 GO-LIVE TEST
-- ============================================================
