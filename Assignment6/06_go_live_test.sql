-- ============================================================================
-- File   : 06_go_live_test.sql
-- Phase  : 5.1 - Go-Live Test (G1 to G18)
-- Author : Hirwa Imanzi Kelly | ID: 29567
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_test_start   TIMESTAMP := SYSTIMESTAMP;
    v_new_stu_id   students.student_id%TYPE;
    v_g5_enr_id    enrollments.enrollment_id%TYPE;
    v_next_enr_id  enrollments.enrollment_id%TYPE;
    v_mismatch_cnt NUMBER;
    v_fn           students.first_name%TYPE;
    v_ln           students.last_name%TYPE;
    v_email        students.email%TYPE;
    v_status       students.status%TYPE;
    v_enr_date     enrollments.enrollment_date%TYPE;
    v_enr_status   enrollments.status%TYPE;
    v_score        enrollments.score%TYPE;
    v_grade        enrollments.grade%TYPE;
    v_cnt_i        NUMBER;
    v_cnt_u        NUMBER;
    v_cnt_d        NUMBER;
BEGIN
    -- G1: Re-trigger score/grade calculation on all graded enrollments
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;
        DBMS_OUTPUT.PUT_LINE('G1: PASS - ' || SQL%ROWCOUNT || ' rows updated.');

        SELECT COUNT(*)
          INTO v_mismatch_cnt
          FROM enrollments
         WHERE score IS NOT NULL
           AND NVL(grade, 'NONE') != CASE
                                         WHEN ROUND(score * 2) / 2 >= 90 THEN 'A'
                                         WHEN ROUND(score * 2) / 2 >= 80 THEN 'B'
                                         WHEN ROUND(score * 2) / 2 >= 70 THEN 'C'
                                         WHEN ROUND(score * 2) / 2 >= 60 THEN 'D'
                                         ELSE 'F'
                                     END;
        DBMS_OUTPUT.PUT_LINE('G1 grade-mismatch check: ' || v_mismatch_cnt || ' rows.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL - ' || SQLERRM);
    END;

    -- G2: Insert student with untrimmed mixed-case names, mixed-case email, NULL status
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_stu_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (v_new_stu_id, ' jane ', ' DOE', 'Jane.Doe@Email.com', NULL);

        SELECT first_name, last_name, email, status
          INTO v_fn, v_ln, v_email, v_status
          FROM students
         WHERE student_id = v_new_stu_id;

        IF v_fn = 'Jane' AND v_ln = 'Doe' AND v_email = 'jane.doe@email.com' AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2: PASS - Stored as ' || v_fn || ' / ' || v_ln || ' / ' || v_email || ' / ' || v_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2: FAIL - Stored as ' || v_fn || ' / ' || v_ln || ' / ' || v_email || ' / ' || v_status);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
    END;

    -- G3: Insert student with invalid e-mail -> expect -20101
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_stu_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_stu_id, 'Bad', 'Email', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL - Insert unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G4: Update student 1001 status to 'Expelled' -> expect -20101
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL - Update unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment (student 1010, course 103, no date or status)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_g5_enr_id FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_g5_enr_id, 1010, 103);

        SELECT enrollment_date, status
          INTO v_enr_date, v_enr_status
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        IF TRUNC(v_enr_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5: PASS - Enrollment ' || v_g5_enr_id ||
                                 ' inserted with date ' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') ||
                                 ' and status ' || v_enr_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5: FAIL - Unexpected date/status.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
    END;

    -- G6: Insert enrollment (student 1016, course 110) -> expect -20109 (GPA too low)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_next_enr_id FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next_enr_id, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6: FAIL - Insert unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G7: Update student 1049 status = 'Suspended' -> cascades 1 Active enrollment to Dropped
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        DBMS_OUTPUT.PUT_LINE('G7: PASS - Student 1049 suspended.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL - ' || SQLERRM);
    END;

    -- G8: Insert enrollment (student 1049, course 105) -> expect -20102 (not Active)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_next_enr_id FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next_enr_id, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8: FAIL - Insert unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G9: Update course 115 max_students = 3 (allowed)
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G9: PASS - Course 115 max_students set to 3.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
    END;

    -- G10: Insert enrollment (student 1020, course 115) -> expect -20103 (course full)
    BEGIN
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_next_enr_id FROM enrollments;
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_next_enr_id, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10: FAIL - Insert unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G11: Update course 115 max_students = 2 -> expect -20107 (capacity too low)
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11: FAIL - Update unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G12: Update the G5 enrollment score = 87.3 -> stored as 87.5, grade B
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_enr_id;

        SELECT score, grade
          INTO v_score, v_grade
          FROM enrollments
         WHERE enrollment_id = v_g5_enr_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12: PASS - Stored as score ' || v_score || ', grade ' || v_grade);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12: FAIL - Stored as score ' || v_score || ', grade ' || v_grade);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
    END;

    -- G13: Update enrollment 5 score = 105 -> expect -20104 (invalid score)
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13: FAIL - Update unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G14: Update enrollment 5 grade = 'A' -> expect -20105 (grade change)
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14: FAIL - Update unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G15: Delete course 101 -> expect -20106 (course in use)
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15: FAIL - Delete unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON, delete enrollment 75 -> expect -20108, then OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16: FAIL - Delete unexpectedly succeeded.');
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16: PASS - ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action for this run
    SELECT SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END),
           SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END),
           SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END)
      INTO v_cnt_i, v_cnt_u, v_cnt_d
      FROM enrollment_audit
     WHERE changed_at >= v_test_start;

    DBMS_OUTPUT.PUT_LINE('G17: Audit counts -> I = ' || NVL(v_cnt_i, 0) ||
                         ', U = ' || NVL(v_cnt_u, 0) ||
                         ', D = ' || NVL(v_cnt_d, 0));

    -- Run the Phase 4 audit report before rolling back
    report_pkg.audit_report(v_test_start);
END;
/

-- G18: Rollback the entire Go-Live transaction and prove original state is restored
ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments_cnt,
       (SELECT COUNT(*) FROM students)                             AS students_cnt,
       (SELECT max_students FROM courses WHERE course_id = 115)    AS course_115_seats,
       (SELECT COUNT(*) FROM enrollment_audit)                     AS audit_rows_cnt
  FROM dual;
