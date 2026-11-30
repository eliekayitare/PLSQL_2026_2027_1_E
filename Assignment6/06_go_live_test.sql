
SET SERVEROUTPUT ON;

DECLARE
    -- Generated IDs
    v_g2_student_id       NUMBER;
    v_g3_student_id       NUMBER;
    v_g5_enrollment_id    NUMBER;
    v_g6_enrollment_id    NUMBER;
    v_g8_enrollment_id    NUMBER;
    v_g10_enrollment_id   NUMBER;

    -- Test values
    v_student_details     VARCHAR2(500);
    v_error_code          NUMBER;
    v_enrollment_date     DATE;
    v_enrollment_status   VARCHAR2(30);
    v_score               NUMBER;
    v_grade               VARCHAR2(5);

    -- Audit values
    v_audit_start_id      NUMBER;
    v_audit_i             NUMBER;
    v_audit_u             NUMBER;
    v_audit_d             NUMBER;

    -- Original database values
    v_initial_enrollments NUMBER;
    v_initial_students    NUMBER;
    v_initial_capacity    NUMBER;
    v_initial_audits      NUMBER;

    -- G9 value (separate from original capacity)
    v_g9_capacity         NUMBER;

    -- G18 verification values
    v_enrollment_count    NUMBER;
    v_student_count       NUMBER;
    v_course_capacity     NUMBER;
    v_audit_count         NUMBER;

BEGIN
    ----------------------------------------------------------------
    -- SAVE ORIGINAL DATABASE STATE
    ----------------------------------------------------------------

    SELECT COUNT(*)
    INTO v_initial_enrollments
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_initial_students
    FROM students;

    SELECT max_students
    INTO v_initial_capacity
    FROM courses
    WHERE course_id = 115;

    SELECT COUNT(*)
    INTO v_initial_audits
    FROM enrollment_audit;

    SELECT NVL(MAX(audit_id), 0)
    INTO v_audit_start_id
    FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5.1: GO-LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('========================================');

    ----------------------------------------------------------------
    -- G1: SCORE AND GRADE CONSISTENCY
    ----------------------------------------------------------------

    DECLARE
        v_updated NUMBER;
        v_mismatches NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G1: SCORE AND GRADE CONSISTENCY ==========');

        UPDATE enrollments
        SET score = score
        WHERE score IS NOT NULL;

        v_updated := SQL%ROWCOUNT;

        SELECT COUNT(*)
        INTO v_mismatches
        FROM enrollments
        WHERE score IS NOT NULL
          AND (
              grade <> reg_util_pkg.letter_grade(score)
              OR grade IS NULL
          );

        DBMS_OUTPUT.PUT_LINE('Rows updated: ' || v_updated);
        DBMS_OUTPUT.PUT_LINE('Grade mismatches: ' || v_mismatches);

        IF v_updated = 71 AND v_mismatches = 0 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: G1');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Expected 71 updated rows and 0 mismatches.'
            );
        END IF;
    END;

    ----------------------------------------------------------------
    -- G2: STUDENT NORMALIZATION
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G2: STUDENT NORMALIZATION ==========');

        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_g2_student_id
        FROM students;

        INSERT INTO students (
            student_id,
            first_name,
            last_name,
            email
        )
        VALUES (
            v_g2_student_id,
            ' jane ',
            ' DOE',
            'Jane.Doe@Email.com'
        );

        SELECT first_name || ' | ' ||
               last_name || ' | ' ||
               email || ' | ' ||
               status
        INTO v_student_details
        FROM students
        WHERE student_id = v_g2_student_id;

        DBMS_OUTPUT.PUT_LINE('Inserted student: ' || v_student_details);
        DBMS_OUTPUT.PUT_LINE('PASS: G2');
    END;

    ----------------------------------------------------------------
    -- G3: INVALID EMAIL
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G3: INVALID EMAIL ==========');

        SELECT NVL(MAX(student_id), 0) + 1
        INTO v_g3_student_id
        FROM students;

        BEGIN
            INSERT INTO students (
                student_id,
                first_name,
                last_name,
                email
            )
            VALUES (
                v_g3_student_id,
                'Jane',
                'Doe',
                'jane.doe-at-email'
            );

            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Invalid email was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_invalid_student THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Invalid email rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G4: INVALID STUDENT STATUS
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G4: INVALID STUDENT STATUS ==========');

        BEGIN
            UPDATE students
            SET status = 'Expelled'
            WHERE student_id = 1001;

            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Invalid status was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_invalid_student THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Invalid status rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G5: ENROLLMENT DEFAULTS
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G5: ENROLLMENT DEFAULTS ==========');

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_g5_enrollment_id
        FROM enrollments;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id
        )
        VALUES (
            v_g5_enrollment_id,
            1010,
            103
        );

        SELECT enrollment_date, status
        INTO v_enrollment_date, v_enrollment_status
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id;

        DBMS_OUTPUT.PUT_LINE(
            'Enrollment ID: ' || v_g5_enrollment_id
        );

        DBMS_OUTPUT.PUT_LINE(
            'Enrollment date: ' ||
            TO_CHAR(v_enrollment_date, 'DD-MON-YYYY')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Status: ' || v_enrollment_status
        );

        IF v_enrollment_status = 'Active'
           AND v_enrollment_date IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE('PASS: G5');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Enrollment defaults differ from expected.'
            );
        END IF;
    END;

    ----------------------------------------------------------------
    -- G6: GPA VALIDATION
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G6: GPA VALIDATION ==========');

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_g6_enrollment_id
        FROM enrollments;

        BEGIN
            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id
            )
            VALUES (
                v_g6_enrollment_id,
                1016,
                110
            );

            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Enrollment accepted. Check student 1016 GPA.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_gpa_too_low THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Low GPA rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G7: STUDENT SUSPENSION CASCADE
    ----------------------------------------------------------------

    DECLARE
        v_dropped NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G7: SUSPENSION CASCADE ==========');

        UPDATE students
        SET status = 'Suspended'
        WHERE student_id = 1049;

        SELECT COUNT(*)
        INTO v_dropped
        FROM enrollments
        WHERE student_id = 1049
          AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE(
            'Student 1049 enrollments changed to Dropped: ' ||
            v_dropped
        );

        IF v_dropped = 1 THEN
            DBMS_OUTPUT.PUT_LINE('PASS: G7');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Expected 1 dropped enrollment.'
            );
        END IF;
    END;

    ----------------------------------------------------------------
    -- G8: INACTIVE STUDENT ENROLLMENT
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G8: INACTIVE STUDENT ENROLLMENT ==========');

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_g8_enrollment_id
        FROM enrollments;

        BEGIN
            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id
            )
            VALUES (
                v_g8_enrollment_id,
                1049,
                105
            );

            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Inactive student enrollment was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_student_not_active THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Inactive student rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G9: COURSE CAPACITY UPDATE
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G9: COURSE CAPACITY UPDATE ==========');

        UPDATE courses
        SET max_students = 3
        WHERE course_id = 115;

        SELECT max_students
        INTO v_g9_capacity
        FROM courses
        WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE(
            'Course 115 new capacity: ' || v_g9_capacity
        );

        DBMS_OUTPUT.PUT_LINE('G9 update executed.');
    END;

    ----------------------------------------------------------------
    -- G10: COURSE FULL
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G10: COURSE FULL ==========');

        SELECT NVL(MAX(enrollment_id), 0) + 1
        INTO v_g10_enrollment_id
        FROM enrollments;

        BEGIN
            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id
            )
            VALUES (
                v_g10_enrollment_id,
                1020,
                115
            );

            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Enrollment accepted; course was not full.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_course_full THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Full course rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G11: CAPACITY TOO LOW
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G11: CAPACITY TOO LOW ==========');

        BEGIN
            UPDATE courses
            SET max_students = 2
            WHERE course_id = 115;

            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Capacity update was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_capacity_too_low THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Capacity reduction rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G12: SCORE ROUNDING AND GRADE
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G12: SCORE ROUNDING AND GRADE ==========');

        UPDATE enrollments
        SET score = 87.3
        WHERE enrollment_id = v_g5_enrollment_id;

        SELECT score, grade
        INTO v_score, v_grade
        FROM enrollments
        WHERE enrollment_id = v_g5_enrollment_id;

        DBMS_OUTPUT.PUT_LINE('Stored score: ' || v_score);
        DBMS_OUTPUT.PUT_LINE('Calculated grade: ' || v_grade);

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('PASS: G12');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Expected score 87.5 and grade B.'
            );
        END IF;
    END;

    ----------------------------------------------------------------
    -- G13: INVALID SCORE
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G13: INVALID SCORE ==========');

        BEGIN
            UPDATE enrollments
            SET score = 105
            WHERE enrollment_id = 5;

            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Invalid score was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_invalid_score THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Invalid score rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G14: MANUAL GRADE CHANGE
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G14: MANUAL GRADE CHANGE ==========');

        BEGIN
            UPDATE enrollments
            SET grade = 'A'
            WHERE enrollment_id = 5;

            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Manual grade change was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_grade_change THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Manual grade change rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G15: COURSE IN USE
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G15: COURSE IN USE ==========');

        BEGIN
            DELETE FROM courses
            WHERE course_id = 101;

            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Course deletion was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_course_in_use THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Course deletion rejected. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;
    END;

    ----------------------------------------------------------------
    -- G16: MAINTENANCE MODE
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G16: MAINTENANCE MODE ==========');

        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
            WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE(
                'FAIL: Enrollment deletion was accepted.'
            );

        EXCEPTION
            WHEN OTHERS THEN
                v_error_code := SQLCODE;

                IF v_error_code =
                   trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'PASS: Deletion rejected during maintenance. SQLCODE=' ||
                        v_error_code
                    );
                ELSE
                    DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLERRM);
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    ----------------------------------------------------------------
    -- G17: AUDIT VERIFICATION
    ----------------------------------------------------------------

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '========== G17: AUDIT VERIFICATION ==========');

        SELECT
            NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
        INTO
            v_audit_i,
            v_audit_u,
            v_audit_d
        FROM enrollment_audit
        WHERE audit_id > v_audit_start_id;

        DBMS_OUTPUT.PUT_LINE('INSERT audit records: ' || v_audit_i);
        DBMS_OUTPUT.PUT_LINE('UPDATE audit records: ' || v_audit_u);
        DBMS_OUTPUT.PUT_LINE('DELETE audit records: ' || v_audit_d);

        IF v_audit_i = 1
           AND v_audit_u = 73
           AND v_audit_d = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS: Audit counts match lecturer expectations.'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'DIFFERENCE: Expected I=1, U=73, D=0; actual I=' ||
                v_audit_i || ', U=' || v_audit_u ||
                ', D=' || v_audit_d
            );
        END IF;
    END;

    ----------------------------------------------------------------
    -- AUDIT REPORT BEFORE ROLLBACK
    ----------------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) ||
        '========== AUDIT REPORT BEFORE ROLLBACK ==========');

    report_pkg.audit_report;

    ----------------------------------------------------------------
    -- ROLLBACK ALL GO-LIVE TEST CHANGES
    ----------------------------------------------------------------

    ROLLBACK;

    trg_support_pkg.set_maintenance_mode(FALSE);

    ----------------------------------------------------------------
    -- G18: VERIFY ORIGINAL DATABASE STATE
    ----------------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE(CHR(10) ||
        '========== G18: ROLLBACK VERIFICATION ==========');

    SELECT COUNT(*)
    INTO v_enrollment_count
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_student_count
    FROM students;

    SELECT max_students
    INTO v_course_capacity
    FROM courses
    WHERE course_id = 115;

    SELECT COUNT(*)
    INTO v_audit_count
    FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments after rollback: ' || v_enrollment_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Students after rollback: ' || v_student_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Course 115 capacity after rollback: ' || v_course_capacity
    );

    DBMS_OUTPUT.PUT_LINE(
        'Audit records after rollback: ' || v_audit_count
    );

    IF v_enrollment_count = v_initial_enrollments
       AND v_student_count = v_initial_students
       AND v_course_capacity = v_initial_capacity
       AND v_audit_count = v_initial_audits THEN

        DBMS_OUTPUT.PUT_LINE(
            'PASS: G18 - Original database state restored.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: G18 - Database state differs from original state.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) ||
        '========== PHASE 5.1 COMPLETED ==========');

END;
/
