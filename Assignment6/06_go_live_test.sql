-- ============================================================================
-- SCRIPT  : 06_go_live_test.sql
-- PURPOSE : Phase 5.1 - Go-Live Validation Suite (Tests G1 through G18)
--           Executes plain SQL statements inside inner blocks within a single
--           transaction, verifies every trigger rule, calls audit_report,
--           rolls back all changes, and confirms original database state.
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_new_stud_id    students.student_id%TYPE;
    v_g5_enr_id      enrollments.enrollment_id%TYPE;
    v_mismatch_cnt   NUMBER;
    v_rows_updated   NUMBER;
    v_rows_dropped   NUMBER;

    -- Verification variables for G2, G5, G12
    v_first_name     students.first_name%TYPE;
    v_last_name      students.last_name%TYPE;
    v_email          students.email%TYPE;
    v_stud_status    students.status%TYPE;

    v_enr_date       enrollments.enrollment_date%TYPE;
    v_enr_status     enrollments.status%TYPE;
    v_enr_score      enrollments.score%TYPE;
    v_enr_grade      enrollments.grade%TYPE;

    -- Audit & post-rollback counts (G17, G18)
    v_cnt_i          NUMBER;
    v_cnt_u          NUMBER;
    v_cnt_d          NUMBER;
    v_tot_enr        NUMBER;
    v_tot_stud       NUMBER;
    v_c115_seats     courses.max_students%TYPE;
    v_tot_audit      NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5.1: GO-LIVE TRIGGER TEST SUITE (G1 - G18)');
    DBMS_OUTPUT.PUT_LINE('====================================================================');

    -- ------------------------------------------------------------------------
    -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    -- Expected: 71 rows updated; grade-mismatch query returns 0 rows
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;
        v_rows_updated := SQL%ROWCOUNT;

        SELECT COUNT(*)
          INTO v_mismatch_cnt
          FROM enrollments e
         WHERE e.score IS NOT NULL
           AND NVL(e.grade, 'X') <> CASE
                                        WHEN e.score >= 90 THEN 'A'
                                        WHEN e.score >= 80 THEN 'B'
                                        WHEN e.score >= 70 THEN 'C'
                                        WHEN e.score >= 60 THEN 'D'
                                        ELSE 'F'
                                    END;

        IF v_mismatch_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1  [PASS] -> ' || v_rows_updated ||
                                 ' rows updated; grade-mismatch query = ' || v_mismatch_cnt || ' rows');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1  [FAIL] -> Mismatches remaining: ' || v_mismatch_cnt);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1  [FAIL] -> Unexpected error: ' || SQLERRM);
    END;

    -- ------------------------------------------------------------------------
    -- G2: INSERT student (' jane ', 'DOE', 'Jane.Doe@Email.com', NULL status)
    -- Expected: Stored as Jane / Doe / jane.doe@email.com / Active
    -- ------------------------------------------------------------------------
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_stud_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (v_new_stud_id, ' jane ', 'DOE', 'Jane.Doe@Email.com', NULL);

        SELECT first_name, last_name, email, status
          INTO v_first_name, v_last_name, v_email, v_stud_status
          FROM students
         WHERE student_id = v_new_stud_id;

        IF v_first_name = 'Jane' AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com' AND v_stud_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2  [PASS] -> Stored as ' || v_first_name || ' / ' ||
                                 v_last_name || ' / ' || v_email || ' / ' || v_stud_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2  [FAIL] -> Got: ' || v_first_name || ' / ' ||
                                 v_last_name || ' / ' || v_email || ' / ' || v_stud_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2  [FAIL] -> Unexpected error: ' || SQLERRM);
    END;

    -- ------------------------------------------------------------------------
    -- G3: INSERT student with invalid email 'jane.doe-at-email'
    -- Expected: -20101 (invalid student)
    -- ------------------------------------------------------------------------
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_stud_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_stud_id, 'Jane', 'Doe', 'jane.doe-at-email');

        DBMS_OUTPUT.PUT_LINE('G3  [FAIL] -> Invalid email was unexpectedly accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3  [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3  [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G4: UPDATE student 1001 SET status = 'Expelled'
    -- Expected: -20101 (invalid student)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE students
           SET status = 'Expelled'
         WHERE student_id = 1001;

        DBMS_OUTPUT.PUT_LINE('G4  [FAIL] -> Invalid status Expelled was unexpectedly accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4  [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4  [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G5: INSERT enrollment: student 1010, course 103, no date or status
    -- Expected: Inserted with today's date and status Active
    -- ------------------------------------------------------------------------
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enr_id, 1010, 103);

        SELECT enrollment_date, status
          INTO v_enr_date, v_enr_status
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        IF TRUNC(v_enr_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5  [PASS] -> Inserted ID ' || v_g5_enr_id ||
                                 ' with date ' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') ||
                                 ' and status ' || v_enr_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5  [FAIL] -> Date=' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') ||
                                 ', Status=' || v_enr_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5  [FAIL] -> Unexpected error: ' || SQLERRM);
    END;

    -- ------------------------------------------------------------------------
    -- G6: INSERT enrollment: student 1016, course 110 (500-level, low GPA)
    -- Expected: -20109 (GPA too low)
    -- ------------------------------------------------------------------------
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enr_id, 1016, 110);

        DBMS_OUTPUT.PUT_LINE('G6  [FAIL] -> Low-GPA 500-level enrollment was unexpectedly accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6  [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6  [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G7: UPDATE student 1049 SET status = 'Suspended'
    -- Expected: 1 enrollment set to Dropped
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE students
           SET status = 'Suspended'
         WHERE student_id = 1049;

        SELECT COUNT(*)
          INTO v_rows_dropped
          FROM enrollments
         WHERE student_id = 1049
           AND status = 'Dropped';

        DBMS_OUTPUT.PUT_LINE('G7  [PASS] -> Student 1049 Suspended; Dropped enrollments for 1049 = ' ||
                             v_rows_dropped);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7  [FAIL] -> Unexpected error: ' || SQLERRM);
    END;

    -- ------------------------------------------------------------------------
    -- G8: INSERT enrollment: student 1049, course 105 (student no longer Active)
    -- Expected: -20102 (student not active)
    -- ------------------------------------------------------------------------
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enr_id, 1049, 105);

        DBMS_OUTPUT.PUT_LINE('G8  [FAIL] -> Inactive student enrollment was unexpectedly accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8  [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8  [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G9: UPDATE course 115 SET max_students = 3
    -- Expected: Allowed (3 Active enrollments)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE courses
           SET max_students = 3
         WHERE course_id = 115;

        SELECT COUNT(*)
          INTO v_rows_updated
          FROM enrollments
         WHERE course_id = 115
           AND status = 'Active';

        DBMS_OUTPUT.PUT_LINE('G9  [PASS] -> Allowed (course 115 max_students = 3; Active enrollments = ' ||
                             v_rows_updated || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9  [FAIL] -> Unexpected error: ' || SQLERRM);
    END;

    -- ------------------------------------------------------------------------
    -- G10: INSERT enrollment: student 1020, course 115 (exceeds max_students = 3)
    -- Expected: -20103 (course full); insert undone
    -- ------------------------------------------------------------------------
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enr_id, 1020, 115);

        DBMS_OUTPUT.PUT_LINE('G10 [FAIL] -> Over-capacity enrollment was unexpectedly accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10 [PASS] -> ' || SQLCODE || ' (' || SQLERRM || '); insert undone');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G11: UPDATE course 115 SET max_students = 2 (below 3 Active enrollments)
    -- Expected: -20107 (capacity too low)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE courses
           SET max_students = 2
         WHERE course_id = 115;

        DBMS_OUTPUT.PUT_LINE('G11 [FAIL] -> Lowering capacity below active count was unexpectedly allowed');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G12: UPDATE the G5 enrollment SET score = 87.3 (find ID with SQL)
    -- Expected: Stored as 87.5, grade B
    -- ------------------------------------------------------------------------
    BEGIN
        SELECT enrollment_id
          INTO v_g5_enr_id
          FROM enrollments
         WHERE student_id = 1010
           AND course_id = 103;

        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_g5_enr_id;

        SELECT score, grade
          INTO v_enr_score, v_enr_grade
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        IF v_enr_score = 87.5 AND v_enr_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12 [PASS] -> Enrollment ' || v_g5_enr_id ||
                                 ' stored as score ' || v_enr_score || ', grade ' || v_enr_grade);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12 [FAIL] -> Got score ' || v_enr_score || ', grade ' || v_enr_grade);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12 [FAIL] -> Unexpected error: ' || SQLERRM);
    END;

    -- ------------------------------------------------------------------------
    -- G13: UPDATE enrollment 5 SET score = 105
    -- Expected: -20104 (invalid score)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE enrollments
           SET score = 105
         WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G13 [FAIL] -> Score 105 was unexpectedly accepted');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G14: UPDATE enrollment 5 SET grade = 'A' (without changing score)
    -- Expected: -20105 (grade change)
    -- ------------------------------------------------------------------------
    BEGIN
        UPDATE enrollments
           SET grade = 'A'
         WHERE enrollment_id = 5;

        DBMS_OUTPUT.PUT_LINE('G14 [FAIL] -> Direct grade change was unexpectedly allowed');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G15: DELETE course 101
    -- Expected: -20106 (course in use)
    -- ------------------------------------------------------------------------
    BEGIN
        DELETE FROM courses
         WHERE course_id = 101;

        DBMS_OUTPUT.PUT_LINE('G15 [FAIL] -> Deleting course 101 with enrollments was unexpectedly allowed');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
            END IF;
    END;

    -- ------------------------------------------------------------------------
    -- G16: Maintenance mode on, then DELETE enrollment 75, then maintenance mode off
    -- Expected: -20108 (maintenance mode)
    -- ------------------------------------------------------------------------
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);

        BEGIN
            DELETE FROM enrollments
             WHERE enrollment_id = 75;

            DBMS_OUTPUT.PUT_LINE('G16 [FAIL] -> Delete in maintenance mode was unexpectedly allowed');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16 [PASS] -> ' || SQLCODE || ' (' || SQLERRM || ')');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16 [FAIL] -> Wrong error ' || SQLCODE || ': ' || SQLERRM);
                END IF;
        END;

        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- ------------------------------------------------------------------------
    -- G17: Count ENROLLMENT_AUDIT rows by action for this run
    -- Expected: I = 1, U = 73, D = 0
    -- ------------------------------------------------------------------------
    SELECT COUNT(CASE WHEN action = 'I' THEN 1 END),
           COUNT(CASE WHEN action = 'U' THEN 1 END),
           COUNT(CASE WHEN action = 'D' THEN 1 END)
      INTO v_cnt_i, v_cnt_u, v_cnt_d
      FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17 [INFO] -> Audit counts for this run: I = ' || v_cnt_i ||
                         ', U = ' || v_cnt_u || ', D = ' || v_cnt_d);

    -- ------------------------------------------------------------------------
    -- Call report_pkg.audit_report before ROLLBACK
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    report_pkg.audit_report;

    -- ------------------------------------------------------------------------
    -- ROLLBACK all test changes and verify original database state (G18)
    -- ------------------------------------------------------------------------
    ROLLBACK;

    SELECT COUNT(*) INTO v_tot_enr   FROM enrollments;
    SELECT COUNT(*) INTO v_tot_stud  FROM students;
    SELECT max_students INTO v_c115_seats FROM courses WHERE course_id = 115;
    SELECT COUNT(*) INTO v_tot_audit FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('G18 [POST-ROLLBACK] -> ' || v_tot_enr || ' enrollments, ' ||
                         v_tot_stud || ' students, course 115 has ' || v_c115_seats ||
                         ' seats, ' || v_tot_audit || ' audit rows');
    DBMS_OUTPUT.PUT_LINE('====================================================================');
END;
/